class_name ChangingHouse
extends Node3D
## A casa que muda quando ninguém olha. O jardim some, as portas da varanda
## somem, e cada quina virada traz um corredor que não estava lá.

signal corridor_entered(count: int)

enum Side { NORTH, EAST, SOUTH, WEST }

const RING := 3.63
const NORMALS: Array[Vector3] = [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]

var player: Player
var changed := false
var corridors := 0

var _side := -1
var _direction := 1
var _props: Array[Node3D] = []

@onready var _maze: Node3D = $Maze


func _ready() -> void:
	set_changed(false)


func _process(_delta: float) -> void:
	if not changed or player == null:
		return
	var now := _side_of(player.global_position)
	if now == -1 or now == _side:
		return
	if _side != -1:
		_direction = 1 if (now - _side + 4) % 4 == 1 else -1
	_side = now
	corridors += 1
	corridor_entered.emit(corridors)


func set_changed(value: bool) -> void:
	changed = value
	_set_solid(_maze, value)
	if value:
		corridors = 0
		_side = -1


func open_doors() -> void:
	for wall in _maze.get_children():
		if wall.name.begins_with("Plug"):
			wall.visible = false
			(wall.get_node("Body") as StaticBody3D).collision_layer = 0


func is_in_ring(point: Vector3) -> bool:
	var far := maxf(absf(point.x), absf(point.z))
	return far > 3.05 and far < 4.15


## Longe o bastante das portas para elas sumirem sem prender ninguém.
func is_well_inside(point: Vector3) -> bool:
	return is_in_ring(point) and maxf(absf(point.x), absf(point.z)) < 3.95


## O corredor depois da próxima quina, que o jogador ainda não vê.
func next_side() -> int:
	return (_side + _direction + 4) % 4


## [param along] vai de -1 (quina por onde se entra) a 1 (quina do fundo).
func point_on(side: int, along: float, height := 0.0) -> Vector3:
	var tangent := NORMALS[(side + _direction + 4) % 4]
	return NORMALS[side] * RING + tangent * along * RING + Vector3.UP * height


func write_on_wall(side: int, along: float, height: float, text: String, size: int) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = size
	label.pixel_size = 0.004
	label.outline_size = 0
	label.modulate = Color(0.16, 0.02, 0.015, 0.95)
	add_child(label)
	label.global_position = point_on(side, along, height) + NORMALS[side] * 0.585
	label.rotation = Vector3(0.0, atan2(-NORMALS[side].x, -NORMALS[side].z), randf_range(-0.2, 0.2))
	_props.append(label)


func put_model(file: String, spot: Vector3, yaw := 0.0) -> void:
	_put(load("res://assets/furniture/%s.glb" % file).instantiate(), spot, yaw)


## Grãos de arroz espalhados pelo corredor, num desenho só.
func scatter_rice(side: int, count: int) -> void:
	var shape := SphereMesh.new()
	shape.radius = 0.5
	shape.height = 1.0
	shape.radial_segments = 6
	shape.rings = 3
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.85, 0.83, 0.76)
	shape.material = material
	var grains := MultiMesh.new()
	grains.transform_format = MultiMesh.TRANSFORM_3D
	grains.mesh = shape
	grains.instance_count = count
	for i in count:
		var turned := Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(Vector3(0.004, 0.0036, 0.01))
		var spot := point_on(side, randf_range(-0.9, 1.0), 0.0015) + NORMALS[side] * clampf(randfn(0.0, 0.16), -0.5, 0.5)
		grains.set_instance_transform(i, Transform3D(turned, spot))
	var item := MultiMeshInstance3D.new()
	item.multimesh = grains
	_put(item, Vector3.ZERO, 0.0)


## O braço arrancado, com a mão virada para quem chega e a linha solta atrás.
func put_torn_arm(arm: Node3D, spot: Vector3, seen_from: Vector3) -> void:
	var holder := Node3D.new()
	var end: Node3D = load("res://assets/furniture/arm_end.glb").instantiate()
	holder.add_child(arm)
	holder.add_child(end)
	arm.position = Vector3.ZERO
	# O braço pende para -Y: tomba para a frente e fica no chão.
	# O modelo é um pouco curvo: sem a folga, a mão ficaria no ar.
	arm.rotation = Vector3(-PI / 2.0 + 0.029, 0.0, 0.0)
	# A linha e o arroz do modelo também tombam: sem isto ficariam de pé, no ar.
	end.basis = Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -PI / 2.0)
	end.position.y = -0.004
	var offset := seen_from - spot
	_put(holder, spot + Vector3.UP * 0.04, atan2(offset.x, offset.z) + 0.45)
	holder.scale = Vector3.ONE * 1.35


## Pegadas que vêm de [param from] e param diante de [param feet].
func put_wet_steps(feet: Vector3, from: Vector3, clear: float) -> void:
	var across := from.cross(Vector3.UP)
	var away := 0.42
	var foot := 0
	while away < clear - 0.12:
		# As duas últimas ficam lado a lado: ela parou ali.
		var spot := feet + from * away + across * (0.07 if foot % 2 == 0 else -0.07)
		spot.y = 0.005
		put_model("wet_foot_right" if foot % 2 == 0 else "wet_foot_left", spot, atan2(-from.x, -from.z) + randf_range(-0.08, 0.08))
		away += 0.02 if foot == 0 else 0.27
		foot += 1


func _put(item: Node3D, spot: Vector3, yaw: float) -> void:
	add_child(item)
	item.global_position = spot
	item.rotation.y = yaw
	_props.append(item)


func clear_props() -> void:
	for prop in _props:
		prop.queue_free()
	_props.clear()


func _side_of(point: Vector3) -> int:
	if not is_in_ring(point) or absf(absf(point.x) - absf(point.z)) < 0.9:
		return -1
	if absf(point.z) > absf(point.x):
		return Side.NORTH if point.z < 0.0 else Side.SOUTH
	return Side.WEST if point.x < 0.0 else Side.EAST


func _set_solid(group: Node3D, value: bool) -> void:
	group.visible = value
	for wall in group.get_children():
		wall.visible = value
		(wall.get_node("Body") as StaticBody3D).collision_layer = 1 if value else 0
