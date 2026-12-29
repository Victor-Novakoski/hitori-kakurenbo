class_name Game
extends Node3D
## O núcleo: serviços que os capítulos usam (luz, textos, pontos, esconderijos,
## computador, relógio, som, salvamento). Não conta história: o roteiro está em
## scripts/chapters/, e o guia em docs/plano-jogo.md, "Como escrever um capítulo".
## Tudo sem "_" na frente é público e pode ser usado pelos capítulos.

## O jogador apertou [E], em qualquer situação.
signal interacted
## O jogador usou o ponto [param id].
signal spot_used(id: String)
## O jogador atendeu o computador que chamava.
signal computer_answered
## A história chegou às 5h. Sai uma vez só.
signal clock_ran_out

enum Mood { SAFE, RITUAL, DARK, MAZE }

## Em ordem. Capítulo novo entra aqui.
const CHAPTERS: Array[String] = [
	"res://scripts/chapters/c1_return.gd",
	"res://scripts/chapters/c2_your_turn.gd",
	"res://scripts/chapters/c3_its_turn.gd",
	"res://scripts/chapters/c4_who_writes.gd",
	"res://scripts/chapters/c5_doll_eyes.gd",
	"res://scripts/chapters/c6_ending.gd",
]
## O que o jogo guarda do que o jogador fez. Só valores que cabem em JSON.
## Um capítulo pode criar chaves próprias; as daqui são as que outros leem.
const DEFAULT_FLAGS := {
	"your_name": "",
	"doll_name": "",
	"door_locked": false,
	"lies": [],  # mentiras contadas a ela, por assunto: "door"
	"used_own_nail": false,  # na costura: a sua (true) ou a dela, do lenço (false)
	"stabs": 0,
	"looked_back": 0,
	"said_come": false,  # respondeu "pode vir" antes da primeira rodada
	"round": 1,  # rodada em que o capítulo 3 começa
	"hideouts": [],  # onde estava quando ela veio, um nome por rodada
	"outcome": -1,  # desfecho da primeira rodada, 0 a 2
	"swapped": false,  # foi achado e virou quem procura
	"salt_used_on_her": false,
	"gulps": 3,  # goles de água salgada que restam
	"pages": [],  # páginas e desenhos achados, por id
	"ending": "",
}
const FORUM := "FÓRUM DO OCULTO  >  Hitori Kakurenbo: relatos"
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
const REACH := 1.5
const WORLD_BUS := "World"
## A esta distância, em metros, o que chama em call_from() se cala.
const CALL_HUSH := 1.8
## Quanto o chamado cresce para quem não vai, em dB.
const CALL_LOUDER := 6.0
## Segundos sem avançar até call_from() lembrar o jogador.
const REMIND_AFTER := 32.0
## Minutos da história entre as 3h e as 5h.
const CLOCK_END := 120.0
const TEST_MEMORY := "user://memory_test.json"
const MENU := "res://scenes/menu.tscn"
## A casa japonesa, com --house=new, até todos os capítulos passarem para ela.
const NEW_HOUSE := "res://scenes/new_house.tscn"

## Como a próxima cena começa; vazio lê a linha de comando. O menu e os testes
## preenchem antes de abrir a cena: {"chapter": 3, "flags": {"swapped": true}}
## começa direto, {"resume": 0} continua de onde parou, {"resume": 6} volta ao
## capítulo 6 como foi salvo e {"new_game": true} começa sem ela lembrar de você.
static var start := {}

## Escolhas desta partida (ver DEFAULT_FLAGS). Salvas no começo de cada capítulo.
var flags := DEFAULT_FLAGS.duplicate(true)
## O que fica entre partidas (ver Memory). Do núcleo: "saves" e "chapter" (começo
## de cada capítulo e onde parou), "left_at", "runs", "endings" e "finished", que
## fica true no primeiro final e abre "Voltar ao encerramento" no menu.
var memory := {}
## Capítulo atual, a partir de 1.
var chapter := 0
## Etiqueta livre do momento, para testes e depuração. O núcleo não decide nada por ela.
var step := ""
## Minutos da história desde as 3h.
var clock := 0.0
## Luz em uso; mude com set_mood(), set_light() ou blackout().
var mood := Mood.SAFE
var room_light: float = LIGHT[Mood.SAFE][0]
var ambient_light: float = LIGHT[Mood.SAFE][1]
## Numa cena sem interação: nenhum ponto responde. Ver begin_scene().
var busy := false
## Sentado no computador.
var seated := false
## Se dá para entrar nos esconderijos agora.
var can_hide := false
## Se sair do esconderijo está proibido agora ("Ainda não.").
var must_stay_hidden := false
## Onde o jogador se escondeu por último, ou null.
var hideout: Marker3D
## Se o jogador tem a lanterna do celular e pode ligá-la com [F].
var has_phone := false
## Passos que imitam os do jogador, logo atrás dele.
var echo_steps := false
## Texto da tela final.
var end_title := "Fim do trecho"
var ended := false

var _spots: Array[Dictionary] = []
var _calling := false
var _call_number := 0
var _clock_speed := 0.0
var _fixed_hint := ""
## Muda a cada set_notes() e call_from(): o chamado antigo vê e para.
var _call_turn := 0
## O lembrete do chamado de agora, ou "".
var reminder := ""
var _set_aside: Array[Dictionary] = []
var _spots_suspended := false
var _thought_tween: Tween
var _eyes_tween: Tween
var _low_pass: AudioEffectLowPassFilter
var _base_energy := {}

@onready var player: Player = $Player
@onready var doll: Doll = $Doll
@onready var house: ChangingHouse = $House
@onready var terminal: Terminal = $Ui/Terminal
@onready var diary := Diary.new()
@onready var pause_menu := PauseMenu.new()
## A casa viva, os passos do jogador e o eco. Cala-se sozinha antes da tensão.
@onready var ambience := HouseAmbience.new()
## Para telas próprias de um capítulo.
@onready var ui: CanvasLayer = $Ui
## Tela preta por cima da casa e por baixo dos textos.
@onready var black: ColorRect = $Ui/Black
@onready var phone: SpotLight3D = $Player/Camera/PhoneLight
## Câmera no lugar do monitor, usada no reflexo do capítulo 4.
@onready var reflection: SubViewport = $Reflection
@onready var seat: Marker3D = $House/ComputerSeat
@onready var hideouts: Node3D = $House/Hideouts
@onready var tv_sound: AudioStreamPlayer3D = $House/TvScreen/Static
@onready var breath: AudioStreamPlayer = $Breath
@onready var drone: AudioStreamPlayer = $Drone
@onready var _computer_light: OmniLight3D = $House/ComputerLight
@onready var _lamp: MeshInstance3D = $House/PaperLamp
@onready var _paper: MeshInstance3D = $House/ShojiPaper
@onready var _tv_screen: MeshInstance3D = $House/TvScreen
@onready var _environment: Environment = $WorldEnvironment.environment
@onready var _knock: AudioStreamPlayer3D = $Knock
@onready var _ping: AudioStreamPlayer3D = $Ping
@onready var _echo: AudioStreamPlayer3D = $EchoSteps
@onready var _effect: AudioStreamPlayer = $Sting
@onready var _her_text: RichTextLabel = $Ui/HerText
@onready var _thought: Label = $Ui/Thought
@onready var _notes: Label = $Ui/Notes
@onready var _hint: Label = $Ui/Hint
@onready var _center: Label = $Ui/Ending


func _enter_tree() -> void:
	if "--house=new" in OS.get_cmdline_user_args() and $House.scene_file_path != NEW_HOUSE:
		_use_new_house()


func _ready() -> void:
	randomize()
	get_tree().auto_accept_quit = false
	var options := start if not start.is_empty() else read_options(OS.get_cmdline_user_args())
	start = {}
	# Começar direto num capítulo é teste: não toca na memória de quem joga.
	if options.has("chapter") and Memory.path == Memory.PATH:
		Memory.path = TEST_MEMORY
	memory = Memory.load_all()
	if options.get("new_game", false):
		forget_player(memory)
	_setup_audio()
	Settings.load_all()
	apply_settings()
	for light: Light3D in $House/Lights.get_children():
		_base_energy[light] = light.light_energy
	doll.player = player
	doll.vanish()
	house.player = player
	terminal.hour = clock_text
	terminal.looked_back.connect(_look_back)
	terminal.left_chair.connect(stand_up)
	player.stepped.connect(_on_player_step)
	_tv_screen.visible = false
	$House/Knife.visible = false
	$House/Lights/Tv.visible = false
	# O vulto do jogador só existe para a câmera do reflexo.
	for part: VisualInstance3D in $Reflection/You.find_children("*", "VisualInstance3D", true, false):
		part.layers = 2
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	diary.game = self
	add_child(diary)
	pause_menu.game = self
	add_child(pause_menu)
	ambience.game = self
	add_child(ambience)
	_play_from(_prepare(options))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit()


func _process(delta: float) -> void:
	_update_light()
	if _clock_speed > 0.0:
		advance_clock(delta / 60.0 * _clock_speed)
	_hint.text = _fixed_hint
	_hint.visible = not terminal.visible
	_notes.visible = not terminal.visible
	_thought.visible = not terminal.visible
	if seated or busy or not _fixed_hint.is_empty():
		return
	if player.is_hidden:
		_hint.text = "" if must_stay_hidden else "[E] Sair"
		return
	var spot := spot_in_reach()
	if not spot.is_empty():
		_hint.text = "[E] " + spot.label
	elif can_hide and hideout_in_reach() != null:
		_hint.text = "[E] Esconder-se"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		interacted.emit()
		_interact()
	elif event.is_action_pressed("light") and has_phone and not seated and not busy:
		phone.visible = not phone.visible
		play(Sfx.key_click(), -8.0)
	elif event.is_action_pressed("restart") and ended:
		get_tree().reload_current_scene()
	elif event.is_action_pressed("ui_cancel"):
		if ended:
			leave_to_menu()
		else:
			pause_menu.open()


## Troca a casa da cena pela japonesa, e leva junto o que game.tscn põe perto do
## computador e da porta. Sai com a casa antiga.
func _use_new_house() -> void:
	var old: ChangingHouse = $House
	var new: ChangingHouse = (load(NEW_HOUSE) as PackedScene).instantiate()
	var move := func(item: Node3D, place: String) -> void:
		var from: Node3D = old.get_node("Places/" + place)
		var to: Node3D = new.get_node("Places/" + place)
		item.transform = to.transform * from.transform.affine_inverse() * item.transform
	for item: Node3D in [$Reflection/Camera, $Reflection/You, $Reflection/FaceLight, $Ping]:
		move.call(item, "computer")
	for item: Node3D in [$Player, $Start]:
		move.call(item, "front_door")
	var index := old.get_index()
	remove_child(old)
	old.free()
	add_child(new)
	move_child(new, index)
	# A lua do céu fica de onde vem a luz.
	var sky: ShaderMaterial = $WorldEnvironment.environment.sky.sky_material
	sky.set_shader_parameter("moon_direction", (new.get_node("Lights/Moon") as Node3D).basis.z)


# --- Capítulos e salvamento -------------------------------------------------

## Lê --chapter=N, --flag=nome:valor (pode repetir) e --continue.
static func read_options(args: PackedStringArray) -> Dictionary:
	var options := {}
	var given := {}
	for arg in args:
		if arg.begins_with("--chapter="):
			options.chapter = int(arg.trim_prefix("--chapter="))
		elif arg == "--continue":
			options.resume = 0
		elif arg.begins_with("--flag="):
			var parts := arg.trim_prefix("--flag=").split(":", true, 1)
			var json := JSON.new()
			var is_json := parts.size() == 2 and json.parse(parts[1]) == OK
			given[parts[0]] = json.data if is_json else (parts[1] if parts.size() == 2 else true)
	if not given.is_empty():
		options.flags = given
	return options


## Cria um capítulo ou parte de capítulo (qualquer Chapter), pronto para play().
## Prefira Chapter.run_part(), que também joga e remove.
func make_part(path: String) -> Chapter:
	var part: Chapter = load(path).new()
	part.game = self
	add_child(part)
	return part


## Tira a parte da cena. Os pontos e o que ela deixou rodando acabam junto.
func drop_part(part: Chapter) -> void:
	var is_alive := func(s: Dictionary) -> bool: return s.action.get_object() != part
	_spots = _spots.filter(is_alive)
	_set_aside = _set_aside.filter(is_alive)
	part.queue_free()


## Grava a memória entre partidas, com a hora em que o jogador esteve aqui.
func remember() -> void:
	memory.left_at = Time.get_unix_time_from_system()
	Memory.save_all(memory)


## Tira de [param from] quem jogou e a visita interrompida. Os finais vistos, o começo
## do encerramento e os sorteios da última partida (para não repetir) ficam.
static func forget_player(from: Dictionary) -> void:
	for key: String in ["name", "unfinished", "left_at"]:
		from.erase(key)


## Se há partida para continuar com {"resume": 0}.
static func has_save(from: Dictionary) -> bool:
	return from.get("saves", {}).has(str(int(from.get("chapter", 0))))


func quit() -> void:
	if memory.has("name"):
		remember()
	get_tree().quit()


## Volta ao menu. Conta como sair: ela sabe que você saiu e por quanto tempo.
func leave_to_menu() -> void:
	if memory.has("name"):
		remember()
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU)


## Põe as opções em uso. Capítulo que mexer no campo de visão do jogador devolve
## com isto.
func apply_settings() -> void:
	Settings.apply(get_window())
	player.camera.fov = Settings.values.fov
	# Texto maior precisa de mais largura, senão passa do pé da tela.
	_thought.offset_left = 200.0 / pow(get_window().content_scale_factor, 2.0)
	_thought.offset_right = -_thought.offset_left


## Deixa flags, relógio e casa como o começo pede e devolve o primeiro capítulo.
func _prepare(options: Dictionary) -> int:
	var first := clampi(int(options.get("chapter", 1)), 1, CHAPTERS.size())
	var given := {}
	if options.has("resume"):
		first = int(options.resume) if int(options.resume) > 0 else int(memory.get("chapter", 0))
		var save: Dictionary = memory.get("saves", {}).get(str(first), {})
		first = first if not save.is_empty() else 1
		given = save.get("flags", {})
		clock = float(save.get("clock", 0.0))
	elif options.has("chapter"):
		for i in first:
			var part := make_part(CHAPTERS[i])
			given.merge(part.fake_flags(), true)
			drop_part(part)
	given.merge(options.get("flags", {}), true)
	for key: String in given:
		if not DEFAULT_FLAGS.has(key):
			push_warning("flag fora de DEFAULT_FLAGS: " + key)
		flags[key] = _as_flag(key, given[key])
	_build_spots()
	for i in first - 1:
		var part := make_part(CHAPTERS[i])
		part.settle()
		drop_part(part)
	return first


## JSON só tem número quebrado: devolve o tipo que a flag tinha.
static func _as_flag(key: String, value: Variant) -> Variant:
	match typeof(DEFAULT_FLAGS.get(key)):
		TYPE_INT:
			return int(value)
		TYPE_BOOL:
			return bool(value)
		TYPE_STRING:
			return str(value)
		TYPE_ARRAY:
			return Array(value).duplicate()
	return value


func _play_from(first: int) -> void:
	if first > 1:
		close_eyes()
		open_eyes(1.5)
	for number in range(first, CHAPTERS.size() + 1):
		chapter = number
		save_checkpoint()
		diary.prepare(number)
		var part := make_part(CHAPTERS[number - 1])
		await part.play()
		drop_part(part)
		set_hint("")
		set_notes("")
		resume_spots()
	_finish()


## O começo do capítulo, ou de um trecho dele que as flags sabem retomar.
## Sem left_at: a hora da última visita ainda vai ser usada na conversa.
func save_checkpoint() -> void:
	var saves: Dictionary = memory.get_or_add("saves", {})
	saves[str(chapter)] = {"flags": flags.duplicate(true), "clock": clock}
	memory.chapter = chapter
	Memory.save_all(memory)


func _finish() -> void:
	memory.unfinished = false
	memory.finished = true
	memory.runs = int(memory.get("runs", 0)) + 1
	memory.erase("chapter")
	if flags.ending != "":
		var endings: Array = memory.get_or_add("endings", [])
		if flags.ending not in endings:
			endings.append(flags.ending)
	remember()
	step = "fim"
	ended = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show_center(end_title + "\n\n[R] De novo     [Esc] Menu")


# --- Pontos de interação ----------------------------------------------------

## Cria (ou troca, se o id já existe) um ponto que responde a [E].
func add_spot(id: String, at: Vector3, label: String, action: Callable) -> void:
	remove_spot(id)
	_spots.append({"id": id, "at": at, "label": label, "action": action})


## Ponto que só mostra um pensamento.
func add_note(id: String, at: Vector3, label: String, text: String) -> void:
	add_spot(id, at, label, think.bind(text, 2.5 + text.length() * 0.045))


func remove_spot(id: String) -> void:
	_spots = _spots.filter(func(s: Dictionary) -> bool: return s.id != id)


## Cria um ponto, espera (await) o jogador usá-lo e o remove.
func wait_for_spot(id: String, at: Vector3, label: String) -> void:
	add_spot(id, at, label, remove_spot.bind(id))
	while await spot_used != id:
		pass


## O ponto {id, at, label, action} com esse id, ou {}.
func find_spot(id: String) -> Dictionary:
	for spot in _spots:
		if spot.id == id:
			return spot
	return {}


## O ponto que responderia a [E] agora, ou {}.
func spot_in_reach() -> Dictionary:
	var best := {}
	var best_facing := 0.8
	for spot in _spots:
		var offset: Vector3 = spot.at - player.camera.global_position
		if Vector2(offset.x, offset.z).length() > REACH or _is_behind_wall(spot.at):
			continue
		var facing := (-player.camera.global_basis.z).dot(offset.normalized())
		if facing > best_facing:
			best = spot
			best_facing = facing
	return best


## Guarda todos os pontos de agora: nenhum responde até resume_spots(). Os criados
## no meio-tempo valem, e servem para uma cena com pontos só dela. Os esconderijos
## dependem de can_hide.
func suspend_spots() -> void:
	if _spots_suspended:
		return
	_spots_suspended = true
	_set_aside = _spots
	_spots = []


## Devolve os pontos guardados e tira os que nasceram depois. Sem nada guardado,
## não faz nada. O fim de cada capítulo também chama.
func resume_spots() -> void:
	if not _spots_suspended:
		return
	_spots_suspended = false
	_spots = _set_aside
	_set_aside = []


## Prende o jogador numa cena: nenhum ponto responde e ele não anda.
func begin_scene(can_look := false) -> void:
	busy = true
	player.can_walk = false
	player.can_look = can_look


func end_scene() -> void:
	busy = false
	player.can_walk = true
	player.can_look = true


func _interact() -> void:
	if seated or busy:
		return
	if player.is_hidden:
		leave_hideout()
		return
	var spot := spot_in_reach()
	if not spot.is_empty():
		spot.action.call()
		spot_used.emit(spot.id)
	elif can_hide and hideout_in_reach() != null:
		hide_in(hideout_in_reach())


## O que sempre está na casa. Os capítulos trocam pelo id.
func _build_spots() -> void:
	add_spot("pc", house.at("computer", Vector3(0.0, 0.95, 0.35)), "Usar o computador", _use_computer)
	if flags.door_locked:
		_add_locked_door()
	else:
		add_spot("porta", house.at("front_door", Vector3(0.0, 1.0, 0.07)), "Trancar a porta", _lock_door)
	add_note("sapatos", house.at("step", Vector3(0.3, 0.1, 0.0)), "Olhar", "Três pares. O menor nunca saiu daqui.")
	add_note("altar", house.at("altar", Vector3(0.0, 0.9, 0.3)), "Olhar", "Os avós. O papai.\nEla não está aqui. Ninguém teve coragem de pôr a foto.")
	add_note("futon", house.at("kids_futon", Vector3(0.0, 0.1, 0.0)), "Olhar", "Eram dois futons. Este ninguém dobrou desde aquela noite.")
	add_note("manequim", house.at("mannequin", Vector3(0.0, 1.1, 0.0)), "Olhar", "A mamãe costurava as nossas roupas nele.\nParou no tamanho 10.")
	add_note("tv", house.at("tv", Vector3(0.0, 0.7, 0.2)), "Olhar", "Desligada. Desde que acabou o sinal antigo, ela só chiaria.")
	add_note("geladeira", house.at("fridge", Vector3(0.0, 1.0, 0.0)), "Olhar", "Vazia. Na porta, um desenho: duas crianças e um boneco.\nAs três figuras de mãos dadas.")
	add_note("banheira", house.at("tub", Vector3(0.08, 0.5, 0.13)), "Olhar", "Cheia até a borda. A água está limpa.\nA casa está fechada há anos.")


func _lock_door() -> void:
	flags.door_locked = true
	play(Sfx.knock(), -10.0)
	think("Trancada.", 2.0)
	_add_locked_door()


func _add_locked_door() -> void:
	add_note("porta", house.at("front_door", Vector3(0.0, 1.0, 0.07)), "Olhar", "Trancada. Por dentro.")


# --- Esconderijos -----------------------------------------------------------

## O esconderijo que responderia a [E] agora, ou null. Não olha can_hide.
func hideout_in_reach() -> Marker3D:
	for spot: Marker3D in hideouts.get_children():
		var offset := spot.global_position - player.global_position
		offset.y = 0.0
		if offset.length() < 1.6 and (offset.length() < 0.7 or (-player.global_basis.z).dot(offset.normalized()) > 0.55):
			if not _is_behind_wall(spot.global_position):
				return spot
	return null


## O nome do esconderijo como ela o diz.
func hideout_name(spot: String) -> String:
	if spot == "GuestWardrobeSpot" and not house.rooms.is_empty():
		return "no armário da sala"
	return HIDEOUT_NAMES[spot]


## Se o ponto é de outro cômodo e há parede no meio. Na casa japonesa os cômodos se
## encostam, e um armário estaria ao alcance do outro lado.
func _is_behind_wall(point: Vector3) -> bool:
	if house.rooms.is_empty() or house.room_at(point) == house.room_at(player.global_position):
		return false
	var query := PhysicsRayQueryParameters3D.create(player.camera.global_position, point, Doll.SIGHT_MASK, [player.get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Esconde o jogador em [param spot], filho de hideouts (com um filho "Front").
func hide_in(spot: Marker3D) -> void:
	hideout = spot
	player.enter_hideout(spot)
	_low_pass.cutoff_hz = 2600.0
	breath.play()


## Tira o jogador do esconderijo, se must_stay_hidden deixar.
func leave_hideout() -> void:
	if must_stay_hidden:
		think("Ainda não.", 1.5)
		return
	player.leave_hideout()
	_low_pass.cutoff_hz = 18000.0
	breath.stop()


## O chão diante do esconderijo atual: onde ela para.
func hideout_front() -> Vector3:
	return hideout.get_node("Front").global_position


# --- O computador -----------------------------------------------------------

## O monitor pulsa e o aviso toca até o jogador atender (await). O primeiro toque
## vem em [param first_ring] segundos. Depois, em geral, sit_down().
func call_to_computer(first_ring := 0.0) -> void:
	_calling = true
	_ring(first_ring)
	show_goal("ir ao computador")
	await computer_answered
	set_notes("")
	_calling = false


## Senta e abre o fórum. A conversa é com as funções de terminal. Para deixar o
## jogador levantar com [Esc], terminal.can_leave = true.
func sit_down() -> void:
	seated = true
	player.can_walk = false
	player.can_look = false
	player.enter_hideout(seat)
	terminal.open(true, FORUM)


func stand_up() -> void:
	terminal.close()
	stand_by_computer()
	player.can_walk = true
	player.can_look = true
	seated = false


## Põe o jogador de pé diante do computador.
func stand_by_computer() -> void:
	player.place_at(house.at("beside_computer", Vector3(0.0, 0.02, 0.0)), house.facing("beside_computer"))


func _use_computer() -> void:
	if _calling:
		computer_answered.emit()
	else:
		think("Nenhuma mensagem nova.", 2.0)


func _ring(first_ring: float) -> void:
	_call_number += 1
	var call_number := _call_number
	# Quem ouviu um toque cedo ganha um segundo a mais antes do seguinte.
	var gap := 8.0 if first_ring >= 9.0 else 9.0
	if first_ring > 0.0:
		await wait(first_ring)
	while _calling and call_number == _call_number:
		_ping.play()
		await wait(gap)
		gap = 8.0


func _look_back() -> void:
	if not terminal.visible:
		return
	flags.looked_back += 1
	terminal.visible = false
	player.rotation.y = seat.global_rotation.y + PI
	await wait(1.7)
	player.rotation.y = seat.global_rotation.y
	terminal.visible = true


# --- Luz --------------------------------------------------------------------

## Troca a luz da casa por uma das prontas. Também devolve a luz de um apagão.
func set_mood(value: Mood) -> void:
	mood = value
	set_light(LIGHT[value][0], LIGHT[value][1])


## Luz fora das prontas, até o próximo set_mood(). Zero nos cômodos apaga
## também o céu e a lanterna.
func set_light(rooms: float, ambient: float) -> void:
	room_light = rooms
	ambient_light = ambient


## Escuro total, até a lanterna, por [param seconds] (await). Quem chama sempre
## devolve a luz com set_mood(); set_mood(mood) volta à que estava.
func blackout(seconds: float) -> void:
	set_light(0.0, 0.0)
	await wait(seconds)


## Dá a lanterna do celular ao jogador, já ligada ou não.
func give_phone(on := true) -> void:
	has_phone = true
	phone.visible = on


func _update_light() -> void:
	var noise := randf_range(0.97, 1.0) if mood == Mood.SAFE else randf_range(0.85, 1.0)
	for light: Light3D in _base_energy:
		light.light_energy = _base_energy[light] * room_light * noise
	(_paper.material_override as StandardMaterial3D).emission_energy_multiplier = 0.26 * minf(room_light, 1.0) * noise
	(_lamp.material_override as StandardMaterial3D).emission_energy_multiplier = 0.5 * room_light * noise if mood in [Mood.SAFE, Mood.MAZE] else 0.0
	_environment.ambient_light_energy = ambient_light
	# No apagão o céu some junto; no resto do tempo a lua continua lá.
	_environment.background_energy_multiplier = 1.0 if room_light > 0.0 else 0.0
	# O monitor não depende da luz da casa e pulsa quando há mensagem.
	_computer_light.light_energy = 0.8 + (1.1 * (0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)) if _calling and not seated else 0.0)
	phone.light_energy = 0.0 if player.is_hidden or room_light <= 0.0 else 3.0 * randf_range(0.95, 1.0)


# --- Textos -----------------------------------------------------------------

## Pensamento do jogador, embaixo da tela. O novo troca o anterior. Com texto dela
## na tela, fica acima dele.
func think(text: String, seconds: float) -> void:
	if _thought_tween != null:
		_thought_tween.kill()
	_lift_thought(not _her_text.text.is_empty())
	_thought.text = text
	_thought_tween = create_tween()
	_thought_tween.tween_property(_thought, "modulate:a", 0.95, 0.3)
	_thought_tween.tween_interval(seconds)
	_thought_tween.tween_property(_thought, "modulate:a", 0.0, 0.8)


## Some com o pensamento na hora.
func clear_thought() -> void:
	if _thought_tween != null:
		_thought_tween.kill()
	_thought.modulate.a = 0.0


## Texto dela na tela, tremido. Fica até say(""). Aceita BBCode.
func say(text: String) -> void:
	_her_text.text = "" if text.is_empty() else "[center][shake rate=6 level=5]%s[/shake][/center]" % text
	# Quando ela se cala, o pensamento não desce: quem está lendo não perde a linha.
	if not text.is_empty() and _thought.modulate.a > 0.0:
		_lift_thought(true)


func _lift_thought(up: bool) -> void:
	_thought.anchor_top = 0.61 if up else 0.78
	_thought.anchor_bottom = _thought.anchor_top + 0.22


## Texto parado no meio da tela, visível também no preto. "" some com ele.
func show_center(text: String) -> void:
	_center.text = text
	_center.visible = not text.is_empty()


## O que fazer agora, no canto da tela. "" limpa a lista e cala o chamado.
func set_notes(text: String) -> void:
	_notes.text = text
	reminder = ""
	_call_turn += 1


## O mesmo, sem calar o chamado: vem logo depois de call_from() ou call_to_hide(), e
## some com o próximo set_notes() ou chamado.
func show_goal(text: String) -> void:
	_notes.text = "- " + text


## Chama o jogador até [param at] com [param sound] (função que devolve um som; vazia,
## não toca nada), a cada [param every] segundos. Quem demora ouve o pensamento
## [param hint]. O som cresce para quem demora e se cala para quem chega perto: o
## que estava ali parou de mexer. Vale até set_notes("") ou outro chamado. Não
## precisa de await.
func call_from(at: Vector3, sound: Callable, hint := "", every := 7.0, volume := -4.0) -> void:
	set_notes("")
	reminder = hint
	var turn := _call_turn
	var until_sound := 2.0
	var until_reminder := REMIND_AFTER
	var louder := 0.0
	while turn == _call_turn:
		await next_frame()
		if turn != _call_turn:
			return
		if busy or seated or player.is_hidden:
			continue
		var delta := get_process_delta_time()
		until_sound -= delta
		until_reminder -= delta
		if until_sound <= 0.0 and sound.is_valid():
			until_sound = every
			var away := Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length()
			if away > CALL_HUSH:
				play_at(sound.call(), at, volume + louder, 6.0)
				louder = minf(louder + 1.0, CALL_LOUDER)
		if until_reminder <= 0.0 and not hint.is_empty() and _thought.modulate.a < 0.05:
			until_reminder = REMIND_AFTER * 1.5
			think(hint, 5.5)


## Chama para um esconderijo: a porta do armário mais perto range sozinha, menos a de
## [param except]. Os fechados com linha estão longe demais para serem escolhidos.
func call_to_hide(hint: String, except: Marker3D = null) -> void:
	var best := Vector3.INF
	for spot: Marker3D in hideouts.get_children():
		var front: Vector3 = spot.get_node("Front").global_position
		var is_better := front.distance_to(player.global_position) < best.distance_to(player.global_position)
		if spot != except and spot.name != "TubSpot" and is_better:
			best = front
	call_from(best + Vector3.UP, DollEyesSound.wood_creak, hint, 8.0, -7.0)


## Dica embaixo da tela, no lugar das que o jogo mostra sozinho, até set_hint("").
## Aparece também durante begin_scene(). O fim do capítulo limpa.
func set_hint(text: String) -> void:
	_fixed_hint = text


## Leva a tela preta até [param alpha], de 0 a 1, em [param seconds] (await até
## chegar). Uma chamada nova, close_eyes() ou open_eyes() toma o lugar desta.
func fade(alpha: float, seconds: float) -> void:
	_stop_opening()
	if seconds <= 0.0:
		black.color.a = alpha
		return
	_eyes_tween = create_tween()
	_eyes_tween.tween_property(black, "color:a", alpha, seconds)
	await wait(seconds)


## Tela preta na hora (os textos continuam à vista).
func close_eyes() -> void:
	_stop_opening()
	black.color.a = 1.0


## Tira a tela preta, na hora ou em [param seconds] depois de [param delay].
func open_eyes(seconds := 0.0, delay := 0.0) -> void:
	_stop_opening()
	if seconds <= 0.0:
		black.color.a = 0.0
		return
	_eyes_tween = create_tween()
	_eyes_tween.tween_interval(delay)
	_eyes_tween.tween_property(black, "color:a", 0.0, seconds)


func _stop_opening() -> void:
	if _eyes_tween != null:
		_eyes_tween.kill()


## "uma", "duas"... até dez; depois, em algarismos.
func number_word(number: int) -> String:
	const WORDS: Array[String] = ["zero", "uma", "duas", "três", "quatro", "cinco", "seis", "sete", "oito", "nove", "dez"]
	return WORDS[number] if number < WORDS.size() else str(number)


# --- Relógio da história ----------------------------------------------------

## Adianta a história em [param minutes]. Às 5h ela para e avisa.
func advance_clock(minutes: float) -> void:
	if clock >= CLOCK_END:
		return
	clock = minf(clock + minutes, CLOCK_END)
	if clock >= CLOCK_END:
		stop_clock()
		clock_ran_out.emit()


## Leva a história até [param minute] depois das 3h. Nunca volta.
func advance_clock_to(minute: float) -> void:
	advance_clock(maxf(minute - clock, 0.0))


## O relógio anda sozinho: [param speed] minutos da história por minuto jogado.
func run_clock(speed := 1.0) -> void:
	_clock_speed = speed


func stop_clock() -> void:
	_clock_speed = 0.0


## A hora da história, como "03:25".
func clock_text() -> String:
	return "%02d:%02d" % [3 + int(clock) / 60, int(clock) % 60]


# --- Tempo e som ------------------------------------------------------------

## Espera (await) que para junto com a pausa. Use sempre no lugar de create_timer().
func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


## Próximo quadro (await), também parado na pausa. Para laços de espera.
func next_frame() -> void:
	await _tick()
	while get_tree().paused:
		await _tick()


func _tick() -> void:
	await get_tree().process_frame
	# Cena trocada no meio: não acorda mais, senão o laço de quem chamou roda sem fim.
	if not is_inside_tree():
		await tree_entered


## Som sem lugar na casa.
func play(stream: AudioStream, volume: float) -> void:
	_effect.stream = stream
	_effect.volume_db = volume
	_effect.play()


## Som num ponto da casa, abafado quando o jogador está escondido.
func play_at(stream: AudioStream, at: Vector3, volume := 0.0, unit_size := 4.0) -> void:
	var source := AudioStreamPlayer3D.new()
	source.stream = stream
	source.volume_db = volume
	source.unit_size = unit_size
	source.bus = WORLD_BUS
	add_child(source)
	source.global_position = at
	source.finished.connect(source.queue_free)
	source.play()


## Batidas na madeira em [param at] (await até depois da última).
func knock(at: Vector3, count := 3, gap := 0.55) -> void:
	for i in count:
		_knock.stream = Sfx.knock()
		_knock.global_position = at
		_knock.play()
		await wait(gap)


## Um passo dela em [param at].
func footstep(at: Vector3, lowest_pitch := 0.9) -> void:
	_echo.stream = StepSounds.step(house.floor_at(at), true)
	_echo.global_position = at
	_echo.pitch_scale = randf_range(lowest_pitch, 1.05)
	_echo.play()


## Passos dela de um ponto a outro (await até o último).
func walk_sound(from: Vector3, to: Vector3, count: int) -> void:
	var points: Array[Vector3] = []
	for i in count:
		points.append(from.lerp(to, float(i + 1) / count))
	await walk_steps(points)


## Passos dela por esses pontos, um de cada vez (await até o último).
func walk_steps(points: Array[Vector3]) -> void:
	for point in points:
		footstep(point + Vector3.UP * 0.1)
		await wait(0.62)


## Liga a TV de tubo: tela, luz e chiado. O volume é o de tv_sound.
func turn_tv_on() -> void:
	_tv_screen.visible = true
	$House/Lights/Tv.visible = true
	tv_sound.play()


# --- O boneco ---------------------------------------------------------------

## O boneco parado espera. Quem chega a [param distance] dele fica sem luz por um
## instante, e ele some. Com [param leaves_arm], fica o braço no chão.
func vanish_doll_when_near(distance: float, leaves_arm := false) -> void:
	while doll.visible:
		if player.global_position.distance_to(doll.global_position) < distance and doll.is_seen():
			var left := doll.global_position
			await blackout(0.35)
			doll.vanish()
			set_mood(mood)
			if leaves_arm:
				house.put_torn_arm(doll.lose_arm(), left, player.global_position)
			return
		await next_frame()


func _on_player_step() -> void:
	if not echo_steps:
		return
	# Sempre um passo depois do seu, e um a mais quando você para.
	await wait(0.3)
	_step_behind()
	await wait(0.75)
	if echo_steps and Vector2(player.velocity.x, player.velocity.z).length() < 0.1 and not _echo.playing:
		_step_behind()


func _step_behind() -> void:
	footstep(player.global_position + player.global_basis.z * 1.9, 0.92)


func _setup_audio() -> void:
	var bus := AudioServer.get_bus_index(WORLD_BUS)
	if bus == -1:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, WORLD_BUS)
		AudioServer.add_bus_effect(bus, AudioEffectLowPassFilter.new())
	_low_pass = AudioServer.get_bus_effect(bus, 0)
	_low_pass.cutoff_hz = 18000.0
	for source: AudioStreamPlayer3D in [tv_sound, _knock, _echo, _ping]:
		source.bus = WORLD_BUS
	Sfx.make_together([Sfx.tv_static, Sfx.breath, Sfx.drone, Sfx.ping, Sfx.knock])
	tv_sound.stream = Sfx.tv_static()
	_knock.stream = Sfx.knock()
	_echo.stream = Sfx.footstep()
	_ping.stream = Sfx.ping()
	breath.stream = Sfx.breath()
	drone.stream = Sfx.drone()
	drone.volume_db = -24.0
