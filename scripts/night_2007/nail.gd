extends Chapter
## O gesto da unha, na mesa de costura, com ela de costas logo ali. Versão curta da
## costura: abrir o lenço, pôr a unha no boneco e fechar com três pontos.

const Sounds := preload("res://scripts/sound/night_2007.gd")
const HANKY := Vector3(-7.75, 0.733, -3.02)
## A câmera fecha no que as mãos fazem.
const CLOSE_FOV := 36.0
## Onde o jogador fica, para ver o lenço e o boneco de cima.
const STAND := Vector3(-7.36, 0.02, -2.88)
## A barriga aberta de empty_doll, nas medidas do modelo.
const BELLY := Vector3(0.0, 0.026, 0.022)

var _things := Node3D.new()


func play() -> void:
	game.step = "unha"
	game.begin_scene()
	add_child(_things)
	var belly: Vector3 = game.house.get_node("ItemDoll").to_global(BELLY)
	var folded := _put("hanky_folded", HANKY)
	create_tween().tween_property(game.player, "global_position", STAND, 0.7)
	await game.wait(0.75)
	game.player.snap_look_at(HANKY.lerp(belly, 0.5), 0.6)
	var fov := game.player.camera.fov
	_lean(CLOSE_FOV)
	await _hands("Abrir o lenço")
	game.play(Sounds.cloth(), -6.0)
	var open := _put("hanky_open", HANKY)
	# O pano da máquina sobe um pouco atrás; o lenço acompanha.
	open.rotation.z = -0.16
	open.scale = Vector3(0.35, 1.0, 0.35)
	var nail := _put("nail", Vector3(0.022, 0.0065, 0.028), open)
	folded.visible = false
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(open, "scale", Vector3(0.85, 1.0, 0.85), 0.7)
	await game.wait(1.2)
	await _hands("Pegar uma")
	nail.reparent(_things)
	var lift := create_tween().set_trans(Tween.TRANS_SINE)
	lift.tween_property(nail, "position", belly + Vector3(0.065, 0.045, -0.012), 1.4)
	await lift.finished
	await _hands("Pôr no boneco")
	var drop := create_tween().set_trans(Tween.TRANS_SINE)
	drop.tween_property(nail, "position", belly - Vector3(0.0, 0.012, 0.0), 1.1)
	await drop.finished
	nail.visible = false
	game.play(Sounds.cloth(), -14.0)
	await game.wait(0.8)
	for i in 3:
		await _hands("Dar um ponto" if i == 0 else "Outro" if i == 1 else "O último")
		game.play(Sounds.thread(), -8.0)
		var point := _put("stitch", belly + Vector3(-0.022 + 0.022 * i, 0.003, 0.0))
		point.rotation.y = PI / 2.0 + randf_range(-0.4, 0.4)
		point.scale = Vector3.ONE * 1.6
		await game.wait(0.75)
	open.visible = false
	game.house.get_node("ItemDoll").visible = false
	game.play(Sounds.cloth(), -8.0)
	await _lean(fov)
	game.end_scene()


func _lean(fov: float) -> void:
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(game.player.camera, "fov", fov, 0.9)
	await tween.finished


## Espera a tecla, com o gesto escrito embaixo da tela.
func _hands(gesture: String) -> void:
	game.think("[E]  " + gesture, 600.0)
	await game.interacted
	game.clear_thought()


func _put(file: String, spot: Vector3, on: Node3D = _things) -> Node3D:
	var item: Node3D = load("res://assets/furniture/%s.glb" % file).instantiate()
	on.add_child(item)
	item.position = spot
	return item
