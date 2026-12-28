extends Node3D
## Trecho de ~10 minutos da história. O medo vem do que o jogador faz: o jogo
## guarda e devolve depois. Roteiro em docs/historia.md.
## Regra: ela nunca mente e nunca pede para terminar o ritual.

signal interacted

enum Mood { SAFE, RITUAL, DARK, MAZE }

const FORUM := "FÓRUM DO OCULTO  >  Hitori Kakurenbo: relatos"
const REACH := 1.5
const WORLD_BUS := "World"
const COUNT_WORDS: Array[String] = [
	"ichi", "ni", "san", "shi", "go", "roku", "shichi", "hachi", "kyuu", "juu"
]
const HIDEOUT_NAMES := {
	"TubSpot": "na banheira",
	"KidsWardrobeSpot": "no guarda-roupa do nosso quarto",
	"ParentsWardrobeSpot": "no guarda-roupa da mamãe",
	"StoreWardrobeSpot": "no armário das caixas",
	"GuestWardrobeSpot": "no armário das visitas",
	"LaundryWardrobeSpot": "atrás dos lençóis",
}
## Luz de cada momento: [cômodos, luz ambiente]. Depois da contagem, sem a
## lanterna só se veem vultos; com ela, dá para andar. Nunca preto total.
const LIGHT := {
	Mood.SAFE: [3.8, 1.0],
	Mood.RITUAL: [0.4, 0.15],
	Mood.DARK: [0.34, 0.12],
	Mood.MAZE: [0.55, 0.15],
}

## Futons, almofada e lago: não barram o passo, mas esconderiam as pegadas.
const SOFT_FLOOR: Array[Rect2] = [
	Rect2(4.6, -1.8, 1.2, 1.8), Rect2(4.5, 0.1, 1.6, 2.0), Rect2(-6.1, 0.1, 1.6, 2.0),
	Rect2(2.55, 6.55, 0.7, 0.7), Rect2(-2.5, 0.0, 2.0, 1.8),
]

var step := "chegada"
var memory := {}
var your_name := ""
var doll_name := ""
var stabs := 0
var used_own_nail := false
var looked := 0
var door_locked := false
var hidden_in := ""
## Quem não se esconde é achado e vira quem procura: daí em diante, ela se esconde.
var swapped := false
var outcome := -1

var _mood := Mood.SAFE
var _light: Array = LIGHT[Mood.SAFE].duplicate()
var _spots: Array[Dictionary] = []
var _items: Array[String] = []
var _seated := false
var _busy := false
var _hideout: Marker3D
var _stand_position := Vector3.ZERO
var _echo_steps := false
var _quit_armed := false
var _has_light := false
var _thought_tween: Tween
var _low_pass: AudioEffectLowPassFilter
var _base_energy := {}

@onready var player: Player = $Player
@onready var doll: Doll = $Doll
@onready var house: ChangingHouse = $House
@onready var terminal: Terminal = $Ui/Terminal
@onready var _seat: Marker3D = $House/ComputerSeat
@onready var _hideouts: Node3D = $House/Hideouts
@onready var _phone: SpotLight3D = $Player/Camera/PhoneLight
@onready var _computer_light: OmniLight3D = $House/ComputerLight
@onready var _lamp: MeshInstance3D = $House/PaperLamp
@onready var _paper: MeshInstance3D = $House/ShojiPaper
@onready var _tv_screen: MeshInstance3D = $House/TvScreen
@onready var _tv_sound: AudioStreamPlayer3D = $House/TvScreen/Static
@onready var _environment: Environment = $WorldEnvironment.environment
@onready var _knock: AudioStreamPlayer3D = $Knock
@onready var _ping: AudioStreamPlayer3D = $Ping
@onready var _echo: AudioStreamPlayer3D = $EchoSteps
@onready var _breath: AudioStreamPlayer = $Breath
@onready var _drone: AudioStreamPlayer = $Drone
@onready var _effect: AudioStreamPlayer = $Sting
@onready var _her_text: RichTextLabel = $Ui/HerText
@onready var _thought: Label = $Ui/Thought
@onready var _notes: Label = $Ui/Notes
@onready var _hint: Label = $Ui/Hint
@onready var _black: ColorRect = $Ui/Black
@onready var _ending: Label = $Ui/Ending


func _ready() -> void:
	randomize()
	get_tree().auto_accept_quit = false
	memory = Memory.load_all()
	_setup_audio()
	for light: Light3D in $House/Lights.get_children():
		_base_energy[light] = light.light_energy
	doll.player = player
	doll.vanish()
	house.player = player
	house.corridor_entered.connect(_on_corridor)
	terminal.looked_back.connect(_look_back)
	terminal.left_chair.connect(_stand_up)
	player.stepped.connect(_on_player_step)
	_tv_screen.visible = false
	$House/Knife.visible = false
	$House/Lights/Tv.visible = false
	# O vulto do jogador só existe para a câmera do reflexo.
	for part: VisualInstance3D in $Reflection/You.find_children("*", "VisualInstance3D", true, false):
		part.layers = 2
	_build_spots()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_black.color.a = 1.0
	var tween := create_tween()
	tween.tween_interval(0.6)
	tween.tween_property(_black, "color:a", 0.0, 2.5)
	_think("A casa dos seus pais. Amanhã ela é de outra pessoa.", 6.0)
	_ring_until_answered()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()


func _process(delta: float) -> void:
	_update_light(delta)
	_hint.text = ""
	_notes.visible = not terminal.visible
	_thought.visible = not terminal.visible
	if _seated or _busy:
		return
	if player.is_hidden:
		_hint.text = "[E] Sair" if step != "escuro" else ""
		return
	var spot := _spot_in_reach()
	if not spot.is_empty():
		_hint.text = "[E] " + spot.label
	elif _hideout_in_reach() != null and step == "esconder":
		_hint.text = "[E] Esconder-se"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		interacted.emit()
		_interact()
	elif event.is_action_pressed("light") and _has_light and not _seated and not _busy:
		_phone.visible = not _phone.visible
		_play(Sfx.key_click(), -8.0)
	elif event.is_action_pressed("restart") and step == "fim":
		get_tree().reload_current_scene()
	elif event.is_action_pressed("ui_cancel"):
		if _quit_armed or step == "fim":
			_quit()
		else:
			_quit_armed = true
			_think("Esc de novo para sair.", 2.0)
			await _wait(2.0)
			_quit_armed = false


# --- Coisas da casa ---------------------------------------------------------

func _build_spots() -> void:
	_add_spot("pc", Vector3(-7.0, 0.95, 7.6), "Usar o computador", _use_computer)
	_add_spot("porta", Vector3(-2.6, 1.0, 8.2), "Trancar a porta", _lock_door)
	_add_note("sapatos", Vector3(-2.9, 0.1, 7.6), "Olhar", "Três pares. O menor nunca saiu daqui.")
	_add_note("altar", Vector3(2.9, 0.9, 7.7), "Olhar", "Os avós. O papai.\nEla não está aqui. Ninguém teve coragem de pôr a foto.")
	_add_note("futon", Vector3(5.2, 0.1, -0.9), "Olhar", "Eram dois futons. Este ninguém dobrou desde aquela noite.")
	_add_note("manequim", Vector3(-4.9, 1.1, -3.7), "Olhar", "A mamãe costurava as nossas roupas nele.\nParou no tamanho 10.")
	_add_note("tv", Vector3(-2.6, 0.7, -7.8), "Olhar", "Desligada. Desde que acabou o sinal antigo, ela só chiaria.")
	_add_note("geladeira", Vector3(3.95, 1.0, -5.0), "Olhar", "Vazia. Na porta, um desenho: duas crianças e um boneco.\nAs três figuras de mãos dadas.")
	_add_note("banheira", Vector3(7.5, 0.5, -7.3), "Olhar", "Cheia até a borda. A água está limpa.\nA casa está fechada há anos.")


func _add_spot(id: String, at: Vector3, label: String, action: Callable) -> void:
	_remove_spot(id)
	_spots.append({"id": id, "at": at, "label": label, "action": action})


func _add_note(id: String, at: Vector3, label: String, text: String) -> void:
	_add_spot(id, at, label, _think.bind(text, 2.5 + text.length() * 0.045))


func _remove_spot(id: String) -> void:
	_spots = _spots.filter(func(s: Dictionary) -> bool: return s.id != id)


func _spot_in_reach() -> Dictionary:
	var best := {}
	var best_facing := 0.8
	for spot in _spots:
		var offset: Vector3 = spot.at - player.camera.global_position
		if Vector2(offset.x, offset.z).length() > REACH:
			continue
		var facing := (-player.camera.global_basis.z).dot(offset.normalized())
		if facing > best_facing:
			best = spot
			best_facing = facing
	return best


func _hideout_in_reach() -> Marker3D:
	for spot: Marker3D in _hideouts.get_children():
		var offset := spot.global_position - player.global_position
		offset.y = 0.0
		if offset.length() < 1.6 and (offset.length() < 0.7 or (-player.global_basis.z).dot(offset.normalized()) > 0.55):
			return spot
	return null


func _interact() -> void:
	if _seated or _busy:
		return
	if player.is_hidden:
		_leave_hideout()
		return
	var spot := _spot_in_reach()
	if not spot.is_empty():
		spot.action.call()
	elif step == "esconder" and _hideout_in_reach() != null:
		_hide_in(_hideout_in_reach())


func _lock_door() -> void:
	door_locked = true
	_play(Sfx.knock(), -10.0)
	_think("Trancada.", 2.0)
	_add_note("porta", Vector3(-2.6, 1.0, 8.2), "Olhar", "Trancada. Por dentro.")


# --- O computador -----------------------------------------------------------

## O aviso toca até alguém ir ver. É o único guia do jogador no começo.
func _ring_until_answered() -> void:
	var waiting_step := step
	await _wait(9.0)
	while is_inside_tree() and step == waiting_step and not _seated:
		_ping.play()
		await _wait(8.0)


func _use_computer() -> void:
	match step:
		"chegada":
			_first_talk()
		"furou":
			_second_talk()
		"volta":
			_last_talk()
		_:
			_think("Nenhuma mensagem nova.", 2.0)


func _sit_down() -> void:
	_seated = true
	_stand_position = player.global_position
	player.can_walk = false
	player.can_look = false
	player.enter_hideout(_seat)
	terminal.open(true, FORUM)


func _stand_up() -> void:
	terminal.close()
	player.place_at(Vector3(-6.6, 0.02, 6.7), 0.6)
	player.can_walk = true
	player.can_look = true
	_seated = false


func _look_back() -> void:
	if not terminal.visible:
		return
	looked += 1
	terminal.visible = false
	player.rotation.y = _seat.global_rotation.y + PI
	await _wait(1.7)
	player.rotation.y = _seat.global_rotation.y
	terminal.visible = true


func _first_talk() -> void:
	step = "conversa"
	_sit_down()
	terminal.note("tópico aberto em 21/04/2007")
	terminal.note("nanashi_07: alguém já fez até o fim?")
	terminal.note("yuki_m: apaguei a tv na metade. não façam isso.")
	terminal.note("nanashi_07: yuki? ainda está aí?")
	terminal.note("(sem respostas desde 2007)\n")
	await terminal.pause(4.0)
	if memory.get("unfinished", false):
		await terminal.her("por que você saiu?", 2.0)
		await terminal.her(_time_away(), 1.5)
	elif memory.has("name"):
		await terminal.her("de novo?", 1.5)
	else:
		await terminal.her("ainda estou brincando", 2.5)
	if memory.has("name"):
		your_name = memory.name
		await terminal.her("eu lembro de você, %s." % your_name.to_lower(), 1.5)
	else:
		await terminal.her("quem está aí?")
		your_name = await terminal.ask_text("seu nome")
		await terminal.hesitate(2.5)
		await terminal.her("%s." % your_name.to_lower(), 1.0)
		await terminal.her("você demorou.", 1.5)
	memory.name = your_name
	memory.unfinished = true
	_remember()
	await terminal.her("você trancou a porta da frente?")
	var said_locked := await terminal.ask_choice(["Tranquei", "Não"]) == 0
	if said_locked and not door_locked:
		await terminal.hesitate(1.8)
		await terminal.her("não trancou.", 1.4)
		await terminal.her("eu teria ouvido.", 1.6)
	elif said_locked:
		await terminal.her("eu sei. eu ouvi.", 1.6)
	elif door_locked:
		await terminal.her("trancou sim. por que mentiu?", 1.8)
	else:
		await terminal.her("tudo bem. ninguém entra.", 1.2)
		await terminal.her("eu nunca saí.", 1.8)
	await terminal.her("você ainda lembra como brinca?")
	await terminal.ask_choice(["Lembro", "Não quero lembrar"])
	await terminal.her("o boneco está onde ele foi costurado.", 0.8)
	await terminal.her("o arroz está na cozinha.", 0.8)
	await terminal.her("a linha vermelha está no nosso quarto.", 1.4)
	await terminal.her("me encontra.", 1.5)
	step = "itens"
	terminal.can_leave = true
	_add_spot("boneco", Vector3(-7.85, 0.8, -2.75), "Pegar o boneco", _take.bind("boneco", "Um boneco sem enchimento.\nVocê achava que tinham jogado fora."))
	_add_spot("arroz", Vector3(2.0, 0.95, -7.9), "Pegar o arroz", _take.bind("arroz", "Um saco de arroz. Pela data, comprado este mês."))
	_add_spot("linha", Vector3(5.0, 0.75, -3.95), "Pegar a linha", _take.bind("linha", "Linha vermelha. A agulha já está com o fio passado."))
	_update_notes()


func _time_away() -> String:
	var minutes := int((Time.get_unix_time_from_system() - float(memory.get("left_at", Time.get_unix_time_from_system()))) / 60.0)
	if minutes < 2:
		return "foi só um minuto. eu contei."
	if minutes < 120:
		return "fiquei %d minutos aqui." % minutes
	return "fiquei %d horas no escuro." % (minutes / 60)


# --- O ritual ---------------------------------------------------------------

func _take(item: String, text: String) -> void:
	_items.append(item)
	_remove_spot(item)
	var node: Node3D = {"boneco": $House/ItemDoll, "arroz": $House/ItemRice, "linha": $House/ItemThread}[item]
	node.visible = false
	_think(text, 5.0)
	_update_notes()
	if _items.size() == 3:
		_add_spot("costura", Vector3(-7.85, 0.8, -3.1), "Costurar", _sew)
		_add_note("futon", Vector3(5.2, 0.1, -0.9), "Olhar", "Está dobrado.\nVocê não dobrou.")
		$House/KidsFuton.visible = false
		$House/KidsFutonFolded.visible = true


func _update_notes() -> void:
	match step:
		"itens":
			var lines: Array[String] = []
			for item: Array in [["boneco", "o boneco, onde foi costurado"], ["arroz", "arroz, na cozinha"], ["linha", "linha vermelha, no quarto das crianças"]]:
				if item[0] not in _items:
					lines.append("- " + item[1])
			_notes.text = "\n".join(lines) if not lines.is_empty() else "- costurar o boneco"
		"banheira":
			_notes.text = "- pôr %s na banheira" % doll_name
		"tv":
			_notes.text = "- ligar a TV e apagar as luzes"
		"procurar":
			_notes.text = "- achar %s" % doll_name
		"furando":
			_notes.text = "- furar %s e sair do banheiro" % doll_name
		"furou":
			_notes.text = "- ler a mensagem no computador"
		"mudar":
			_notes.text = "- seguir as batidas até a varanda"
		"volta":
			_notes.text = "- voltar ao computador"
		_:
			_notes.text = ""


func _sew() -> void:
	_busy = true
	player.can_walk = false
	player.can_look = false
	terminal.open(false)
	terminal.note("Você enche o boneco de arroz. Ele fica pesado como um bicho dormindo.", "cccccc")
	await terminal.pause(2.5)
	terminal.note("Falta a unha. É ela que liga vocês dois.", "cccccc")
	await terminal.pause(2.0)
	terminal.note("Na caixa de costura há um lenço dobrado. Dentro, uma unha pequena, antiga.", "cccccc")
	await terminal.pause(1.5)
	used_own_nail = await terminal.ask_choice(["Cortar a sua", "Usar a do lenço"]) == 0
	terminal.note("Dói mais do que devia." if used_own_nail else "Mais fácil assim. Foi mais fácil da outra vez também.", "cccccc")
	await terminal.pause(2.5)
	terminal.note("Ele precisa de um nome. Não pode ser o seu.", "cccccc")
	doll_name = await terminal.ask_text("nome do boneco")
	while doll_name.to_lower() == your_name.to_lower():
		terminal.note("Não pode ser o seu.", "cccccc")
		doll_name = await terminal.ask_text("nome do boneco")
	terminal.note("Você fecha o último ponto. O fio era do tamanho exato.", "cccccc")
	await terminal.pause(2.8)
	terminal.close()
	player.can_walk = true
	player.can_look = true
	_busy = false
	step = "banheira"
	_remove_spot("costura")
	_add_spot("banheira", Vector3(7.5, 0.5, -7.3), "Pôr %s na água" % doll_name, _drown)
	_update_notes()


func _drown() -> void:
	_play(Sfx.stab(), -14.0)
	doll.appear(Vector3(7.75, 0.36, -7.35), 0.6)
	doll.rotation = Vector3(-PI / 2.0, PI / 2.0, 0.0)
	step = "tv"
	_add_note("banheira", Vector3(7.5, 0.5, -7.3), "Olhar", "%s não afunda." % doll_name)
	_add_spot("tv", Vector3(-2.6, 0.7, -7.8), "Ligar a TV e apagar as luzes", _count_to_ten)
	_think("%s fica olhando para o teto." % doll_name, 4.0)
	_update_notes()


## O jogador conta. Em um dos números, ele não é o único.
func _count_to_ten() -> void:
	_busy = true
	step = "contando"
	player.can_walk = false
	_remove_spot("tv")
	_update_notes()
	_tv_screen.visible = true
	$House/Lights/Tv.visible = true
	_tv_sound.play()
	_set_mood(Mood.RITUAL)
	await _wait(2.5)
	_black.color.a = 1.0
	player.can_look = false
	_thought.modulate.a = 0.0
	for i in COUNT_WORDS.size():
		if i == 7:
			# Esse quem conta é ela.
			await _wait(1.6)
			_say(COUNT_WORDS[i])
			await _wait(2.2)
			continue
		_hint_on_black("[E] contar" if i < 2 else "")
		await interacted
		_say("")
		_show_count(COUNT_WORDS[i])
		await _wait(0.45)
	await _wait(1.2)
	_show_count("")
	_say("mou ii kai?\n[font_size=22]já posso ir?[/font_size]")
	await _wait(3.0)
	_say("")
	_black.color.a = 0.0
	player.can_walk = true
	player.can_look = true
	_busy = false
	step = "procurar"
	_has_light = true
	_phone.visible = true
	_think("Só a luz do celular.  [F] liga e desliga", 6.0)
	$House/Knife.visible = true
	_remove_spot("banheira")
	_add_spot("furar", Vector3(7.4, 0.55, -7.35), "Achei você, %s" % doll_name, _find_doll)
	_update_notes()


func _hint_on_black(text: String) -> void:
	_ending.text = text
	_ending.visible = not text.is_empty()


func _show_count(text: String) -> void:
	_ending.text = text
	_ending.visible = not text.is_empty()


func _find_doll() -> void:
	step = "furando"
	_update_notes()
	_think("A faca já estava na borda. Você não a trouxe.", 5.0)
	_add_spot("furar", Vector3(7.4, 0.55, -7.35), "Furar", _stab)


func _stab() -> void:
	stabs += 1
	_play(Sfx.stab(), -3.0)
	player.camera.rotation.x -= 0.03
	if stabs == 1:
		_think("Agora é a vez de %s." % doll_name, 5.0)
		_watch_leaving_tub()


## Basta virar as costas. Quem volta para conferir não o encontra mais.
func _watch_leaving_tub() -> void:
	while player.global_position.distance_to(doll.global_position) < 3.4 or doll.is_seen():
		await get_tree().process_frame
	step = "furou"
	_update_notes()
	doll.vanish()
	$House/Knife.visible = false
	_remove_spot("furar")
	_add_note("banheira", Vector3(7.5, 0.5, -7.3), "Olhar", "Só água.")
	await _wait(3.0)
	_ring_until_answered()
	_ping.play()


# --- Segunda conversa e o esconderijo ---------------------------------------

func _second_talk() -> void:
	step = "conversa"
	_update_notes()
	_sit_down()
	await terminal.pause(1.5)
	if stabs == 1:
		await terminal.her("uma vez só.", 1.4)
		await terminal.her("da outra vez foram mais.", 2.0)
	else:
		await terminal.her("%s vezes." % _number_word(stabs), 1.4)
		await terminal.her("eu contei.", 1.6)
	# A unha liga o boneco a alguém: a escolha da costura responde aqui.
	if used_own_nail:
		await terminal.her("dessa vez não doeu em mim.", 2.4)
	else:
		await terminal.her("eu senti." if stabs == 1 else "eu senti todas.", 2.8)
	await terminal.her("%s é um nome bonito." % doll_name.to_lower(), 1.2)
	await terminal.her("eu já tinha um nome.", 2.2)
	var before := looked
	await terminal.her("não olha para trás agora.", 0.2)
	var waited := 0.0
	while waited < 11.0 * terminal.haste and looked == before:
		await get_tree().process_frame
		waited += get_process_delta_time()
	if looked != before:
		terminal.rewrite_last("eu pedi para não olhar.")
		while not terminal.visible:
			await get_tree().process_frame
		await terminal.pause(3.5)
	else:
		await terminal.her("obrigada. já passou.", 2.5)
	await terminal.her("agora é a minha vez.", 1.2)
	await terminal.her("mou ii kai? já posso ir?")
	var ready := await terminal.ask_choice(["Mada da yo (ainda não)", "Mou ii yo (pode vir)"]) == 1
	await terminal.her("está bem. vou contar." if not ready else "então corre.", 1.0)
	_stand_up()
	_hide_and_seek(12.0 if ready else 24.0)


func _hide_and_seek(seconds: float) -> void:
	step = "esconder"
	_notes.text = "- esconder-se"
	# Do outro lado do jardim. Some quando o jogador desvia o olhar.
	doll.appear(Vector3(3.62, 0.0, -1.2), 1.0)
	_forget_when_unseen()
	await _wait(maxf(seconds - 8.0, 2.0))
	for i in 10:
		_say(COUNT_WORDS[i])
		await _wait(0.8)
	_say("")
	_notes.text = ""
	doll.vanish()
	step = "escuro"
	_set_mood(Mood.DARK)
	_tv_sound.volume_db = -40.0
	await _wait(3.0)
	if player.is_hidden:
		outcome = (int(memory.get("outcome", randi() % 3)) + 1) % 3
		memory.outcome = outcome
		await [_passes_by, _stays, _already_inside][outcome].call()
	else:
		await _finds_you()
	_tv_sound.volume_db = -12.0
	_set_mood(Mood.RITUAL)
	step = "mudar"
	_update_notes()
	_call_to_ring()
	_wait_for_ring()


func _forget_when_unseen() -> void:
	while doll.visible and not doll.is_seen():
		await get_tree().process_frame
	await _wait(0.4)
	while doll.visible and doll.is_seen():
		await get_tree().process_frame
	doll.vanish()


func _hide_in(spot: Marker3D) -> void:
	_hideout = spot
	hidden_in = spot.name
	player.enter_hideout(spot)
	_low_pass.cutoff_hz = 2600.0
	_breath.play()


func _leave_hideout() -> void:
	if step == "escuro":
		_think("Ainda não.", 1.5)
		return
	player.leave_hideout()
	_low_pass.cutoff_hz = 18000.0
	_breath.stop()


## Ela passa direto. O susto que não vem.
func _passes_by() -> void:
	var front: Vector3 = _hideout.get_node("Front").global_position
	await _walk_sound(front + Vector3(4.0, 0, 3.0), front, 8)
	await _wait(1.0)
	await _walk_sound(front, front + Vector3(-4.0, 0, -4.0), 9)
	await _wait(7.0)


## Ela para na frente e fica. Vai embora sem fazer barulho.
func _stays() -> void:
	var front: Vector3 = _hideout.get_node("Front").global_position
	await _walk_sound(front + Vector3(4.0, 0, 3.0), front, 8)
	doll.appear(front, 1.25)
	await _wait(11.0)
	await _blackout(0.3)
	doll.vanish()
	_set_mood(Mood.DARK)
	await _wait(4.0)


## Os passos param longe. As batidas vêm de dentro.
func _already_inside() -> void:
	var front: Vector3 = _hideout.get_node("Front").global_position
	await _walk_sound(front + Vector3(5.0, 0, 5.0), front + Vector3(2.5, 0, 2.5), 6)
	await _wait(5.0)
	_breath.stop()
	await _wait(2.5)
	for i in 3:
		_knock.stream = Sfx.knock()
		_knock.global_position = player.camera.global_position + player.global_basis.z * 0.35
		_knock.play()
		await _wait(0.7)
	await _wait(5.0)


## Quem não se esconde é achado. Os passos chegam, a luz falha, e no chão
## ficam pegadas molhadas que param nos pés de quem joga. Ela não aparece.
func _finds_you() -> void:
	swapped = true
	var from := _clearest_direction(player.global_basis.z)
	for i in 9:
		_echo.global_position = player.global_position + from * lerpf(5.0, 0.9, i / 8.0) + Vector3.UP * 0.1
		_echo.pitch_scale = randf_range(0.9, 1.05)
		_echo.play()
		await _wait(0.62)
	await _wait(1.6)
	player.can_walk = false
	player.can_look = false
	_light = [0.0, 0.0]
	await _wait(0.3)
	# No escuro, a cabeça vira para o lado de onde os passos vieram.
	from = _clearest_direction(from)
	player.rotation.y = atan2(-from.x, -from.z)
	player.camera.rotation.x = -0.62
	house.put_wet_steps(player.global_position, from, _clear_distance(from))
	await _wait(0.5)
	_set_mood(Mood.DARK)
	_phone.visible = true
	await _wait(1.8)
	player.can_look = true
	_say("achei você.")
	await _wait(2.8)
	_say("agora é a minha vez de me esconder.")
	await _wait(3.8)
	_say("")
	player.can_walk = true


func _clear_distance(direction: Vector3) -> float:
	var from := player.global_position + Vector3.UP * 0.25
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * 3.0, 3, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var clear := 3.0 if hit.is_empty() else from.distance_to(hit.position)
	for i in 30:
		var spot := from + direction * i * 0.1
		if SOFT_FLOOR.any(func(area: Rect2) -> bool: return area.has_point(Vector2(spot.x, spot.z))):
			return minf(clear, i * 0.1)
	return clear


## O lado com mais chão livre, de preferência perto de [param wanted].
func _clearest_direction(wanted: Vector3) -> Vector3:
	var best := wanted
	var best_score := -INF
	for i in 16:
		var direction := wanted.rotated(Vector3.UP, i * TAU / 16.0)
		var score := _clear_distance(direction) + 0.8 * direction.dot(wanted)
		if score > best_score:
			best = direction
			best_score = score
	return best


func _walk_sound(from: Vector3, to: Vector3, count: int) -> void:
	for i in count:
		_echo.global_position = from.lerp(to, float(i + 1) / count) + Vector3.UP * 0.1
		_echo.pitch_scale = randf_range(0.9, 1.05)
		_echo.play()
		await _wait(0.62)


# --- A casa muda ------------------------------------------------------------

## Batidas na madeira da varanda, no ponto mais perto do jogador.
func _call_to_ring() -> void:
	await _wait(2.5)
	while is_inside_tree() and step == "mudar":
		var at := player.global_position
		var ring := ChangingHouse.RING
		if absf(at.x) > absf(at.z):
			at = Vector3(signf(at.x) * ring, 1.0, clampf(at.z, -ring, ring))
		else:
			at = Vector3(clampf(at.x, -ring, ring), 1.0, signf(at.z) * ring)
		for i in 3:
			_knock.stream = Sfx.knock()
			_knock.global_position = at
			_knock.play()
			await _wait(0.55)
		await _wait(5.0)


func _wait_for_ring() -> void:
	while player.is_hidden or not house.is_well_inside(player.global_position):
		await get_tree().process_frame
	# Dentro da varanda, a luz falha um instante. Quando volta, é outra casa.
	step = "labirinto"
	_update_notes()
	await _blackout(0.2)
	house.set_changed(true)
	_tv_sound.stop()
	_drone.play()
	await _wait(0.5)
	_set_mood(Mood.MAZE)


func _on_corridor(count: int) -> void:
	var side := house.next_side()
	match count:
		2:
			# Quem se escondeu fica quieta: sem passos atrás.
			_echo_steps = not swapped
		3:
			# Os sapatos vermelhos da entrada, um par atrás do outro, indo embora.
			var ahead := house.point_on(side, 1.0) - house.point_on(side, 0.0)
			for i in 7:
				house.put_model("shoes_child", house.point_on(side, -0.2 + i * 0.1), atan2(ahead.x, ahead.z) + randf_range(-0.12, 0.12))
		4:
			# Nome comprido: menos vezes e menor, para dar para ler.
			var fit := clampf(6.0 / your_name.length(), 0.3, 1.0)
			for i in maxi(int(16 * fit), 7):
				house.write_on_wall(side, randf_range(-0.7, 0.7), 0.35 + 0.19 * (i % 7), your_name.to_lower(), int(randi_range(50, 110) * fit))
		5:
			_echo_steps = false
			house.write_on_wall(side, 0.0, 0.9, "eu não me chamo %s" % doll_name.to_lower(), 90)
			house.scatter_rice(side, 420)
		6 when not swapped:
			doll.appear(house.point_on(side, 0.72), 1.35)
			_doll_in_corridor()
		8:
			house.open_doors()
			step = "volta"
			_update_notes()
			_ping.play()
			_ring_until_answered()


## Parado no fundo do corredor. Quem chega perto fica sem luz por um instante.
func _doll_in_corridor() -> void:
	while doll.visible:
		var distance := player.global_position.distance_to(doll.global_position)
		if distance < 2.7 and doll.is_seen():
			var left := doll.global_position
			await _blackout(0.35)
			doll.vanish()
			_set_mood(Mood.MAZE)
			house.put_torn_arm(doll.lose_arm(), left, player.global_position)
			return
		await get_tree().process_frame


# --- Última conversa --------------------------------------------------------

func _last_talk() -> void:
	step = "conversa"
	_update_notes()
	_sit_down()
	_drone.stop()
	await terminal.pause(2.0)
	if swapped:
		await terminal.her("você não me procurou.", 2.2)
		await terminal.her("de novo.", 2.4)
	else:
		await terminal.her("você se escondeu %s." % HIDEOUT_NAMES[hidden_in], 1.5)
		await terminal.her("eu sempre soube onde você estava.", 2.0)
	if looked > 0:
		await terminal.her("você olhou para trás %s." % ("uma vez" if looked == 1 else "%s vezes" % _number_word(looked)), 1.8)
	await terminal.her("você está na cadeira do papai.", 1.4)
	await terminal.her("suas mãos pararam.", 2.4)
	await terminal.her("posso perguntar uma coisa?")
	await terminal.ask_choice(["Pode", "Não"])
	await terminal.hesitate(3.5)
	if used_own_nail:
		await terminal.her("hoje você usou a sua.", 2.2)
		await terminal.her("naquela noite,", 1.6)
	else:
		await terminal.her("de novo?", 2.4)
	await terminal.her("por que você usou a minha unha?", 2.5)
	# As mãos já não são de quem joga.
	await terminal.force_text("mou ii kai? já posso ir?" if swapped else "mou ii yo. pode vir.")
	await terminal.pause(2.5)
	_show_reflection()


## A tela apaga, e o vidro mostra quem está na cadeira. E atrás dela.
func _show_reflection() -> void:
	step = "reflexo"
	_set_mood(Mood.RITUAL)
	if swapped:
		# O esconderijo dela era a sua cadeira.
		$Reflection/You.visible = false
		doll.appear(Vector3(-7.1, 0.12, 6.85), 1.2, 0.75)
	else:
		doll.appear(Vector3(-6.5, 0.0, 6.35), 1.5)
	$Reflection/FaceLight.visible = true
	var viewport: SubViewport = $Reflection
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var glass := TextureRect.new()
	glass.texture = viewport.get_texture()
	glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glass.flip_h = true
	glass.modulate = Color(0.75, 0.85, 1.0, 0.0)
	$Ui.add_child(glass)
	_black.color.a = 1.0
	$Ui.move_child(glass, _black.get_index() + 1)
	terminal.visible = false
	_tv_sound.stop()
	var tween := create_tween()
	tween.tween_interval(2.0)
	tween.tween_property(glass, "modulate:a", 0.85, 6.0)
	tween.tween_interval(2.5)
	await tween.finished
	glass.queue_free()
	$Reflection/FaceLight.visible = false
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	await _wait(2.0)
	_say("mou ii yo\n[font_size=22]pode vir[/font_size]" if swapped else "achei você")
	await _wait(3.5)
	_say("")
	memory.unfinished = false
	memory.runs = int(memory.get("runs", 0)) + 1
	_remember()
	step = "fim"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_ending.text = "Fim do trecho\n\n[R] De novo     [Esc] Sair"
	_ending.visible = true


# --- Apoio ------------------------------------------------------------------

func _on_player_step() -> void:
	if not _echo_steps:
		return
	# Sempre um passo depois do seu, e um a mais quando você para.
	await _wait(0.3)
	_play_echo_behind()
	await _wait(0.75)
	if _echo_steps and Vector2(player.velocity.x, player.velocity.z).length() < 0.1 and not _echo.playing:
		_play_echo_behind()


func _play_echo_behind() -> void:
	_echo.global_position = player.global_position + player.global_basis.z * 1.9
	_echo.pitch_scale = randf_range(0.92, 1.05)
	_echo.play()


## Escuro total, até a lanterna. Quem chama sempre devolve a luz com _set_mood.
func _blackout(seconds: float) -> void:
	_light = [0.0, 0.0]
	await _wait(seconds)


func _set_mood(mood: Mood) -> void:
	_mood = mood
	_light = LIGHT[mood].duplicate()


func _update_light(_delta: float) -> void:
	var noise := randf_range(0.97, 1.0) if _mood == Mood.SAFE else randf_range(0.85, 1.0)
	for light: Light3D in _base_energy:
		light.light_energy = _base_energy[light] * _light[0] * noise
	(_paper.material_override as StandardMaterial3D).emission_energy_multiplier = 0.26 * minf(_light[0], 1.0) * noise
	(_lamp.material_override as StandardMaterial3D).emission_energy_multiplier = 0.5 * _light[0] * noise if _mood in [Mood.SAFE, Mood.MAZE] else 0.0
	_environment.ambient_light_energy = _light[1]
	# No apagão o céu some junto; no resto do tempo a lua continua lá.
	_environment.background_energy_multiplier = 1.0 if _light[0] > 0.0 else 0.0
	# O monitor não depende da luz da casa e pulsa quando há mensagem.
	var calling := step in ["chegada", "furou", "volta"] and not _seated
	_computer_light.light_energy = 0.8 + (1.1 * (0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)) if calling else 0.0)
	_phone.light_energy = 0.0 if player.is_hidden or _light[0] <= 0.0 else 3.0 * randf_range(0.95, 1.0)


func _think(text: String, seconds: float) -> void:
	if _thought_tween != null:
		_thought_tween.kill()
	_thought.text = text
	_thought_tween = create_tween()
	_thought_tween.tween_property(_thought, "modulate:a", 0.95, 0.3)
	_thought_tween.tween_interval(seconds)
	_thought_tween.tween_property(_thought, "modulate:a", 0.0, 0.8)


func _say(text: String) -> void:
	_her_text.text = "" if text.is_empty() else "[center][shake rate=6 level=5]%s[/shake][/center]" % text


func _number_word(number: int) -> String:
	const WORDS: Array[String] = ["zero", "uma", "duas", "três", "quatro", "cinco", "seis", "sete", "oito", "nove", "dez"]
	return WORDS[number] if number < WORDS.size() else str(number)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _play(stream: AudioStream, volume: float) -> void:
	_effect.stream = stream
	_effect.volume_db = volume
	_effect.play()


func _remember() -> void:
	memory.left_at = Time.get_unix_time_from_system()
	Memory.save_all(memory)


func _quit() -> void:
	if memory.has("name"):
		_remember()
	get_tree().quit()


func _setup_audio() -> void:
	var bus := AudioServer.get_bus_index(WORLD_BUS)
	if bus == -1:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, WORLD_BUS)
		AudioServer.add_bus_effect(bus, AudioEffectLowPassFilter.new())
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -3.0
		AudioServer.add_bus_effect(0, limiter)
	_low_pass = AudioServer.get_bus_effect(bus, 0)
	_low_pass.cutoff_hz = 18000.0
	for source: AudioStreamPlayer3D in [_tv_sound, _knock, _echo, _ping]:
		source.bus = WORLD_BUS
	_tv_sound.stream = Sfx.tv_static()
	_knock.stream = Sfx.knock()
	_echo.stream = Sfx.footstep()
	_ping.stream = Sfx.ping()
	_breath.stream = Sfx.breath()
	_drone.stream = Sfx.drone()
	_drone.volume_db = -24.0
