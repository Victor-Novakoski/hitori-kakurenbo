class_name Search
extends Round
## Quem trocou de papel procura por ela. A TV pulsa mais forte quanto mais perto do
## esconderijo dela o jogador está, as batidas respondem, e pegadas aparecem e somem.
## Ela muda de lugar algumas vezes; na rodada 3, no último, está lá.

## O que há em cada lugar onde ela estava.
enum Trick {
	EMPTY,  # saiu agora mesmo
	RUNS,  # foge quando você chega perto
	WRONG_KNOCKS,  # as batidas vêm de um lugar, e a TV aponta outro
	SILENT,  # nenhuma batida: só a TV
	FOLLOWS,  # por um tempo, é ela quem anda atrás de você
}

## Escondida, pronta para ser achada. E enquanto troca de lugar.
const READY := "mou ii yo\n[font_size=22]pode vir[/font_size]"
const NOT_YET := "mada da yo\n[font_size=22]ainda não[/font_size]"
const LEFTOVERS: Array[String] = [
	"Vazio. A madeira ainda está quente.",
	"Ninguém. O chão está molhado.",
	"Só roupa. Uma manga balança.",
	"Vazio. Alguém riscou a madeira por dentro, na altura dos meus joelhos.",
]
## No armário errado, a TV diz se é longe ou perto.
const COLD: Array[String] = ["Só roupa pendurada.\nDaqui a TV chia lisa. Ela está longe.", "Nada. A TV nem mudou.", "Escuro. Cheiro de naftalina.\nFrio."]
const WARM: Array[String] = ["Não é este.\nMas a TV está pulsando.", "Vazio. Está quente.", "Aqui não. Ela está perto."]

var radar: Radar
var water: SaltWater
## O esconderijo dela agora.
var place: Marker3D

var _peeked: Marker3D
## Só durante a procura o armário certo a revela. Antes e depois, ele é como os outros, e a
## fresta solta quem espia: ninguém mais o soltaria.
var _can_find := false
var _steps: Array[Node3D] = []
var _left_empty := 0
var _busy_steps := false
var _has_been_told := false


## Conta e procura (await). Ela sai de [param moves] lugares; com
## [param meets_her], o jogador a encontra no seguinte.
func search(moves: int, meets_her: bool) -> void:
	await _count()
	for spot in _wardrobes():
		game.add_spot("fresta_" + spot.name, spot.global_position, "Olhar pela fresta", _peek.bind(spot))
	var tricks: Array = Trick.values()
	tricks.shuffle()
	# A primeira vez é simples: a casa ensina antes de enganar.
	if not meets_her:
		tricks.erase(Trick.EMPTY)
		tricks.push_front(Trick.EMPTY)
	for i in moves:
		if i == 3:
			game.say("de novo. conta.")
			await game.wait(2.6)
			game.say("")
			# Quem está com o rosto na fresta termina de olhar.
			while game.busy:
				await game.next_frame()
			await _close_eyes_and_count(5)
		await _go_hide()
		if tricks[i % tricks.size()] == Trick.FOLLOWS:
			await _follows()
		await _seek_place(tricks[i % tricks.size()])
	if meets_her:
		await _go_hide()
		await _meet()
	else:
		await _almost()
	for spot in _wardrobes():
		game.remove_spot("fresta_" + spot.name)
	_drop_steps()
	game.echo_steps = false
	radar.source = Vector3.INF
	game.set_notes("")


## O jogador conta de olhos fechados, e ouve para que lado ela corre.
func _count() -> void:
	game.step = "contar"
	game.set_mood(Game.Mood.DARK)
	game.think("Agora quem conta é você.\nNa frente da TV, de olhos fechados.", 6.0)
	var tv := game.house.at("tv", Vector3(0.0, 0.7, 0.2))
	game.call_from(tv, EndingSounds.finger, "Quem procura conta primeiro, na frente da TV.", 6.0)
	game.show_goal("contar na frente da TV")
	radar.source = Vector3.INF
	await game.wait_for_spot("contar", tv, "Fechar os olhos e contar")
	await _close_eyes_and_count(Game.COUNT_WORDS.size())


## Onde o jogador estiver. Cada [E] é um número, e a cada um ela corre mais longe.
func _close_eyes_and_count(numbers: int) -> void:
	game.step = "olhos_fechados"
	game.begin_scene()
	game.set_notes("")
	game.clear_thought()
	game.close_eyes()
	_choose_place()
	var steps := game.house.steps_between(game.player.global_position, _front(place), numbers * 2)
	for i in numbers:
		game.show_center("[E] contar" if i == 0 else "")
		await game.interacted
		game.show_center(Game.COUNT_WORDS[i])
		game.footstep(steps[i * 2] + Vector3.UP * 0.1, 1.0)
		await game.wait(0.35)
		game.footstep(steps[i * 2 + 1] + Vector3.UP * 0.1, 1.0)
		await game.wait(0.4)
	game.show_center("")
	await game.wait(1.0)
	game.open_eyes(0.6)
	game.end_scene()


## Ela corre para o lugar novo; a TV acompanha, e depois a casa sossega um pouco.
func _go_hide() -> void:
	if game.step != "olhos_fechados":
		var from := radar.source if radar.source.is_finite() else game.player.global_position
		_choose_place()
		game.step = "se_escondendo"
		var path := game.house.way(from, _front(place))
		var length := ChangingHouse.length_of(path)
		var time := 0.0
		game.say(NOT_YET)
		while time < 6.0:
			if time > 3.0:
				game.say("")
			radar.source = ChangingHouse.along(path, length * time / 6.0)
			time += get_process_delta_time()
			await game.next_frame()
		await game.wait(randf_range(1.0, 3.0))
	radar.source = _front(place)
	game.say(READY)
	await game.wait(2.6)
	game.say("")
	if not _has_been_told:
		_has_been_told = true
		game.think("Ela está atrás de alguma porta.\nA TV chia mais forte quando você chega perto dela.", 7.0)


## Passos um atrás dos seus. A TV confirma. Não há ninguém quando você se vira.
func _follows() -> void:
	game.step = "atras"
	await game.wait(3.0)
	game.echo_steps = true
	var time := 0.0
	while time < 17.0:
		radar.source = game.player.global_position + game.player.global_basis.z * 1.9
		if time > 6.0:
			game.say("está quente." if time < 9.0 else "")
		time += get_process_delta_time()
		await game.next_frame()
	game.echo_steps = false
	await _run_from(radar.source, 4)


func _seek_place(trick: Trick) -> void:
	game.step = "procurando"
	_peeked = null
	_can_find = true
	radar.source = _front(place)
	game.call_from(Vector3.ZERO, Callable(), "Perto dela, a TV engrossa e pulsa.\nPode ser um armário que você já olhou.")
	game.show_goal("olhar nos armários até achar ela")
	var decoy: Marker3D = _others(place).pick_random()
	var time := 0.0
	var next_call := randf_range(5.0, 9.0)
	while _peeked != place:
		var near := game.player.global_position.distance_to(_front(place))
		if trick == Trick.RUNS and near < 3.2 and time > 6.0:
			_can_find = false
			game.set_notes("")
			await _runs_past()
			return
		if time > next_call:
			# Quem está perdido há muito tempo ouve mais, e do lugar certo.
			next_call = time + (randf_range(13.0, 19.0) if time < 70.0 else 8.0)
			if trick != Trick.SILENT or time > 45.0:
				_knock_from(decoy if trick == Trick.WRONG_KNOCKS and time < 45.0 else place)
		if near > 3.0 and time > 3.0:
			_show_steps()
		time += get_process_delta_time()
		await game.next_frame()
	_can_find = false
	# O lugar é este, mas ela já não está.
	game.step = "vazio"
	game.set_notes("")
	await game.wait(1.6)
	game.think(LEFTOVERS[_left_empty % LEFTOVERS.size()], 4.0)
	_left_empty += 1
	await game.wait(1.4)
	game.end_scene()
	await _run_from(_front(place), 4)
	if _left_empty == 1:
		game.think("Ela trocou de lugar.\nE pode voltar para um que você já olhou.", 6.0)


## Passos pequenos e rápidos saem do armário e passam por você.
func _runs_past() -> void:
	game.step = "fugiu"
	_drop_steps()
	game.play_at(RoundSounds.creak(), place.global_position)
	await game.wait(0.7)
	await _run_from(_front(place), 7)
	await game.wait(1.0)


## Os passos vão de [param from] até as costas do jogador, e dali para longe.
func _run_from(from: Vector3, count: int) -> void:
	var back := game.player.global_basis.z
	var past := game.player.global_position + back * minf(1.3, maxf(clear_distance(back) - 0.2, 0.0))
	var path := game.house.way(from, past)
	var length := ChangingHouse.length_of(path)
	var out := game.house.way_away(game.player.global_position, past)
	for i in count:
		var t := float(i + 1) / count
		radar.source = ChangingHouse.along(path, length * t * 2.0) if t <= 0.5 else ChangingHouse.along(out, 4.0 * (t * 2.0 - 1.0))
		game.footstep(radar.source + Vector3.UP * 0.1, 1.0)
		await game.wait(0.27)


func _almost() -> void:
	game.step = "quase"
	radar.source = Vector3.INF
	await game.wait(3.5)
	# O tempo dela acaba primeiro: a última resposta vem de trás.
	await game.knock(game.player.global_position + game.player.global_basis.z * 2.2 + Vector3.UP, 3, 0.7)
	game.say("quase.")
	await game.wait(4.0)
	game.say("")


## A cena do armário do outro lado das ripas: quem está dentro é ela, e quem chega,
## você. Perto dela a TV se cala, e só se ouve a respiração.
func _meet() -> void:
	var player := game.player
	game.step = "ultimo_lugar"
	_peeked = null
	_can_find = true
	radar.source = _front(place)
	var breath := AudioStreamPlayer3D.new()
	breath.stream = Sfx.breath()
	breath.unit_size = 1.6
	breath.volume_db = -6.0
	breath.bus = Game.WORLD_BUS
	add_child(breath)
	breath.global_position = place.global_position
	breath.play()
	var time := 0.0
	var next_call := 7.0
	while _peeked != place:
		var near := player.global_position.distance_to(_front(place))
		radar.quiet = move_toward(radar.quiet, 1.0 if near < 4.0 else 0.0, get_process_delta_time() * 0.6)
		game.drone.volume_db = lerpf(-24.0, -60.0, radar.quiet)
		if time > next_call and near > 4.0:
			next_call = time + 13.0
			_knock_from(place)
		if near > 3.0 and time > 3.0:
			_show_steps()
		time += get_process_delta_time()
		await game.next_frame()
	_can_find = false
	game.step = "encontro"
	radar.quiet = 1.0
	breath.stop()
	# A lanterna daqui só acenderia as ripas; a luz fica do lado de dentro.
	var had_light := game.phone.visible
	game.phone.visible = false
	# De costas, como quem ainda está escondida.
	var inside := Vector3(place.global_position.x, 0.04, place.global_position.z)
	game.doll.appear(inside, 1.2)
	game.doll.rotation.y += PI
	game.doll.awake = true
	game.doll.watching = false
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.7, 0.8, 0.95)
	glow.light_energy = 0.35
	glow.omni_range = 1.4
	add_child(glow)
	glow.global_position = inside.lerp(player.global_position, 0.45) + Vector3.UP * 1.3
	water.spat = false
	time = 0.0
	while time < 8.5 and not water.spat:
		if time > 3.0 and time < 7.5:
			game.say("você demorou.")
			# Por cima do ombro.
			game.doll.watching = true
		else:
			game.say("")
		time += get_process_delta_time()
		await game.next_frame()
	game.say("")
	await game.blackout(0.6)
	game.doll.vanish()
	glow.queue_free()
	if water.spat:
		await game.wait(1.0)
		game.say("arde.")
		await game.wait(3.0)
		game.say("")
	game.set_mood(Game.Mood.DARK)
	game.think("Vazio.\nSó água no chão, e duas marcas de pés viradas para a parede.", 5.0)
	game.phone.visible = had_light
	game.end_scene()
	game.step = "depois"
	game.drone.volume_db = -24.0
	await game.wait(5.0)


# --- Lugares e sinais -------------------------------------------------------

func _wardrobes() -> Array[Marker3D]:
	var spots: Array[Marker3D] = []
	for spot: Marker3D in game.hideouts.get_children():
		if spot.name != "TubSpot":
			spots.append(spot)
	return spots


func _others(than: Marker3D) -> Array[Marker3D]:
	return _wardrobes().filter(func(spot: Marker3D) -> bool: return spot != than)


func _front(spot: Marker3D) -> Vector3:
	return spot.get_node("Front").global_position


## Um lugar novo, longe do jogador.
func _choose_place() -> void:
	_drop_steps()
	var here := game.player.global_position
	var spots := _others(place)
	spots.sort_custom(func(a: Marker3D, b: Marker3D) -> bool: return a.global_position.distance_to(here) > b.global_position.distance_to(here))
	place = spots.slice(0, 2).pick_random()


func _knock_from(spot: Marker3D) -> void:
	# A palavra só acompanha a batida verdadeira: ela não mente.
	if spot == place:
		game.say(READY)
	await game.knock(spot.global_position, 3, 0.6)
	await game.wait(0.8)
	game.say("")


## Encosta o rosto nas ripas.
func _peek(spot: Marker3D) -> void:
	var player := game.player
	var out := _front(spot) - spot.global_position
	out.y = 0.0
	out = out.normalized()
	game.begin_scene()
	game.play_at(RoundSounds.creak(), spot.global_position, -4.0)
	player.place_at(Vector3(spot.global_position.x, 0.02, spot.global_position.z) + out * 0.64, atan2(out.x, out.z))
	player.eye_height = spot.global_position.y
	if spot == place and _can_find:
		_peeked = spot
		_stand_after(3.0)
		return
	await game.wait(1.5)
	game.think((WARM if radar.wanted_level() > 0.45 else COLD).pick_random(), 3.5)
	await game.wait(0.8)
	player.eye_height = Player.EYE_HEIGHT
	game.end_scene()


func _stand_after(seconds: float) -> void:
	await game.wait(seconds)
	while game.busy:
		await game.next_frame()
	game.player.eye_height = Player.EYE_HEIGHT


## Pegadas molhadas a caminho do armário. Nascem fora da vista e somem quando o
## jogador, depois de vê-las, olha para outro lado.
func _show_steps() -> void:
	if _busy_steps or not _steps.is_empty():
		return
	var end := _front(place)
	var out := (end - place.global_position)
	out.y = 0.0
	out = out.normalized()
	if can_see(end + Vector3.UP * 0.1):
		return
	var across := out.cross(Vector3.UP)
	for i in 5:
		# Num cômodo apertado, a trilha para na parede.
		if game.house.room_at(end + out * (0.27 * i - 0.4)) != game.house.room_at(end):
			break
		var foot: Node3D = (load("res://assets/furniture/wet_foot_%s.glb" % ("right" if i % 2 == 0 else "left")) as PackedScene).instantiate()
		add_child(foot)
		foot.global_position = end + out * (0.27 * i - 0.55) + across * (0.07 if i % 2 == 0 else -0.07)
		foot.global_position.y = game.house.ground_under(foot.global_position) + 0.006
		foot.rotation.y = atan2(-out.x, -out.z) + randf_range(-0.1, 0.1)
		_steps.append(foot)
	_forget_steps(end)


func _forget_steps(end: Vector3) -> void:
	_busy_steps = true
	while not _steps.is_empty() and not can_see(end + Vector3.UP * 0.05):
		await game.next_frame()
	await game.wait(1.0)
	while not _steps.is_empty() and can_see(end + Vector3.UP * 0.05):
		await game.next_frame()
	_drop_steps()
	# Não voltam logo: o jogador fica sem saber se viu.
	await game.wait(12.0)
	_busy_steps = false


func _drop_steps() -> void:
	for foot in _steps:
		foot.queue_free()
	_steps.clear()
