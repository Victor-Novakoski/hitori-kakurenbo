extends Hunt
## Segunda rodada: a TV vira radar e aparece o copo de água salgada. Quem trocou de
## papel conta e procura por ela. Começar aqui: --chapter=3 --flag=round:2
##
## Deixa a casa normal de novo (o jardim volta), luz RITUAL, TV chiando baixo,
## zumbido tocando e o jogador livre. Flags: gulps, salt_used_on_her, swapped, hideouts.

const TABLE := Vector3(-3.62, 0.4, -5.06)
## Portas de onde se vê a mesa da TV. O boneco aparece numa, por acaso.
const DOORWAYS: Array[Vector3] = [Vector3(0.55, 0.0, -7.2), Vector3(-2.2, 0.0, -3.7), Vector3(-4.95, 0.0, -6.3)]
const VISITS: Array[Array] = [
	[Visit.OLD_PLACE, Visit.YOUR_PLACE, Visit.TURNS_BACK, Visit.LINGERS, Visit.OLD_PLACE],
	[Visit.OLD_PLACE, Visit.LINGERS, Visit.YOUR_PLACE, Visit.OLD_PLACE, Visit.TURNS_BACK],
	[Visit.OLD_PLACE, Visit.TURNS_BACK, Visit.OLD_PLACE, Visit.YOUR_PLACE, Visit.LINGERS],
	[Visit.LINGERS, Visit.OLD_PLACE, Visit.TURNS_BACK, Visit.YOUR_PLACE, Visit.OLD_PLACE],
]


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
	water.put_down(TABLE)
	game.call_from(TABLE, RoundSounds.glass, "Um copo tilintou na sala da TV.", 6.0)
	await game.wait_for_spot("copo", TABLE + Vector3.UP * 0.05, "Pegar o copo")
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
	var doorways := DOORWAYS.filter(func(spot: Vector3) -> bool: return not can_see(spot + Vector3.UP * 0.6) and spot.distance_to(game.player.global_position) > 1.8)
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


func _count() -> void:
	game.step = "contando"
	allow_hiding(true)
	game.call_from(Vector3.ZERO, Callable(), "Ela está contando.\nVocê ainda não se escondeu.")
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
