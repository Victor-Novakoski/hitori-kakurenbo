class_name DiaryRest
extends Chapter
## O respiro entre as rodadas: uma luminária acesa na sala da TV, o chiado baixo e
## uma folha que não estava ali. Nada acontece. A próxima rodada só começa quando o
## jogador apaga a luminária.

## A sala da TV, no chão, medida a partir do lugar "tv_room". Só na casa antiga.
const ROOM := Rect2(-2.05, -1.95, 4.2, 3.95)
const LIT := Color(1.0, 0.74, 0.42)
const FIRST_THOUGHT: Array[String] = ["Uma luz acesa.\nDessas que se deixam de noite.", "A luz de novo.\nVocê tinha apagado."]
## Para quem fica: [segundos na sala, pensamento].
const LINGER := [
	[[24.0, "O chiado parece chuva no telhado."], [48.0, "Era aqui que se podia ficar.\nQuem estava na sala não valia."], [75.0, "Ninguém tem pressa.\nA luz espera você apagar."]],
	[[24.0, "Nas noites de calor, vocês dormiam aqui.\nUm futon só, atravessado."], [48.0, "Você quase lembra da risada."], [75.0, "Ninguém tem pressa.\nA luz espera você apagar."]],
]

var lamp: Node3D
var after_round := 1

var _light := OmniLight3D.new()
var _glow := StandardMaterial3D.new()


func play() -> void:
	game.step = "respiro"
	var was := {"tv": game.tv_sound.playing, "tv_volume": game.tv_sound.volume_db, "drone": game.drone.volume_db}
	game.stop_clock()
	_switch_on()
	if not was.tv:
		game.tv_sound.volume_db = -60.0
		game.tv_sound.play()
	create_tween().tween_property(game.tv_sound, "volume_db", -13.0, 3.0)
	# De longe se ouve o chiado e, na luz, folhas que alguém vira.
	game.call_from(lamp.global_position, DiarySound.paper, "A TV voltou a chiar.\nTem uma luz acesa naquela sala.")
	game.show_goal("descansar na sala da TV e apagar a luz para continuar")
	game.add_spot("respiro", lamp.global_position + Vector3.UP * 0.1, "Apagar a luz e continuar", game.remove_spot.bind("respiro"))
	_stay()
	while await game.spot_used != "respiro":
		pass
	_light.visible = false
	_glow.emission_enabled = false
	game.play(DiarySound.lamp_switch(), -6.0)
	game.clear_thought()
	game.set_notes("")
	var tween := create_tween().set_parallel()
	tween.tween_property(game.tv_sound, "volume_db", was.tv_volume if was.tv else -60.0, 1.5)
	tween.tween_property(game.drone, "volume_db", was.drone, 1.5)
	await tween.finished
	if not was.tv:
		game.tv_sound.stop()
		game.tv_sound.volume_db = was.tv_volume
	game.run_clock()


## O que muda quando o jogador chega à sala, e o que ele pensa se ficar.
func _stay() -> void:
	while not _is_in_room():
		await game.next_frame()
	if game.find_spot("respiro").is_empty():
		return
	game.set_notes("")
	create_tween().tween_property(game.tv_sound, "volume_db", -24.0, 2.0)
	create_tween().tween_property(game.drone, "volume_db", -60.0, 4.0)
	var index := clampi(after_round, 1, FIRST_THOUGHT.size()) - 1
	game.think(FIRST_THOUGHT[index], 4.0)
	var time := 0.0
	for line: Array in LINGER[index]:
		while time < line[0]:
			await game.wait(0.5)
			time += 0.5 if _is_in_room() else 0.0
		if game.find_spot("respiro").is_empty():
			return
		game.think(line[1], 5.0)


func _is_in_room() -> bool:
	if not game.house.rooms.is_empty():
		return game.house.room_at(game.player.global_position) == "tv_room"
	var offset := game.player.global_position - game.house.at("tv_room")
	var at := offset.rotated(Vector3.UP, -game.house.facing("tv_room"))
	return ROOM.has_point(Vector2(at.x, at.z))


func _switch_on() -> void:
	_glow.albedo_color = Color(0.62, 0.55, 0.42)
	_glow.emission_enabled = true
	_glow.emission = LIT
	_glow.emission_energy_multiplier = 1.1
	for part: MeshInstance3D in lamp.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			if part.mesh.surface_get_material(i).resource_name == "Glow":
				part.set_surface_override_material(i, _glow)
	_light.light_color = LIT
	_light.light_energy = 1.1
	_light.omni_range = 5.0
	_light.shadow_enabled = true
	add_child(_light)
	_light.global_position = lamp.global_position + Vector3.UP * 0.32
