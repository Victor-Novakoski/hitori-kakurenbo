extends Node3D
## O relógio da sala da TV, onde já batia em 2007. Mostra a hora da história.

const Past := preload("res://scripts/sound/night_2007.gd")
const Sounds := preload("res://scripts/sound/endings.gd")

var game: Game

var _hour := Node3D.new()
var _minute := Node3D.new()
var _pendulum := Node3D.new()
var _tick := AudioStreamPlayer3D.new()
var _time := 0.0


func _ready() -> void:
	add_child(load("res://assets/furniture/ending_clock.glb").instantiate())
	position = game.house.at("wall_clock", Vector3(0.0, 1.62, 0.0))
	rotation.y = game.house.facing("wall_clock")
	_make_hand(_hour, 0.062, 0.010, 0.0275)
	_make_hand(_minute, 0.098, 0.006, 0.0300)
	_make_pendulum()
	_tick.stream = Past.clock()
	_tick.volume_db = -12.0
	_tick.unit_size = 2.5
	_tick.bus = Game.WORLD_BUS
	add_child(_tick)
	_tick.play()


func _process(delta: float) -> void:
	_time += delta
	_pendulum.rotation.z = 0.17 * sin(_time * PI)
	_minute.rotation.z = -TAU * fmod(game.clock, 60.0) / 60.0
	_hour.rotation.z = -TAU * (3.0 + game.clock / 60.0) / 12.0


func stop_ticking() -> void:
	_tick.stop()


## Cinco batidas (await até a última morrer).
func strike(times := 5) -> void:
	for i in times:
		game.play_at(Sounds.chime(), global_position, 0.0, 9.0)
		await game.wait(1.5)


func _make_hand(hand: Node3D, length: float, width: float, depth: float) -> void:
	hand.add_child(_piece(Vector3(width, length, 0.0015), Vector3(0.0, length * 0.42, 0.0), Color(0.02, 0.02, 0.022)))
	hand.position.z = depth
	add_child(hand)


func _make_pendulum() -> void:
	_pendulum.position = Vector3(0.0, -0.12, 0.0)
	add_child(_pendulum)
	_pendulum.add_child(_piece(Vector3(0.005, 0.17, 0.003), Vector3(0.0, -0.085, 0.0), Color(0.3, 0.22, 0.08)))
	var disc := CylinderMesh.new()
	disc.top_radius = 0.028
	disc.bottom_radius = 0.028
	disc.height = 0.006
	var weight := _piece(Vector3.ONE, Vector3(0.0, -0.175, 0.002), Color(0.42, 0.3, 0.1))
	weight.mesh = disc
	weight.rotation.x = PI / 2.0
	_pendulum.add_child(weight)


func _piece(size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	item.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.45
	item.material_override = material
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.position = at
	return item
