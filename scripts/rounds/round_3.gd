extends Hunt
## Terceira rodada: cada lugar só serve uma vez, e no fim o radar indica segurança
## com ele ao seu lado (susto grande 1). Quem trocou de papel acha o armário certo e
## olha pela fresta. Começar aqui: --chapter=3 --flag=round:3
##
## Quando acaba, a TV está muda, e o jogador, livre para ir ao computador.

const VISITS: Array[Array] = [
	[Visit.OLD_PLACE, Visit.LINGERS, Visit.YOUR_PLACE, Visit.TURNS_BACK],
	[Visit.LINGERS, Visit.YOUR_PLACE, Visit.TURNS_BACK, Visit.OLD_PLACE],
	[Visit.YOUR_PLACE, Visit.OLD_PLACE, Visit.LINGERS, Visit.TURNS_BACK],
	[Visit.TURNS_BACK, Visit.YOUR_PLACE, Visit.OLD_PLACE, Visit.LINGERS],
]
## Ela conta até sete e vem.
const SHORT_COUNT := 7


func play() -> void:
	game.step = "ultima"
	begin()
	water.take()
	if game.flags.swapped:
		await search(3, true)
	else:
		await _rules_change()
		if await hunt(fresh("round_3", VISITS)) and await _hidden_at_last():
			await _beside_you()
		else:
			await search(1, true)
	game.must_stay_hidden = false
	allow_hiding(false)
	game.set_notes("")
	game.set_mood(Game.Mood.RITUAL)
	game.tv_sound.stop()


func settle() -> void:
	game.tv_sound.stop()


func _rules_change() -> void:
	seals = true
	for place: String in game.flags.hideouts:
		var spot := game.hideouts.get_node_or_null(place) as Marker3D
		if spot != null:
			seal(spot)
	await game.wait(3.0)
	game.say("a última.")
	await game.wait(2.6)
	game.say("onde você já ficou\neu fechei o que deu.")
	await game.wait(4.2)
	game.say("")
	game.step = "contando"
	allow_hiding(true)
	game.call_to_hide("Você ainda não se escondeu.", haunt)
	game.show_goal("se esconder num armário que ainda abre")
	await stay_far(13.0)
	await count_aloud(Game.COUNT_WORDS.slice(0, SHORT_COUNT))
	game.set_notes("")


## A última espera só começa com o jogador escondido. Devolve false se ele foi
## achado do lado de fora e virou quem procura.
func _hidden_at_last() -> bool:
	while true:
		game.step = "ultima_espera"
		game.call_to_hide("Você ainda não se escondeu.", haunt)
		game.show_goal("se esconder num armário que ainda abre")
		var time := 0.0
		while time < 35.0 and not game.player.is_hidden:
			time += get_process_delta_time()
			at = at.move_toward(far_point(), 1.6 * get_process_delta_time())
			await game.next_frame()
		game.set_notes("")
		if game.player.is_hidden:
			return true
		await _walk(game.player.global_position, 7.0)
		if not game.player.is_hidden and await caught():
			return false
	return true


## Nada chama: a TV lisa, os passos longe, e depois nem isso. O jogador é quem vira
## a cabeça. Uma vez só na partida, e não depende de ter errado.
func _beside_you() -> void:
	var player := game.player
	var spot := game.hideout
	game.step = "calmo"
	game.must_stay_hidden = true
	game.flags.hideouts.append(String(spot.name))
	await stay_far(9.0)
	# De onde ela está, longe. É o último som antes do silêncio.
	game.play_at(LaughSounds.held(), at + Vector3.UP, 0.0, 6.0)
	await stay_far(4.5)
	var fade := create_tween().set_parallel()
	fade.tween_property(radar, "quiet", 1.0, 9.0)
	fade.tween_property(game.drone, "volume_db", -70.0, 9.0)
	await fade.finished
	game.breath.stop()
	await game.wait(randf_range(3.0, 5.0))
	# Do lado para o qual ele não está olhando, ao alcance do ombro.
	var yaw := angle_difference(spot.global_rotation.y, player.rotation.y)
	var side := 1.0 if yaw > 0.0 else -1.0
	game.step = "ao_lado"
	var beside := player.global_position + spot.global_basis.x * side * 0.36
	# Na banheira, a água esconde as pernas.
	beside.y = 0.0 if spot.name == "TubSpot" else 0.04
	game.doll.appear(beside, 1.05 if spot.name == "TubSpot" else 1.2)
	var glow := _face_glow(player.camera.global_position + spot.global_basis.x * side * 0.05 - spot.global_basis.z * 0.16)
	var time := 0.0
	var called := false
	while not _faces_doll():
		time += get_process_delta_time()
		if time > 9.0 and not called:
			called = true
			game.play_at(Sfx.rice(), game.doll.global_position + Vector3.UP * 0.8, -12.0, 1.0)
		if time > 17.0:
			player.snap_look_at(game.doll.global_position + Vector3.UP * 0.92 * game.doll.scale.y, 0.45)
			await game.wait(0.45)
			break
		await game.next_frame()
	player.can_look = false
	game.step = "susto"
	glow.light_energy = 0.5
	# Enquanto você olha, ela termina de virar a cabeça.
	game.doll.awake = true
	game.play(RoundSounds.beside_you(), -4.0)
	await game.wait(1.3)
	await game.blackout(0.5)
	game.doll.vanish()
	glow.queue_free()
	await game.wait(2.5)
	game.set_mood(Game.Mood.DARK)
	player.can_look = true
	await game.wait(2.0)
	game.say("a gente sempre coube aqui.")
	await game.wait(4.5)
	game.say("")
	game.drone.volume_db = -24.0
	game.step = "acabou"


## Luz fraca no rosto dele, que começa apagada.
func _face_glow(spot: Vector3) -> OmniLight3D:
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.6, 0.75, 0.9)
	glow.light_energy = 0.0
	glow.omni_range = 1.1
	add_child(glow)
	glow.global_position = spot
	return glow


## O rosto dele entrou no meio da vista, e não só no canto do olho.
func _faces_doll() -> bool:
	var camera := game.player.camera
	var face := game.doll.global_position + Vector3.UP * 0.9 * game.doll.scale.y
	var offset := (face - camera.global_position)
	offset.y = 0.0
	var ahead := -camera.global_basis.z
	ahead.y = 0.0
	return ahead.normalized().dot(offset.normalized()) > 0.78
