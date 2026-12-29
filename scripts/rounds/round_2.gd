extends Hunt
## Segunda rodada: a TV vira radar e aparece o copo de água salgada. Quem trocou de
## papel conta e procura por ela. Começar aqui: --chapter=3 --flag=round:2
##
## Deixa a casa normal de novo (o jardim volta), luz RITUAL, TV chiando baixo,
## zumbido tocando e o jogador livre. Flags: gulps, salt_used_on_her, swapped, hideouts.

## Portas de onde se vê a mesa da TV. O boneco aparece numa, por acaso.
## [lugar, desvio]
const DOORWAYS := [["kitchen", Vector3(-1.65, 0.0, -0.9)], ["door_tv_room", Vector3(0.0, 0.0, -0.6)], ["laundry", Vector3(1.35, 0.0, 0.0)]]
## Na casa japonesa: a sala de receber, a cozinha, a sala do altar e o vestiário.
const NEW_DOORWAYS := [["door_tv_room", Vector3(0.0, 0.0, -0.5)], ["tv_room", Vector3(-0.1, 0.0, -1.85)], ["tv_room", Vector3(-0.1, 0.0, 1.95)], ["tv_room", Vector3(1.75, 0.0, 0.91)]]
const VISITS: Array[Array] = [
	[Visit.OLD_PLACE, Visit.YOUR_PLACE, Visit.TURNS_BACK, Visit.LINGERS, Visit.OLD_PLACE],
	[Visit.OLD_PLACE, Visit.LINGERS, Visit.YOUR_PLACE, Visit.OLD_PLACE, Visit.TURNS_BACK],
	[Visit.OLD_PLACE, Visit.TURNS_BACK, Visit.OLD_PLACE, Visit.YOUR_PLACE, Visit.LINGERS],
	[Visit.LINGERS, Visit.OLD_PLACE, Visit.TURNS_BACK, Visit.YOUR_PLACE, Visit.OLD_PLACE],
]

## Onde o copo espera, na mesa da sala da TV.
@onready var table := game.house.at("low_table", Vector3(-0.12, 0.4, 0.24))


func play() -> void:
	game.step = "copo"
	await game.blackout(0.4)
	_house_returns()
	begin()
	await _take_cup()
	if game.flags.swapped:
		await search(4, false)
	else:
		await _teach_radar()
		await _count()
		if await hunt(fresh("round_2", VISITS)):
			await _she_stops()
		else:
			await search(2, false)
	game.must_stay_hidden = false
	allow_hiding(false)
	game.set_notes("")
	game.set_mood(Game.Mood.RITUAL)


func settle() -> void:
	_house_returns()
	if not game.tv_sound.playing:
		game.tv_sound.play()


## O corredor sem fim some como veio: no escuro.
func _house_returns() -> void:
	game.doll.vanish()
	game.house.clear_props()
	game.house.set_changed(false)
	game.set_mood(Game.Mood.RITUAL)


func _take_cup() -> void:
	water.put_down(table)
	game.call_from(table, RoundSounds.glass, "Um copo tilintou na sala da TV.", 6.0)
	game.show_goal("pegar o copo na sala da TV")
	await game.wait_for_spot("copo", table + Vector3.UP * 0.05, "Pegar o copo")
	game.set_notes("")
	water.take()
	if game.flags.swapped:
		game.think("Água com sal, para quem se esconde.\nDessa vez não é você.", 6.0)
	else:
		game.think("Água com sal. Quem se esconde segura um gole na boca\ne não solta enquanto ela estiver perto.", 7.0)


## O boneco numa porta: perto dele a TV pulsa; quando ele some, ela sossega.
func _teach_radar() -> void:
	game.step = "porta"
	await game.wait(3.5)
	var options := DOORWAYS if game.house.rooms.is_empty() else NEW_DOORWAYS
	var doorways := options.map(func(d: Array) -> Vector3: return game.house.at(d[0], d[1])).filter(func(spot: Vector3) -> bool: return not can_see(spot + Vector3.UP * 0.6) and _is_in_line(spot) and spot.distance_to(game.player.global_position) > 1.8)
	if doorways.is_empty():
		return
	at = doorways.pick_random()
	game.doll.appear(at, 1.1)
	forget_when_unseen()
	var time := 0.0
	while game.doll.visible and time < 14.0:
		time += get_process_delta_time()
		await game.next_frame()
	game.doll.vanish()
	at = far_point()
	await game.wait(3.0)


## Se quem se vira para lá o vê, sem parede no meio.
func _is_in_line(spot: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(game.player.camera.global_position, spot + Vector3.UP * 0.8, Doll.SIGHT_MASK, [game.player.get_rid()])
	return game.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _count() -> void:
	game.step = "contando"
	allow_hiding(true)
	game.call_to_hide("Ela está contando.\nVocê ainda não se escondeu.", haunt)
	game.show_goal("se esconder num armário ou na banheira")
	await stay_far(14.0)
	await count_aloud(Game.COUNT_WORDS)
	game.set_notes("")


func _she_stops() -> void:
	game.step = "acabou"
	await stay_far(5.0)
	if haunt != null:
		game.flags.hideouts.append(String(haunt.name))
	game.say("descansa. falta uma.")
	await game.wait(4.0)
	game.say("")
