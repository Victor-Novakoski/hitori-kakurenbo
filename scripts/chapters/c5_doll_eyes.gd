extends Chapter
## 5. Os olhos do boneco. Quem joga é ela: continua a brincadeira de 2007, procura em
## cada esconderijo e não há ninguém. A cada parte da casa em que entra
## passam meses.
##
## Vindo do capítulo 4, começa na tela preta; aberto direto, a casa clareia sozinha.
## close_eyes() no começo iguala os dois.
##
## A casa conduz: não há lista do que fazer. Um som e a única luz acesa dizem para onde
## ir, e só quem demora lê um pensamento que ajuda. Todo som tem dono: é a mãe, que
## vive a casa enquanto ela procura. O que muda em cada tempo está em
## scripts/doll_eyes/house_then.gd.

signal peeked(wardrobe: String)

const WARDROBES: Array[String] = ["KidsWardrobe", "ParentsWardrobe", "StoreWardrobe", "GuestWardrobe", "LaundryWardrobe"]
## Olhos a um palmo das ripas; e onde o boneco para na rodada 1, visto de dentro.
const AT_SLATS := 0.62
const AT_FRONT := 1.15
## Segundos procurando quem respira até o objetivo dizer o cômodo.
const LOST_AFTER := 20.0
## Como ela chama o lugar de cada armário.
const PLACES := {
	"KidsWardrobe": "no armário do nosso quarto",
	"ParentsWardrobe": "no armário da mamãe",
	"StoreWardrobe": "no armário das caixas",
	"GuestWardrobe": "no armário da sala",
	"LaundryWardrobe": "no armário da lavanderia",
}
const COUNT_GAPS: Array[float] = [1.0, 1.0, 1.1, 1.3, 1.6, 1.9, 2.2, 2.5, 2.8, 3.2]

var then: HouseThen

var _sounds := {}
var _lure: AudioStreamPlayer3D
var _hint_number := 0
## O que ela pensa quando não acha ninguém, em roda.
var _misses: Array[String] = []


func play() -> void:
	game.advance_clock_to(90.0)
	game.close_eyes()
	if game.seated:
		game.stand_up()
	game.begin_scene()
	game.set_notes("")
	await _nobody_answers()
	await _first_hideout()
	await _shoes()
	await _sewing()
	await _behind_the_sheets()
	await _cup()
	await _drawings()
	await _altar()
	await _last_light()
	await _count_again()
	await _someone()
	game.close_eyes()
	then.queue_free()
	then.restore()
	_hand_over()
	game.step = "olhos_fim"
	await game.wait(0.3)


## Quem joga volta a ser quem era, de pé diante do computador, sem o boneco à vista.
func settle() -> void:
	_hand_over()


func _hand_over() -> void:
	game.say("")
	game.clear_thought()
	game.set_notes("")
	game.doll.vanish()
	game.drone.stop()
	game.tv_sound.stop()
	game.set_mood(Game.Mood.RITUAL)
	game.player.place_at(game.house.at("beside_computer", Vector3(0.0, 0.02, 0.0)), game.house.facing("beside_computer"))
	game.end_scene()


# --- 2007 -----------------------------------------------------------------------

## Tela preta. Ela pergunta, como manda a brincadeira, e ninguém responde.
func _nobody_answers() -> void:
	game.step = "olhos_chamado"
	await game.wait(2.0)
	for i in 2:
		await game.knock(game.player.global_position + Vector3(0.0, 0.8, 0.6))
		game.say("mou ii kai?\n[font_size=22]já posso ir?[/font_size]")
		await game.wait(3.6 + i)
		game.say("")
		await game.wait(2.6)
	then = HouseThen.new()
	then.game = game
	game.add_child(then)
	then.stage()
	game.player.place_at(game.house.at("bath", Vector3(-0.05, 0.02, -0.4)), game.house.facing("bath", PI))
	await _make_sounds()
	await _think("nem um barulho.")
	await _think("então é para procurar!")
	then.outside(_sounds.crickets, -14.0)
	then.weather("petals")
	then.arms.pose("walk", 1.6)
	game.play_at(_sounds.drip, game.house.at("tub", Vector3(0.18, 0.4, 0.33)), -8.0)
	game.open_eyes(2.2)
	_update_hideouts(true)
	game.end_scene()


## Tudo de uma vez, na tela preta: cada som leva uns quadros para ser feito.
func _make_sounds() -> void:
	for sound: String in ["sewing_machine", "sliding_door", "altar_bell", "cup_break", "wood_creak", "tape", "drip", "crickets", "cicadas", "rain", "wind"]:
		_sounds[sound] = Callable(DollEyesSound, sound).call()
		await game.next_frame()


func _first_hideout() -> void:
	game.step = "olhos_criancas"
	_misses.assign(["aqui não.", "nem aqui.", "aqui também não."])
	_call_from(_sounds.wood_creak, game.house.at("kids_wardrobe", Vector3(0.0, 1.0, 0.25)), 5.0, -2.0)
	_hint("o armário do nosso quarto estalou.")
	game.show_goal("olhar no armário do nosso quarto")
	await _found_empty("KidsWardrobe", _parents_arrive)
	_stop_calling()
	game.set_notes("")
	await _think("a mamãe e o papai voltaram.")
	await _think("shh. a brincadeira não acabou.")


## Enquanto ela espia, eles chegam correndo, e a casa inteira se acende.
func _parents_arrive() -> void:
	await game.wait(1.6)
	game.play_at(_sounds.sliding_door, game.house.at("front_door", Vector3(0.0, 1.0, 0.07)), 2.0, 8.0)
	await game.wait(1.1)
	_run_through_the_house()
	then.parents_home()
	await game.wait(1.2)


func _run_through_the_house() -> void:
	for at in game.house.steps_between(game.house.at("genkan"), game.house.at("parents_room"), 8):
		game.footstep(at, 1.0)
		await game.wait(0.34)


# --- As quinas ------------------------------------------------------------------

## A entrada: os sapatos de quem se esconde não estão, e ela acha graça.
func _shoes() -> void:
	game.step = "olhos_sapatos"
	_call_from(_sounds.sliding_door, game.house.at("front_door", Vector3(0.0, 1.0, 0.07)), 7.5, -3.0)
	_hint("mexeram na porta da entrada.")
	game.show_goal("olhar os sapatos, na entrada")
	await then.next_corner("genkan")
	then.turn_year("home")
	await game.wait_for_spot("sapatos", game.house.at("step", Vector3(0.15, 0.1, 0.05)), "Olhar")
	_stop_calling()
	await _bow(0.52)
	await _think("os meus. os da mamãe. os do papai.")
	await _think("os seus não estão.")
	await _bow(HouseThen.DOLL_EYES)
	game.set_notes("")
	await _think("escondeu até os sapatos! que trapaça.")
	game.add_spot("porta", game.house.at("front_door", Vector3(0.0, 1.0, 0.07)), "Olhar", _outside_does_not_count)


func _outside_does_not_count() -> void:
	game.remove_spot("porta")
	await _think("lá fora não vale.")
	await _think("a gente combinou.")


## A máquina de costura para quando ela chega perto.
func _sewing() -> void:
	game.step = "olhos_costura"
	_play_on(_sounds.sewing_machine, game.house.at("sewing", Vector3(0.0, 0.8, 0.05)), 3.0)
	_hint("a mamãe está costurando.")
	game.show_goal("ir ao quarto de costura")
	await then.next_corner("sewing_room")
	then.turn_year("summer")
	then.weather("")
	then.outside(_sounds.cicadas, -12.0)
	while not _is_near(game.house.at("sewing", Vector3(-0.8, 0.0, 0.95)), 3.1):
		await game.next_frame()
	_stop_calling()
	await game.wait(0.8)
	await _think("parou.")
	_hint("atrás do vestido dá para se esconder.")
	game.show_goal("olhar atrás do vestido")
	await game.wait_for_spot("vestido", game.house.at("mannequin", Vector3(0.0, 0.72, 0.0)), "Espiar")
	game.begin_scene()
	game.player.snap_look_at(game.house.at("mannequin", Vector3(0.0, 0.55, 0.0)), 0.5)
	then.arms.pose("touch")
	await game.wait(0.5)
	game.play(DiarySound.paper(0.5), -16.0)
	await _bow(0.5)
	await game.wait(0.8)
	game.set_notes("")
	await _think("embaixo do vestido também não.")
	await _bow(HouseThen.DOLL_EYES)
	await _think("ele é do meu tamanho.")
	then.arms.pose("walk")
	game.end_scene()


## Lavanderia: os lençóis aparecem enquanto ela espia. Depois ela chama de novo.
func _behind_the_sheets() -> void:
	game.step = "olhos_lencois"
	_call_from(_sounds.wood_creak, game.house.at("laundry_wardrobe", Vector3(0.0, 1.0, 0.35)), 5.5, 0.0)
	_hint("tem um armário atrás de onde ficam os lençóis.")
	game.show_goal("olhar no armário da lavanderia")
	await then.next_corner("laundry")
	then.turn_year("autumn")
	then.arms.age(0.25)
	then.weather("rain")
	then.outside(_sounds.rain, -11.0)
	await _found_empty("LaundryWardrobe")
	_stop_calling()
	await _think("está ficando difícil.")
	await _think("vou chamar de novo.")
	# A batida é de quem joga: três vezes, na madeira do armário.
	var wood := _front_of("LaundryWardrobe")
	game.remove_spot("espiar_LaundryWardrobe")
	game.show_goal("bater três vezes no armário")
	for i in 3:
		await game.wait_for_spot("chamar", wood, "Bater")
		then.arms.pose("slats", 12.0)
		then.arms.knock()
		await game.knock(wood, 1, 0.35)
	_update_hideouts(true)
	then.arms.pose("walk")
	game.set_notes("")
	game.say("mou ii kai?")
	await game.wait(2.4)
	game.say("")
	await game.wait(0.8)


## Quem ouviu foi a mãe.
func _cup() -> void:
	game.step = "olhos_xicara"
	var at := game.house.at("kitchen", Vector3(0.15, 0.004, -0.45))
	then.later([at + Vector3.UP * 0.05], then.put.bind("cup", "tea_cup_broken", at, game.house.facing("kitchen", 0.7)))
	game.play_at(_sounds.cup_break, at + Vector3.UP * 0.1, 0.0, 9.0)
	await game.wait(1.3)
	# Passos que se afastam da cozinha para o quarto deles.
	await _steps_away(game.house.steps_between(game.house.at("kitchen"), game.house.at("door_parents", Vector3(0.0, 0.0, -0.6)), 6))
	_hint("foi na cozinha.")
	game.show_goal("ver o que caiu na cozinha")
	await game.wait_for_spot("xicara", at + Vector3.UP * 0.03, "Olhar")
	await _bow(0.5)
	game.set_notes("")
	await _think("a mamãe deixou cair.")
	await _think("fui eu que bati. era só para chamar.")
	await _bow(HouseThen.DOLL_EYES)


## A mãe tirou os desenhos. Ela põe todos de volta, um por um.
func _drawings() -> void:
	game.step = "olhos_desenhos"
	_call_from(_sounds.tape, game.house.at("drawings", Vector3(0.0, 1.1, 0.235)), 4.5, 3.0)
	_hint("tem alguém mexendo no nosso quarto.")
	game.show_goal("voltar ao nosso quarto")
	await then.next_corner("kids_room")
	then.turn_year("winter")
	then.arms.age(0.5)
	then.weather("snow")
	then.outside(_sounds.wind, -16.0)
	while then.drawings_up > 0 or not _is_near(game.house.at("drawings", Vector3(0.5, 0.0, 1.035)), 1.9):
		await game.next_frame()
	_stop_calling()
	await _think("a mamãe tirou os desenhos.")
	for i in HouseThen.DRAWINGS.size():
		var spot := HouseThen.DRAWINGS[i]
		var at := game.house.at("drawings", Vector3(spot.x, spot.y - 0.12, 0.0))
		if i == 0:
			_hint("a parede ficou vazia.")
			game.show_goal("pôr os desenhos de volta na parede")
		var sheet := then.drawing_sheet(i)
		then.arms.add_child(sheet)
		sheet.position = Vector3(0.0, -0.155, -0.37)
		sheet.rotation = Vector3(-0.75, 0.0, 0.03)
		then.arms.pose("hold")
		await game.wait_for_spot("desenho_%d" % i, at, "Pôr de volta")
		game.begin_scene()
		game.player.snap_look_at(at, 0.35)
		then.arms.pose("touch", 9.0)
		sheet.queue_free()
		then.hang_drawing()
		game.play(DiarySound.paper(0.45), -12.0)
		await game.wait(0.55)
		game.end_scene()
	then.arms.pose("walk")
	game.set_notes("")
	await _think("pronto. igual a antes.")
	# Do outro lado da porta, alguém chega perto, para e apaga a luz.
	await _steps_away([game.house.at("door_kids_parents", Vector3(-1.0, 0.0, 2.2)), game.house.at("door_kids_parents", Vector3(-0.5, 0.0, 1.5)), game.house.at("door_kids_parents", Vector3(-0.1, 0.0, 0.7))])
	await game.wait(2.2)
	game.play_at(DiarySound.lamp_switch(), game.house.at("door_kids_parents", Vector3(0.0, 1.2, 0.5)), 2.0, 6.0)
	then.parents_sleep()
	await game.wait(1.0)
	await _think("boa noite, mamãe.")


## O altar tem um retrato novo e outro deitado, que ninguém pôs em pé.
func _altar() -> void:
	game.step = "olhos_altar"
	_call_from(_sounds.altar_bell, game.house.at("altar", Vector3(0.0, 0.6, 0.3)), 8.0, 2.0)
	_hint("esse é o sino do altar.")
	game.show_goal("ir ao altar")
	await then.next_corner("altar_room")
	then.turn_year("years")
	then.arms.age(0.7)
	then.weather("")
	then.outside(_sounds.wind, -13.0)
	_misses.assign(["não.", "aqui também não."])
	while not then.has("photo"):
		await game.next_frame()
	await game.wait_for_spot("altar", game.house.at("altar", Vector3(0.0, 0.68, 0.25)), "Olhar")
	_stop_calling()
	await _think("o papai está na foto agora.")
	await game.wait_for_spot("retrato", game.house.at("cushion", Vector3(0.03, 0.1, 0.03)), "Olhar")
	await _bow(0.55)
	game.set_notes("")
	await _think("tem uma deitada.")
	await _think("a mamãe não consegue pôr em pé.")
	await _bow(HouseThen.DOLL_EYES)
	await _think("quem fica aqui não brinca mais.")
	await _think("eu ainda estou brincando.")


## A mãe vai embora. Os cômodos se apagam, e ela procura quase sem falar.
func _last_light() -> void:
	game.step = "olhos_vazia"
	await _steps_away(game.house.steps_between(game.house.at("veranda"), game.house.at("genkan"), 4))
	game.play_at(_sounds.sliding_door, game.house.at("front_door", Vector3(0.0, 1.0, 0.07)), 0.0, 8.0)
	await game.wait(1.8)
	await game.knock(game.house.at("front_door", Vector3(0.0, 1.0, 0.07)), 1)
	then.later([game.house.at("step", HouseThen.SHOES_WOMAN + Vector3.UP * 0.1)], _shoes_left)
	_hint("falta o armário da sala.")
	game.show_goal("olhar no armário da sala")
	await then.next_corner("tv_room")
	then.turn_year("empty")
	then.arms.age(0.85)
	_misses.assign([""])
	_call_from(_sounds.wood_creak, game.house.at("guest_wardrobe", Vector3(0.0, 1.0, 0.25)), 7.0, -2.0)
	await _found_empty("GuestWardrobe")
	_stop_calling()
	game.set_notes("")
	game.remove_spot("sapatos")


func _shoes_left() -> void:
	then.take("woman")
	game.add_spot("sapatos", game.house.at("step", Vector3(0.0, 0.1, 0.03)), "Olhar", _only_mine)


func _only_mine() -> void:
	game.remove_spot("sapatos")
	await _bow(0.52)
	await _think("ela levou os dela.")
	await _think("os meus ficaram.")
	await _bow(HouseThen.DOLL_EYES)


## De volta ao começo, ela conta de novo. A cada número passam anos, e a conta acaba
## nesta noite: é a mesma que quem joga ouviu na primeira rodada.
func _count_again() -> void:
	game.step = "olhos_contagem"
	_update_hideouts(false)
	game.remove_spot("porta")
	await _think("vou contar de novo. do começo.")
	_call_from(_sounds.wood_creak, then.tv_at, 9.0, -6.0)
	_hint("quem procura conta na sala da tv.")
	game.show_goal("contar na sala da TV")
	await then.next_corner("tv_room")
	then.turn_year("nobody")
	then.arms.age(1.0)
	then.outside(_sounds.wind, -9.0)
	await game.wait_for_spot("contar", then.tv_at, "Contar")
	_stop_calling()
	game.set_notes("")
	game.begin_scene()
	game.player.snap_look_at(then.tv_at, 0.8)
	await game.wait(0.6)
	# As mãos chegam ao rosto antes de os olhos se fecharem.
	then.arms.pose("cover", 3.0)
	await game.wait(0.7)
	await _close_eyes(1.1)
	var years: Array[AudioStream] = [_sounds.rain, null, _sounds.cicadas, null, _sounds.wind, null, _sounds.rain, null, _sounds.wind, null]
	for i in Game.COUNT_WORDS.size():
		if years[i] != null:
			then.outside(years[i], -13.0 - i)
		game.say(Game.COUNT_WORDS[i])
		await game.wait(COUNT_GAPS[i])
	game.say("")
	await game.wait(1.6)
	# Hoje. Alguém entra, a TV liga, e um armário se fecha.
	then.today()
	then.outside(_sounds.wind, -22.0)
	var ward := _last_wardrobe()
	var from := game.house.at("tv", Vector3(0.0, 0.0, 2.0))
	for i in 8:
		game.footstep(from.lerp(_front_of(ward), i / 7.0) * Vector3(1, 0, 1), 0.8)
		await game.wait(0.36)
	game.play_at(_sounds.wood_creak, _front_of(ward), 2.0, 8.0)
	await game.wait(1.6)
	then.arms.pose("walk", 2.5)
	game.open_eyes(1.2)
	await game.wait(1.6)
	await _think("tem alguém.")
	game.end_scene()


# --- Hoje -----------------------------------------------------------------------

## O armário da primeira rodada, visto do outro lado.
func _someone() -> void:
	game.step = "olhos_armario"
	var ward := _last_wardrobe()
	var place: Node3D = game.house.get_node(ward)
	var player := game.player
	var you := then.put("you", "you_hiding", place.to_global(Vector3(0.0, -0.085, -0.11)), place.rotation.y)
	var person := Person.new()
	# A mão está na boca: a cabeça só treme.
	person.rest = Vector3(0.03, 0.03, -0.04)
	person.head_share = 0.08
	person.pace = 0.55
	person.fear = 0.5
	you.add_child(person)
	_play_on(Sfx.breath(), place.to_global(Vector3(0.0, 1.0, 0.0)), 2.0)
	_lure.pitch_scale = 0.9
	_think("você veio.")
	# Só o som não basta: a respiração se ouve na casa toda.
	game.show_goal("achar quem está respirando")
	var front := place.to_global(Vector3(0.0, 0.0, AT_FRONT))
	var lost := 0.0
	# Quem vem rente à parede e se encosta nas ripas também chegou.
	while not _is_near(front, 0.6) and not _is_near(_front_of(ward), 0.6):
		if lost < LOST_AFTER and lost + get_process_delta_time() >= LOST_AFTER:
			_think("está respirando %s." % PLACES[ward])
			_hint("está respirando %s." % PLACES[ward])
			game.show_goal("olhar " + PLACES[ward])
		lost += get_process_delta_time()
		await game.next_frame()
	game.step = "olhos_frente"
	game.set_notes("")
	game.begin_scene()
	then.arms.pose("down", 2.0)
	await _stand(place, AT_FRONT - 0.22, 0.97, 1.6)
	# Igual à rodada 1: ela para na frente e fica. Lá dentro prendem a respiração.
	await game.wait(1.2)
	_stop_calling()
	person.depth = 0.0
	person.fear = 1.0
	person.blinks = false
	var glow := _inner_light(place, Color(0.62, 0.74, 1.0), 0.0)
	var closer := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	closer.tween_property(glow, "light_energy", 0.5, 5.0)
	closer.tween_property(player.camera, "fov", 44.0, 7.0)
	await game.wait(3.4)
	_light_eyes(person)
	await game.wait(1.6)
	person.blink()
	await game.wait(1.54)
	game.say("achei você.")
	await game.wait(2.4)
	# Quem se mexe é quem está lá dentro. Os braços dela é que levam o susto.
	var back := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	back.tween_property(you, "global_position", place.to_global(Vector3(0.03, -0.07, -0.17)), 0.16)
	person.depth = 1.4
	person.pace = 1.1
	game.play_at(Sfx.knock(), place.to_global(Vector3(0.0, 0.9, -0.2)), -4.0)
	then.arms.pose("touch", 16.0)
	await game.wait(1.5)
	game.say("")
	then.arms.pose("down", 2.0)
	await game.wait(1.2)
	game.say("como você cresceu.")
	await game.wait(3.2)
	game.close_eyes()
	game.say("")
	then.outside(_sounds.wind, -50.0)
	await game.wait(2.5)


## Onde quem joga se escondeu na primeira rodada. Quem não se escondeu, ou salvou quando
## a banheira ainda servia, está no armário das crianças.
func _last_wardrobe() -> String:
	var spot := "" if game.flags.hideouts.is_empty() else String(game.flags.hideouts[0]).trim_suffix("Spot")
	return spot if spot in WARDROBES else "KidsWardrobe"


## Um ponto de luz em cada olho, preso ao globo: a pálpebra o cobre.
func _light_eyes(person: Person) -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.0016
	ball.height = 0.0032
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.BLACK
	material.emission_enabled = true
	material.emission = Color(0.65, 0.78, 0.9)
	material.emission_energy_multiplier = 0.9
	ball.material = material
	for eye in person.eyes():
		var glint := MeshInstance3D.new()
		glint.mesh = ball
		eye.add_child(glint)
		glint.position = Vector3(0.0025, 0.0022, 0.0118)


# --- Procurar -------------------------------------------------------------------

## Todos os armários dão para espiar o tempo todo, não só o que chama.
func _update_hideouts(open: bool) -> void:
	for ward in WARDROBES:
		if open:
			game.add_spot("espiar_" + ward, _front_of(ward), "Espiar", _peek.bind(ward))
		else:
			game.remove_spot("espiar_" + ward)


## Espera (await) ela espiar em [param ward]. [param meanwhile] acontece às costas dela.
func _found_empty(ward: String, meanwhile := Callable()) -> void:
	game.add_spot("espiar_" + ward, _front_of(ward), "Espiar", _peek.bind(ward, meanwhile))
	while await peeked != ward:
		pass
	game.add_spot("espiar_" + ward, _front_of(ward), "Espiar", _peek.bind(ward))


## As mãos nas ripas, o olho no vão. Nunca há ninguém.
func _peek(ward: String, meanwhile := Callable()) -> void:
	var place: Node3D = game.house.get_node(ward)
	game.begin_scene()
	then.arms.pose("slats")
	var glow := _inner_light(place, Color(0.8, 0.82, 0.9), 0.0)
	await _stand(place, AT_SLATS, 0.84, 0.7)
	game.play_at(Sfx.knock(), _front_of(ward), -20.0)
	create_tween().tween_property(glow, "light_energy", 0.5, 0.8)
	var across := create_tween().set_trans(Tween.TRANS_SINE)
	var yaw := game.player.rotation.y
	across.tween_property(game.player, "rotation:y", yaw + 0.22, 1.0)
	across.tween_property(game.player, "rotation:y", yaw - 0.22, 1.5)
	across.tween_property(game.player, "rotation:y", yaw, 0.8)
	if meanwhile.is_valid():
		await meanwhile.call()
	if across.is_running():
		await across.finished
	var miss: String = "" if _misses.is_empty() else _misses.pop_front()
	_misses.append(miss)
	if miss.is_empty():
		await game.wait(1.6)
	else:
		await _think(miss)
	glow.queue_free()
	then.arms.pose("walk")
	game.end_scene()
	peeked.emit(ward)


## Leva quem joga até diante do armário, olhando para dentro dele (await).
func _stand(place: Node3D, away: float, look_height: float, seconds: float) -> void:
	var player := game.player
	var spot := place.to_global(Vector3(0.0, 0.0, away))
	spot.y = player.global_position.y
	var yaw := player.rotation.y + angle_difference(player.rotation.y, place.global_rotation.y)
	var pitch := atan2(look_height - player.eye_height, away)
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tween.tween_property(player, "global_position", spot, seconds)
	tween.tween_property(player, "rotation:y", yaw, seconds)
	tween.tween_property(player.camera, "rotation:x", pitch, seconds)
	await tween.finished


func _inner_light(place: Node3D, color: Color, energy: float) -> OmniLight3D:
	var glow := OmniLight3D.new()
	glow.light_color = color
	glow.light_energy = energy
	glow.omni_range = 1.3
	then.add_child(glow)
	glow.global_position = place.to_global(Vector3(0.2, 1.45, 0.12))
	return glow


func _front_of(ward: String) -> Vector3:
	return (game.house.get_node(ward) as Node3D).to_global(Vector3(0.0, 0.85, 0.36))


func _is_near(at: Vector3, distance: float) -> bool:
	return Vector2(game.player.global_position.x - at.x, game.player.global_position.z - at.z).length() < distance


## Abaixa ou levanta os olhos (await).
func _bow(height: float) -> void:
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(game.player, "eye_height", height, 0.6)
	await tween.finished


func _close_eyes(seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(game.black, "color:a", 1.0, seconds)
	await tween.finished


# --- Som e pensamento -------------------------------------------------------------

## O pensamento dela (await até dar tempo de ler).
func _think(text: String) -> void:
	var seconds := 1.3 + text.length() * 0.05
	game.think(text, seconds)
	await game.wait(seconds + 0.7)


## Quem demora no mesmo passo lê uma ajuda, e de novo mais tarde.
func _hint(text: String) -> void:
	var step := game.step
	_hint_number += 1
	var number := _hint_number
	await game.wait(30.0)
	while game.step == step and number == _hint_number:
		if not game.busy:
			_think(text)
		await game.wait(35.0)


## Um som que se repete em [param at] até _stop_calling().
func _call_from(stream: AudioStream, at: Vector3, gap: float, volume: float) -> void:
	_stop_calling()
	var source := _source(stream, at, volume)
	_lure = source
	await game.wait(1.0)
	while is_instance_valid(source) and source == _lure:
		source.pitch_scale = randf_range(0.94, 1.05)
		source.play()
		await game.wait(gap + randf_range(-0.6, 0.9))


## Um som contínuo em [param at] até _stop_calling().
func _play_on(stream: AudioStream, at: Vector3, volume: float) -> void:
	_stop_calling()
	_lure = _source(stream, at, volume)
	_lure.play()


func _stop_calling() -> void:
	if _lure != null:
		_lure.queue_free()
	_lure = null


func _source(stream: AudioStream, at: Vector3, volume: float) -> AudioStreamPlayer3D:
	var source := AudioStreamPlayer3D.new()
	source.stream = stream
	source.volume_db = volume
	source.unit_size = 6.0
	source.bus = Game.WORLD_BUS
	then.add_child(source)
	source.global_position = at
	return source


## Passos da mãe, um em cada ponto (await até o último).
func _steps_away(points: Array[Vector3]) -> void:
	for at in points:
		game.footstep(at, 0.95)
		await game.wait(0.6)
