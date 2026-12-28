class_name Stalker
extends Node3D
## O boneco. Com luz, só anda quando ninguém olha. No escuro, anda sempre.
## O jogador nunca deve ver o movimento, só o resultado dele.

signal reached_player

const REACTION := 0.35
const CATCH_DISTANCE := 0.8
const STEP_LENGTH := 0.42
const RICE_EVERY := 0.9
const MAX_RICE := 90

var active := false
var in_dark := false
var speed := 0.9
var player: Player

var _graph := AStar3D.new()
var _unseen_time := 0.0
var _step_distance := 0.0
var _rice_distance := 0.0
var _rice: Array[Node3D] = []
var _rice_mesh := SphereMesh.new()
var _rice_material := StandardMaterial3D.new()

@onready var _head: Node3D = $Head
@onready var _arm_left: Node3D = $ArmLeft
@onready var _arm_right: Node3D = $ArmRight
@onready var _steps: AudioStreamPlayer3D = $Steps


func _ready() -> void:
	_steps.stream = Sfx.footstep()
	_rice_mesh.radius = 0.009
	_rice_mesh.height = 0.026
	_rice_material.albedo_color = Color(0.85, 0.83, 0.76)


func setup(target: Player, waypoints: Node3D) -> void:
	player = target
	for point: Marker3D in waypoints.get_children():
		_graph.add_point(point.get_index(), point.global_position)
	for a: Marker3D in waypoints.get_children():
		for neighbor: String in a.get_meta("links", []):
			_graph.connect_points(a.get_index(), waypoints.get_node(neighbor).get_index())


func _physics_process(delta: float) -> void:
	if not active or player == null:
		return
	if not in_dark and is_seen():
		_unseen_time = 0.0
		return
	_unseen_time += delta
	if _unseen_time < REACTION and not in_dark:
		return
	var goal := player.global_position
	if _flat_distance(goal) < CATCH_DISTANCE and not player.is_hidden:
		active = false
		reached_player.emit()
		return
	if not player.is_hidden:
		var before := global_transform
		walk_towards(goal, delta)
		# Um passo que o deixaria à vista não acontece: ele espera na quina.
		if not in_dark and is_seen():
			global_transform = before


## Devolve true quando chega.
func walk_towards(goal: Vector3, delta: float) -> bool:
	var next := _next_point(goal)
	var offset := next - global_position
	offset.y = 0.0
	var travel := minf(speed * delta, offset.length())
	if offset.length() > 0.01:
		global_position += offset.normalized() * travel
		_leave_traces(travel)
	_pose()
	return _flat_distance(goal) < 0.15


func is_seen() -> bool:
	var camera := player.camera
	var space := get_world_3d().direct_space_state
	for height: float in [0.1, 0.55, 0.95]:
		var point := global_position + Vector3.UP * height * scale.y
		if not camera.is_position_in_frustum(point):
			continue
		var query := PhysicsRayQueryParameters3D.create(camera.global_position, point)
		query.exclude = [player.get_rid()]
		if space.intersect_ray(query).is_empty():
			return true
	return false


## Escolhe um lugar longe e fora da vista. Nunca aparece do nada na cara.
func relocate_away(minimum: float) -> void:
	var original := global_position
	var ids := Array(_graph.get_point_ids())
	ids.shuffle()
	for id: int in ids:
		global_position = _graph.get_point_position(id)
		if _flat_distance(player.global_position) >= minimum and not is_seen():
			_pose()
			return
	global_position = original


func sit_at(spot: Marker3D) -> void:
	active = false
	global_position = spot.global_position
	_pose()


func clear_rice() -> void:
	for grain in _rice:
		grain.queue_free()
	_rice.clear()


func _next_point(goal: Vector3) -> Vector3:
	if _is_clear(global_position, goal):
		return goal
	var from := _nearest_clear_point(global_position)
	var to := _nearest_clear_point(goal)
	var path := _graph.get_point_path(from, to)
	for i in range(path.size() - 1, -1, -1):
		if _is_clear(global_position, path[i]):
			return path[i]
	return path[0] if not path.is_empty() else goal


func _nearest_clear_point(from: Vector3) -> int:
	var best := _graph.get_closest_point(from)
	var best_distance := INF
	for id in _graph.get_point_ids():
		var point := _graph.get_point_position(id)
		var distance := from.distance_to(point)
		if distance < best_distance and _is_clear(from, point):
			best = id
			best_distance = distance
	return best


func _is_clear(from: Vector3, to: Vector3) -> bool:
	var a := Vector3(from.x, 0.25, from.z)
	var b := Vector3(to.x, 0.25, to.z)
	if a.distance_to(b) < 0.05:
		return true
	var side := (b - a).normalized().cross(Vector3.UP) * 0.16
	var space := get_world_3d().direct_space_state
	for shift: Vector3 in [side, -side]:
		var query := PhysicsRayQueryParameters3D.create(a + shift, b + shift)
		query.exclude = [player.get_rid()]
		if not space.intersect_ray(query).is_empty():
			return false
	return true


func _leave_traces(travel: float) -> void:
	_step_distance += travel
	_rice_distance += travel
	if _step_distance >= STEP_LENGTH:
		_step_distance = 0.0
		_steps.pitch_scale = randf_range(0.88, 1.08)
		_steps.play()
	if _rice_distance >= RICE_EVERY:
		_rice_distance = 0.0
		for i in 3:
			_drop_rice()


func _drop_rice() -> void:
	var grain := MeshInstance3D.new()
	grain.mesh = _rice_mesh
	grain.material_override = _rice_material
	grain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(grain)
	grain.global_position = Vector3(global_position.x + randf_range(-0.14, 0.14), 0.012, global_position.z + randf_range(-0.14, 0.14))
	grain.rotation = Vector3(PI / 2.0, randf() * TAU, 0.0)
	_rice.append(grain)
	if _rice.size() > MAX_RICE:
		_rice.pop_front().queue_free()


func _pose() -> void:
	var offset := player.camera.global_position - global_position
	rotation.y = atan2(offset.x, offset.z)
	var closeness := clampf(1.0 - (_flat_distance(player.global_position) - 0.9) / 1.8, 0.0, 1.0)
	_head.rotation.z = sin(global_position.x * 5.0 + global_position.z * 3.0) * 0.26
	_arm_left.rotation.x = -1.45 * closeness
	_arm_right.rotation.x = -1.25 * closeness


func _flat_distance(point: Vector3) -> float:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length()
