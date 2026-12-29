extends Chapter
## O gesto da unha, na mesa de costura, com ela de costas logo ali. Versão curta da
## costura: abrir o lenço, pôr a unha no boneco e fechar com três pontos.

## O último ponto foi dado, e a câmera ainda está fechada nas mãos.
signal sewn

const Sounds := preload("res://scripts/sound/night_2007.gd")
const StuffedDoll := preload("res://scripts/night_2007/stuffed_doll.gd")
## A câmera fecha no que as mãos fazem.
const CLOSE_FOV := 36.0
## Para onde o boneco vai quando o jogador o pega da mesa: embaixo da câmera.
## No referencial da mesa de costura.
const TAKEN := Vector3(0.0, -0.12, 0.35)

## O boneco em cima da mesa (stuffed_doll.gd). Quem chama preenche.
var doll: StuffedDoll

var _things := Node3D.new()


func play() -> void:
	game.step = "unha"
	game.begin_scene()
	add_child(_things)
	var hanky: Vector3 = game.house.at("sewing", Vector3(-0.18, 0.733, 0.2))
	# Onde o jogador fica, para ver o lenço e o boneco de cima.
	var stand: Vector3 = game.house.at("sewing", Vector3(-0.32, 0.02, 0.59))
	var table := Basis(Vector3.UP, game.house.facing("sewing", -PI / 2.0))
	var belly := doll.nail_rest()
	var folded := _put("hanky_folded", hanky)
	create_tween().tween_property(game.player, "global_position", stand, 0.7)
	await game.wait(0.75)
	game.player.snap_look_at(hanky.lerp(belly, 0.5), 0.6)
	var fov := game.player.camera.fov
	_lean(CLOSE_FOV)
	await _hands("Abrir o lenço")
	game.play(Sounds.cloth(), -6.0)
	var open := _put("hanky_open", hanky)
	folded.rotation = table.get_euler()
	open.rotation = table.get_euler()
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
	lift.tween_property(nail, "position", belly + table * Vector3(0.065, 0.045, -0.012), 1.4)
	await lift.finished
	await _hands("Pôr no boneco")
	var drop := create_tween().set_trans(Tween.TRANS_SINE)
	drop.tween_property(nail, "position", belly, 1.1)
	await drop.finished
	nail.reparent(doll)
	game.play(Sounds.cloth(), -14.0)
	await game.wait(0.8)
	for i in 3:
		await _hands("Dar um ponto" if i == 0 else "Outro" if i == 1 else "O último")
		game.play(Sounds.thread(), -8.0)
		await doll.sew()
	sewn.emit()
	nail.visible = false
	await game.wait(0.35)
	# A linha é do boneco: vai embora com ele, na mesma hora.
	game.play(Sounds.cloth(), -8.0)
	open.visible = false
	var take := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	take.tween_property(doll, "global_position", doll.global_position + table * TAKEN, 0.45)
	take.tween_callback(doll.hide)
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
