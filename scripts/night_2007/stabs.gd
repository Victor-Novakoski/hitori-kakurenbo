extends Chapter
## As facadas de 2007, no boneco de pano. A página dizia uma. As primeiras são de
## quem joga; as outras a criança dá sem ninguém apertar nada, até perder a conta.
## No capítulo 2 ela lembra: "da outra vez foram mais."

const Past := preload("res://scripts/night_2007/past.gd")
const CLOSE_FOV := 48.0
## Quantas o jogador dá.
const ASKED := 3
## [o que a criança conta, segundos até a próxima]. Erra, repete e para de contar.
const BEYOND := [["quatro", 0.8], ["cinco", 0.65], ["cinco", 0.6], ["sete", 0.55], ["", 0.55], ["", 0.6], ["", 0.8], ["", 1.3]]

## A casa de 2007, onde o arroz continua boiando depois.
var past: Past
## Todas as facadas desta noite, para os testes.
var total := 0

var _knife: Node3D
var _rice: Node3D

@onready var _stand := game.house.at("tub", Vector3(0.13, 0.02, 0.99))
@onready var _belly := game.house.at("tub_water", Vector3(0.03, 0.065, 0.0))


func play() -> void:
	var player := game.player
	var fov := player.camera.fov
	var on_edge: Node3D = game.house.get_node("Knife")
	game.begin_scene()
	create_tween().tween_property(player, "global_position", _stand, 0.6)
	await game.wait(0.65)
	player.snap_look_at(_belly, 0.6)
	_lean(fov, CLOSE_FOV)
	on_edge.visible = false
	_knife = past.put("knife", _belly + Vector3(0.0, 0.36, 0.0))
	# Lâmina para baixo.
	_knife.rotation = Vector3(PI / 2.0, game.house.facing("tub", PI / 2.0 + 0.4), 0.0)
	_rice = past.put("loose_rice", game.house.at("tub_water", Vector3(0.03, 0.012, 0.0)), game.house.facing("tub", PI / 2.0))
	_rice.visible = false
	await game.wait(0.7)
	for i in ASKED:
		game.think(("" if i == 0 else game.number_word(i) + "\n") + "[E]  Furar", 600.0)
		await game.interacted
		await _stab()
	game.think(game.number_word(ASKED), 1.0)
	await game.wait(0.9)
	for beat: Array in BEYOND:
		if beat[0] == "":
			game.clear_thought()
		else:
			game.think(beat[0], 1.0)
		await _stab()
		await game.wait(beat[1])
	_knife.queue_free()
	on_edge.visible = true
	await _lean(CLOSE_FOV, fov)
	game.think("A página dizia uma vez só.", 4.5)
	await game.wait(1.5)
	game.end_scene()


func _stab() -> void:
	total += 1
	var above := _belly + Vector3(randf_range(-0.05, 0.05), 0.33, randf_range(-0.025, 0.025))
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(_knife, "position", above, 0.12)
	tween.tween_property(_knife, "position", above - Vector3(0.0, 0.18, 0.0), 0.09)
	await tween.finished
	game.play(Sfx.stab(), -9.0)
	game.player.camera.rotation.x -= 0.012
	# Do pano só sai arroz.
	_rice.visible = true
	_rice.scale = Vector3.ONE * (0.45 + 0.05 * total)
	var back := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	back.tween_property(_knife, "position", above, 0.25)
	back.tween_property(game.player.camera, "rotation:x", game.player.camera.rotation.x + 0.012, 0.25)
	await back.finished


func _lean(from: float, to: float) -> void:
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(game.player.camera, "fov", to, 0.8).from(from)
	await tween.finished
