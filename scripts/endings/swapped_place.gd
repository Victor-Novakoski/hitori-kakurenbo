extends Chapter
## Com a sua unha no boneco, quem fica na água é você. Ela sai da banheira, atravessa
## a casa e se senta para escrever. Começa e termina no preto.

const Past := preload("res://scripts/sound/night_2007.gd")
const Sounds := preload("res://scripts/sound/endings.gd")
const UNDER := Vector3(7.72, 0.17, -7.38)
const TABLE_AT := Vector3(-7.0, 0.0, 7.1)

var _camera := Camera3D.new()
var _water := ColorRect.new()
var _hum := AudioStreamPlayer.new()
var _her: Node3D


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
	_her = _put_her(Vector3(6.55, 0.0, -7.3), Vector3(4.0, 0.0, -6.0))
	_camera.position = UNDER
	_camera.fov = 72.0
	_camera.make_current()
	_camera.look_at(Vector3(6.55, 1.02, -7.32))
	var ripple := ShaderMaterial.new()
	ripple.shader = load("res://scripts/endings/underwater.gdshader")
	_water.material = ripple
	game.ui.add_child(_water)
	game.ui.move_child(_water, game.black.get_index())
	_water.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.open_eyes(3.0)
	await game.wait(4.5)
	for i in 3:
		game.play_at(Sounds.drip(), Vector3(7.0, 0.5, -7.2), -8.0)
		await game.wait(0.8)
	await _dark(1.6)
	_her.visible = false
	for i in 7:
		_step(Vector3(6.4, 0.0, -7.0).lerp(Vector3(3.6, 0.0, -3.6), i / 6.0), -7.0 - i * 1.6)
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
	_place_her(TABLE_AT, TABLE_AT + Vector3(0.02, 0.0, 1.0))
	_camera.fov = 44.0
	_camera.position = Vector3(-5.75, 1.32, 5.15)
	_camera.look_at(Vector3(-6.92, 0.98, 7.6))
	await game.wait(0.8)
	game.open_eyes(2.2)
	await game.wait(1.6)
	for i in 14:
		game.play_at(Sfx.key_click(), Vector3(-7.0, 0.8, 7.6), 2.0)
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
	_camera.position = Vector3(-2.35, 0.75, 6.15)
	_camera.look_at(Vector3(-2.82, 0.12, 7.75))
	game.set_light(1.3, 0.35)
	for i in 5:
		_step(Vector3(-4.2, 0.0, 6.0).lerp(Vector3(-2.6, 0.0, 7.6), i / 4.0), -6.0)
		await game.wait(0.3)
	game.play_at(Past.sliding_door(1.2, false), Vector3(-2.2, 1.0, 8.2), -3.0)
	await game.wait(1.5)
	game.play_at(Past.sliding_door(1.0, true), Vector3(-2.2, 1.0, 8.2), -3.0)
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
