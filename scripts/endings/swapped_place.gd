extends Chapter
## Com a sua unha no boneco, quem fica na água é você. Ela sai da banheira, atravessa
## a casa e se senta para escrever. Começa e termina no preto.

const Past := preload("res://scripts/sound/night_2007.gd")
const Sounds := preload("res://scripts/sound/endings.gd")

var _camera := Camera3D.new()
var _water := ColorRect.new()
var _hum := AudioStreamPlayer.new()
var _her: Node3D

@onready var _japanese := not game.house.rooms.is_empty()
## O ofurô é fundo: debaixo da água, mas alto o bastante para ver por cima da borda.
@onready var _under := game.house.at("tub", Vector3(0.0, 0.36, -0.3) if _japanese else Vector3(0.0, 0.17, -0.09))
@onready var _at_table := game.house.at("computer", Vector3(0.0, 0.0, 0.85))


func play() -> void:
	game.step = "debaixo_da_agua"
	game.begin_scene()
	game.close_eyes()
	game.clear_thought()
	game.phone.visible = false
	game.tv_sound.stop()
	game.drone.stop()
	game.doll.vanish()
	_camera.cull_mask = 1
	_camera.near = 0.02
	add_child(_camera)
	_hum.stream = Sounds.underwater()
	_hum.volume_db = -7.0
	add_child(_hum)
	_hum.play()
	await game.wait(1.6)
	await _see_from_the_water()
	await _see_her_write()
	await _entrance()


func _exit_tree() -> void:
	if is_instance_valid(_water):
		_water.queue_free()


## Ela está de pé ao lado da banheira, de costas, pingando. Depois vai embora.
func _see_from_the_water() -> void:
	var surface: Node3D = game.house.get_node("TubWater")
	surface.visible = false
	game.set_mood(Game.Mood.RITUAL)
	game.set_light(1.5, 0.5)
	_her = _put_her(game.house.at("tub", Vector3(0.08, 0.0, 1.08)), game.house.at("tub", Vector3(1.38, 0.0, 3.63)))
	_camera.position = _under
	_camera.fov = 72.0
	_camera.make_current()
	_camera.look_at(game.house.at("tub", Vector3(0.06, 1.02, 1.08)))
	var ripple := ShaderMaterial.new()
	ripple.shader = load("res://scripts/endings/underwater.gdshader")
	_water.material = ripple
	game.ui.add_child(_water)
	game.ui.move_child(_water, game.black.get_index())
	_water.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.open_eyes(3.0)
	await game.wait(4.5)
	for i in 3:
		game.play_at(Sounds.drip(), game.house.at("tub", Vector3(0.18, 0.5, 0.63)), -8.0)
		await game.wait(0.8)
	await _dark(1.6)
	_her.visible = false
	var from := game.house.at("tub", Vector3(0.38, 0.0, 1.23))
	var away: Array[Vector3] = [from]
	away.append_array(game.house.steps_between(from, game.house.at("door_kitchen", Vector3(-1.4, 0.0, -0.7)), 6))
	for i in away.size():
		_step(away[i], -7.0 - i * 1.6)
		await game.wait(0.42)
	game.open_eyes(1.4)
	await game.wait(2.6)
	game.think("A água não está fria.\nVocê não sente a água.", 4.5)
	await game.wait(5.2)
	await _dark(1.6)
	surface.visible = true
	_water.visible = false


func _see_her_write() -> void:
	game.step = "ela_escreve"
	create_tween().tween_property(_hum, "volume_db", -16.0, 1.0)
	game.set_light(0.5, 0.2)
	_her.visible = true
	_place_her(_at_table, game.house.at("computer", Vector3(-0.02, 0.0, -0.15)))
	_camera.fov = 44.0
	# O escritório da casa japonesa é menor: a câmera chega perto para não atravessar a parede.
	_camera.position = game.house.at("computer", Vector3(-1.1, 1.32, 2.0) if _japanese else Vector3(-1.25, 1.32, 2.8))
	_camera.look_at(game.house.at("computer", Vector3(-0.08, 0.98, 0.35)))
	await game.wait(0.8)
	game.open_eyes(2.2)
	await game.wait(1.6)
	for i in 14:
		game.play_at(Sfx.key_click(), game.house.at("computer", Vector3(0.0, 0.8, 0.35)), 2.0)
		await game.wait(randf_range(0.14, 0.42))
	await game.wait(1.0)
	var terminal := game.terminal
	terminal.open(true, Game.FORUM)
	await terminal.pause(1.6)
	# Agora é você quem só consegue dizer isto.
	await terminal.force_text("ainda estou brincando")
	await terminal.pause(1.0)
	await terminal.her("eu sei.", 2.0)
	await terminal.her("eu ouvi você daqui.", 2.2)
	await terminal.hesitate(3.0)
	await terminal.her("vou ver a mamãe.", 2.4)
	await terminal.her("não vou esquecer de você.", 3.4)
	terminal.close()
	game.close_eyes()


## Dois pares de sapatos.
func _entrance() -> void:
	game.step = "sapatos"
	_her.visible = false
	game.house.get_node("ShoesChild").visible = false
	_hum.stop()
	_camera.fov = 46.0
	_camera.position = game.house.at("step", Vector3(-0.25, 0.75, 1.05) if _japanese else Vector3(-0.25, 0.75, 1.45))
	_camera.look_at(game.house.at("step", Vector3(0.22, 0.12, -0.15)))
	# A entrada da casa japonesa é mais funda e escura.
	game.set_light(2.4 if _japanese else 1.3, 0.5 if _japanese else 0.35)
	for i in 5:
		_step(game.house.at("step", Vector3(0.4 if _japanese else 1.6, 0.0, 1.6)).lerp(game.house.at("step", Vector3(0.0, 0.0, 0.0)), i / 4.0), -6.0)
		await game.wait(0.3)
	game.play_at(Past.sliding_door(1.2, false), game.house.at("front_door", Vector3(-0.4, 1.0, 0.07)), -3.0)
	await game.wait(1.5)
	game.play_at(Past.sliding_door(1.0, true), game.house.at("front_door", Vector3(-0.4, 1.0, 0.07)), -3.0)
	await game.wait(1.8)
	game.open_eyes(1.6)
	await game.wait(5.0)
	await _dark(1.6)
	await game.wait(1.0)


func _put_her(spot: Vector3, toward: Vector3) -> Node3D:
	_her = load("res://assets/furniture/sister_stand.glb").instantiate()
	add_child(_her)
	_place_her(spot, toward)
	return _her


func _place_her(spot: Vector3, toward: Vector3) -> void:
	_her.global_position = spot
	_her.rotation.y = atan2(toward.x - spot.x, toward.z - spot.z)


func _step(at: Vector3, volume: float) -> void:
	game.play_at(Past.small_shoe(), at, volume, 6.0)


func _dark(seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(game.black, "color:a", 1.0, seconds)
	await tween.finished
