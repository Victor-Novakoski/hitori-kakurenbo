extends Chapter
## 6. O encerramento. Você, adulto, sai do armário, e a casa inteira é a escolha: a
## banheira, o sal, a costura, a porta e o relógio. Não há menu nem final certo. Cada
## final tem um arquivo em scripts/endings/, começa onde este o chama e termina na
## tela preta; "won" devolve a casa, para sair ou voltar pelo boneco.
##
## Deixa em game.flags.ending o id do final; o núcleo o guarda na memória.

const Unsewing := preload("res://scripts/endings/unsewing.gd")
const WallClock := preload("res://scripts/endings/wall_clock.gd")
const TooLate := preload("res://scripts/endings/too_late.gd")
const Cup := preload("res://scripts/endings/cup.gd")
const Sounds := preload("res://scripts/sound/endings.gd")
const FOLDER := "res://scripts/endings/%s.gd"

## Quando este capítulo começa, e quantos minutos da história passam por minuto
## jogado: das 4h40 às 5h, uns 12 minutos com a casa livre. Nas cenas o relógio para.
const STARTS_AT := 100.0
const CLOCK_SPEED := 1.6
## Segundos sem usar nada até a casa dar um empurrão.
const PATIENCE := 65.0
## A tela de cada final. Quem viu entende; o nome do final não aparece.
const LAST_WORDS := {
	"won": "Ela contou até dez.",
	"burned": "Ninguém mais escreveu no tópico.",
	"swapped_place": "O par menor não está mais na entrada.",
	"too_late": "Ela ainda está brincando.\nAgora, na rua inteira.",
	"unplayed": "A luz ficou acesa.",
}

var water: SaltWater
var clock: WallClock

@onready var _tub_spot := game.house.at("tub", Vector3(0.08, 0.5, 0.13))
## No ofurô o boneco vai 16 cm mais para o fundo, senão a cabeça entra na borda.
@onready var _in_water := game.house.at("tub_water", Vector3(0.03, 0.025, -0.12 if game.house.rooms.is_empty() else -0.28))
@onready var _table := game.house.at("sewing", Vector3(-0.1, 0.8, 0.1))
@onready var _door := game.house.at("front_door", Vector3(-0.2, 1.0, 0.07))
@onready var _lantern := game.house.at("lantern", Vector3(0.0, 0.95, 0.0))
@onready var _cup_table := game.house.at("low_table", Vector3(-0.12, 0.4, 0.24))
@onready var _cup_sink := game.house.at("counter", Vector3(0.25, 0.845, 0.08))

var _name := ""
var _choice := ""
## O boneco nos braços, ou null quando ele está na água.
var _held: Node3D
## Os pontos já foram soltos, e a unha dela, tirada.
var _opened := false
var _won := false
## Na mesa de costura, até levantar de todo: nada mais decide nesse meio-tempo.
var _sewing := false
var _out_of_time := false
var _still := 0.0
var _nudges := 0
var _read_the_time := false
var _tub_label := ""


func play() -> void:
	_set_house()
	await _wake_up()
	await _read_topic()
	_give_choices()
	var ending := await _choose()
	_leave_choices()
	if ending == "won":
		await run_part(FOLDER % "won")
		ending = await _after_victory()
	game.remove_spot("pc")
	game.set_notes("")
	match ending:
		"won":
			await _walk_out()
		"too_late":
			await _too_late()
		_:
			await run_part(FOLDER % ending)
	_finish(ending)


# --- A volta --------------------------------------------------------------------------

## O capítulo 5 pode terminar com outra casa e outros olhos: aqui tudo volta a ser hoje.
func _set_house() -> void:
	game.step = "acordar"
	game.close_eyes()
	game.set_notes("")
	game.clear_thought()
	_name = game.flags.doll_name if game.flags.doll_name != "" else "o boneco"
	# As rodadas podem ter gasto a noite inteira: o encerramento tem o tempo dele.
	game.clock = STARTS_AT
	game.player.eye_height = Player.EYE_HEIGHT
	game.player.speed = Player.SPEED
	game.player.set_physics_process(true)
	game.player.camera.make_current()
	game.apply_settings()
	game.house.clear_props()
	game.house.set_changed(false)
	game.can_hide = false
	game.echo_steps = false
	game.house.get_node("TvScreen").visible = true
	game.house.get_node("Lights/Tv").visible = true
	game.house.get_node("Knife").visible = false
	game.tv_sound.volume_db = -20.0
	if not game.tv_sound.playing:
		game.tv_sound.play()
	game.drone.volume_db = -30.0
	if not game.drone.playing:
		game.drone.play()
	game.set_mood(Game.Mood.RITUAL)
	game.give_phone(false)
	_put_in_water()
	clock = WallClock.new()
	clock.game = game
	add_child(clock)


## Dentro do armário, no presente. Pegadas molhadas chegam até a porta e param.
func _wake_up() -> void:
	var closet := game.hideouts.get_node(_last_closet()) as Marker3D
	var front: Vector3 = (closet.get_node("Front") as Marker3D).global_position
	game.end_scene()
	game.player.place_at(Vector3(front.x, 0.02, front.z), 0.0)
	game.hide_in(closet)
	game.must_stay_hidden = true
	var out := (front - closet.global_position) * Vector3(1.0, 0.0, 1.0)
	game.house.put_wet_steps(front - out.normalized() * 0.45, out.normalized(), 2.2)
	await game.wait(2.0)
	game.open_eyes(4.0)
	await game.wait(6.0)
	game.must_stay_hidden = false
	while game.player.is_hidden:
		await game.next_frame()
	game.phone.visible = true
	game.step = "topico"
	game.think("Ninguém veio abrir.", 4.0)
	await game.wait(3.0)


## O armário em que ela acaba de achar você: a mesma regra do capítulo 5.
func _last_closet() -> String:
	var first: String = "" if game.flags.hideouts.is_empty() else game.flags.hideouts[0]
	return first if first.ends_with("WardrobeSpot") and game.hideouts.has_node(first) else "KidsWardrobeSpot"


## A mensagem nova é uma só. As regras são de outros, de 2007: ela nunca pede nada.
func _read_topic() -> void:
	await game.call_to_computer()
	game.set_notes("")
	await _sit_and_read(true)
	game.add_spot("pc", game.house.at("computer", Vector3(0.0, 0.95, 0.35)), "Reler o tópico", _sit_and_read.bind(false))


func _sit_and_read(first: bool) -> void:
	_still = 0.0
	game.sit_down()
	var terminal := game.terminal
	terminal.note("nanashi_07: achei o resto da página. pra terminar é assim:")
	terminal.note("nanashi_07: água com sal na boca, sem engolir. o que sobrar no copo vai no boneco.")
	terminal.note("nanashi_07: aí \"eu venci\", três vezes. tudo em duas horas, senão não sei.")
	terminal.note("yuki_m: e depois queima. todo mundo esquece dessa parte.")
	terminal.note("nanashi_07: yuki?")
	terminal.note("(sem respostas desde 2007)\n")
	if first:
		await terminal.pause(3.5)
		await terminal.her("ainda estou brincando", 1.5)
	else:
		terminal.note("ainda estou brincando", Terminal.HER_COLOR)
	terminal.can_leave = true
	await terminal.left_chair


# --- A casa é a escolha -----------------------------------------------------------------

func _give_choices() -> void:
	game.step = "escolher"
	water = Cup.new()
	water.game = game
	add_child(water)
	if water.gulps == 0:
		water.gulps = SaltWater.GULPS
	water.put_down(_cup_table)
	game.add_spot("copo", _cup_table + Vector3.UP * 0.05, "Pegar o copo", _take_cup)
	game.add_spot("porta", _door, "Sair", _touch_door)
	game.add_spot("lanterna", _lantern, "Olhar", _look_at_lantern)
	game.remove_spot("tv")
	_update_spots()
	game.clock_ran_out.connect(_on_clock_ran_out)
	game.run_clock(CLOCK_SPEED)
	game.show_goal("terminar a brincadeira antes das cinco")


## Espera o que o jogador faz decidir (await) e devolve o id do final. As 5h só
## contam quando nenhuma cena está no meio.
func _choose() -> String:
	_still = 0.0
	while _choice.is_empty():
		await game.next_frame()
		if game.busy or game.seated or _sewing:
			continue
		if _out_of_time:
			return "too_late"
		_update_spots()
		_let_morning_near()
		_nudge(get_process_delta_time())
	return "too_late" if _choice == "door" else _choice


func _on_clock_ran_out() -> void:
	_out_of_time = true


## Uma cena começa: a hora não passa enquanto ela dura.
func _pause_night() -> void:
	game.stop_clock()
	_still = 0.0


func _resume_night() -> void:
	_still = 0.0
	if _choice.is_empty() and not _won:
		game.run_clock(CLOCK_SPEED)


## O céu ainda é noite, mas a casa já não é tão escura.
func _let_morning_near() -> void:
	var near := smoothstep(108.0, Game.CLOCK_END, game.clock)
	game.set_light(Game.LIGHT[Game.Mood.RITUAL][0], lerpf(Game.LIGHT[Game.Mood.RITUAL][1], 0.36, near))


func _update_spots() -> void:
	_update_clock_spot()
	var label := ""
	if _held != null:
		label = "Devolver %s à água" % _name
	elif water != null and water.in_mouth:
		label = "Jogar o copo em %s" % _name
	else:
		label = "Tirar %s da água" % _name
	if label != _tub_label:
		_tub_label = label
		game.add_spot("banheira", _tub_spot, label, _use_tub)
	if _won:
		return
	var at_table := "Olhar" if _held == null else "Voltar à costura" if _opened else "Desfazer a costura"
	if at_table != game.find_spot("costura").get("label", ""):
		if _held != null:
			game.add_spot("costura", _table, at_table, _unsew)
		else:
			game.add_note("costura", _table, "Olhar", "A tesoura, a linha, o lenço da mamãe.\nFalta quem estava aqui.")
	# Sem água no copo, a cozinha ainda tem sal.
	var dry := water.gulps == 0 and not water.in_mouth
	if dry and game.find_spot("sal").is_empty():
		game.add_spot("sal", _cup_sink, "Encher o copo de água com sal", _fill_cup)


## O relógio fica numa parede fina: da cozinha, do outro lado, não se vê.
func _update_clock_spot() -> void:
	var can_see := not _won and clock.to_local(game.player.global_position).z > 0.0
	if not can_see:
		game.remove_spot("relogio")
	elif game.find_spot("relogio").is_empty():
		if _read_the_time:
			game.add_spot("relogio", clock.position, "Esperar as cinco horas", _wait_for_five)
		else:
			game.add_spot("relogio", clock.position, "Ver as horas", _read_clock)


func _take_cup() -> void:
	_still = 0.0
	game.remove_spot("copo")
	water.take()
	game.play(RoundSounds.gulp(), -20.0)
	game.think("Água com sal. Você não o trouxe até aqui.", 4.5)


func _fill_cup() -> void:
	_still = 0.0
	game.remove_spot("sal")
	game.remove_spot("copo")
	water.gulps = SaltWater.GULPS
	water.take()
	game.play_at(RoundSounds.splash(), _cup_sink, -14.0)
	game.think("O sal ainda está no pote.", 3.0)


func _use_tub() -> void:
	_still = 0.0
	if _held != null:
		_drop_held()
		_put_in_water()
		game.play_at(RoundSounds.splash(), _tub_spot, -10.0)
	elif water != null and water.in_mouth:
		_choice = "won"
	else:
		game.doll.vanish()
		_hold_doll()
		game.play_at(RoundSounds.splash(), _tub_spot, -14.0)
		game.think("Só um boneco.\nPesa menos do que pesava." if _won else "%s está pingando.\nA costura já está meio frouxa." % _name, 4.5)
	_update_spots()


func _put_in_water() -> void:
	game.doll.appear(_in_water, 0.6)
	game.doll.rotation = Vector3(-PI / 2.0, game.house.facing("tub", PI), 0.0)


## No colo, de costas para quem o carrega.
func _hold_doll() -> void:
	_held = load("res://assets/doll/doll.glb").instantiate()
	(_held.get_node("ArmLeft") as Node3D).visible = game.doll.get_node("ArmLeft").visible
	for part: MeshInstance3D in _held.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.player.camera.add_child(_held)
	_held.scale = Vector3.ONE * 0.42
	_held.position = Vector3(-0.17, -0.50, -0.50)
	_held.rotation = Vector3(-0.35, PI - 0.5, 0.12)
	# A luz do celular passa por cima dele: sem esta, só se veria um vulto.
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.85, 0.92, 1.0)
	glow.light_energy = 0.35
	glow.omni_range = 0.9
	glow.position = Vector3(0.0, 1.1, -0.9)
	_held.add_child(glow)


func _drop_held() -> void:
	if _held != null:
		_held.queue_free()
		_held = null


## Sair sem encerrar é o que você já fez uma vez. A segunda é escolha.
func _touch_door() -> void:
	_still = 0.0
	if _won:
		_choice = "won"
	elif game.find_spot("porta").label == "Sair":
		game.think("Da outra vez foi por aqui.\nVocê também não avisou.", 5.0)
		game.add_spot("porta", _door, "Sair de novo", _touch_door)
	else:
		_choice = "door"


func _read_clock() -> void:
	_still = 0.0
	var minute := int(game.clock) % 60
	game.think("%s e %s." % ["Quatro", _in_words(minute)] + "\nÀs cinco acabam as duas horas.", 5.0)
	_read_the_time = true
	game.remove_spot("relogio")
	_update_clock_spot()


func _in_words(minute: int) -> String:
	const TENS := {3: "trinta", 4: "quarenta", 5: "cinquenta"}
	const UNITS: Array[String] = ["", "um", "dois", "três", "quatro", "cinco", "seis", "sete", "oito", "nove"]
	return TENS[minute / 10] + (" e " + UNITS[minute % 10] if minute % 10 > 0 else "")


## Ficar olhando os ponteiros. Dá para desistir andando.
func _wait_for_five() -> void:
	game.clear_thought()
	game.player.snap_look_at(clock.position, 0.8)
	game.run_clock((Game.CLOCK_END - game.clock) * 60.0 / 9.0)
	var from := game.player.global_position
	while not _out_of_time and _choice.is_empty() and from.distance_to(game.player.global_position) < 0.35:
		await game.next_frame()
	game.player.can_look = true
	_resume_night()
	if _out_of_time:
		game.stop_clock()


func _look_at_lantern() -> void:
	_still = 0.0
	if _held != null:
		game.think("Enquanto ela estiver brincando, não.", 4.5)
	else:
		game.think("A vela está acesa.\nAlguém cuida dela.", 4.5)


func _unsew() -> void:
	_pause_night()
	_sewing = true
	var sewing := game.make_part(FOLDER % "unsewing") as Unsewing
	_show_cup(false)
	_drop_held()
	await sewing.open(_opened)
	if not _opened:
		await sewing.unpick()
		await sewing.take_out()
		_opened = true
	match await sewing.decide(_why_not_her_name()):
		Unsewing.Choice.OWN_NAIL:
			await sewing.swap()
			await sewing.pack_up(true)
			_choice = "swapped_place"
		Unsewing.Choice.NAME:
			await sewing.let_go()
			await sewing.pack_up(true)
			_choice = "unplayed"
		_:
			await sewing.pack_up(false)
			_hold_doll()
	game.drop_part(sewing)
	game.step = "escolher"
	_sewing = false
	_show_cup(true)
	_resume_night()


## O que falta para poder chamá-la pelo nome; "" quando nada falta.
func _why_not_her_name() -> String:
	if game.flags.salt_used_on_her:
		return "O sal secou no pano, em volta do rasgo.\nFoi você que jogou. Não dá para pedir nada a ela agora."
	if not Diary.PAGES.keys().all(func(id: String) -> bool: return id in game.flags.pages):
		return "Falta dizer de quem era.\nEla arrancou o nome do diário e espalhou pela casa."
	return ""


## O copo na mão não aparece por cima das cenas.
func _show_cup(value: bool) -> void:
	if water != null:
		water.process_mode = PROCESS_MODE_INHERIT if value else PROCESS_MODE_DISABLED
		for item in game.player.camera.get_children():
			if item.scene_file_path.ends_with("salt_cup.glb"):
				(item as Node3D).visible = value


# --- Empurrões ----------------------------------------------------------------------------

## Quem ficou um tempo sem usar nada ouve ou lembra de alguma coisa, nunca uma ordem.
func _nudge(delta: float) -> void:
	_still += delta
	if _still < PATIENCE:
		return
	_still = 0.0
	_nudges += 1
	if _held != null:
		var ideas: Array[String] = ["Os pontos da barriga são seus.\nO que está preso ali dentro, não.", "A água ainda está na banheira."]
		game.think(ideas[_nudges % 2], 5.5)
		return
	match _nudges % 4:
		1:
			for i in 4:
				game.play_at(Sounds.drip(), game.house.at("tub", Vector3(-0.02, 0.5, -0.37)), 4.0, 9.0)
				await game.wait(1.1)
			_whisper("Alguma coisa pinga no banheiro.")
		2:
			game.think("Tinha um copo na mesa da TV." if not water.is_carried() else "No tópico diziam como terminar.\nE o que faltou fazer.", 5.0)
		3:
			await game.knock(_table, 2, 0.4)
			_whisper("Veio da mesa de costura.")
		0:
			game.play_at(Sounds.chime(), clock.position, 0.0, 9.0)
			game.think("O relógio não vai esperar.", 4.0)


## Um pensamento que não interrompe uma cena que começou nesse meio-tempo.
func _whisper(text: String) -> void:
	if not game.busy and not game.seated and _choice.is_empty():
		game.think(text, 4.0)


# --- Os finais -----------------------------------------------------------------------------

## Tira da casa o que era escolha.
func _leave_choices() -> void:
	game.stop_clock()
	for id: String in ["copo", "sal", "porta", "relogio", "lanterna", "banheira", "costura"]:
		game.remove_spot(id)
	game.clock_ran_out.disconnect(_on_clock_ran_out)
	_drop_held()
	water.queue_free()
	water = null
	game.breath.stream_paused = false


## "Eu venci" foi escrito. A porta está ali; o boneco também.
func _after_victory() -> String:
	_won = true
	_choice = ""
	_tub_label = ""
	game.step = "depois"
	game.think("Acabou.", 4.0)
	game.call_from(_door, DollEyesSound.wood_creak, "A porta da frente está destrancada.", 11.0)
	game.show_goal("sair pela porta da frente")
	_update_spots()
	game.add_spot("porta", _door, "Sair", _touch_door)
	game.add_note("costura", _table, "Olhar", "Não há mais nada para desfazer.")
	_still = 0.0
	while _choice.is_empty():
		await game.next_frame()
		if game.busy or game.seated:
			continue
		_update_spots()
		if _held != null and game.find_spot("lanterna").get("label", "") != "Queimar":
			game.add_spot("lanterna", _lantern, "Queimar", func() -> void: _choice = "burned")
			game.set_notes("")
		elif _held == null and game.find_spot("lanterna").get("label", "") != "Olhar":
			game.add_note("lanterna", _lantern, "Olhar", "A vela ainda está acesa.")
		_still += get_process_delta_time()
		if _still > PATIENCE * 0.6:
			_still = 0.0
			game.think("%s ainda pinga." % _name if _held != null else "Todo mundo esquece da última parte.", 5.0)
	_drop_held()
	for id: String in ["porta", "banheira", "costura", "lanterna"]:
		game.remove_spot(id)
	return _choice


## Faltava um número.
func _walk_out() -> void:
	game.step = "porta"
	game.begin_scene()
	game.clear_thought()
	game.player.snap_look_at(_door, 0.6)
	await game.wait(1.0)
	game.close_eyes()
	game.phone.visible = false
	game.play_at(TooLate.Outside.Sounds.sliding_door(1.6, true), _door, -3.0)
	await game.wait(4.2)
	await game.knock(game.player.global_position + game.player.global_basis.z * 1.2 + Vector3.UP, 3)
	await game.wait(1.8)
	game.say(Game.COUNT_WORDS[-1])
	await game.wait(3.4)
	game.say("")
	await game.wait(1.4)


func _too_late() -> void:
	var part := game.make_part(FOLDER % "too_late") as TooLate
	part.clock = clock
	part.already_out = _choice == "door"
	await part.play()
	game.drop_part(part)


## O núcleo grava a memória logo depois deste capítulo.
func _finish(ending: String) -> void:
	game.close_eyes()
	game.clear_thought()
	game.set_notes("")
	game.flags.ending = ending
	game.end_title = LAST_WORDS[ending]
