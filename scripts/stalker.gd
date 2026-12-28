class_name Stalker
extends Node3D
## O boneco. Com luz, só anda quando ninguém olha. No escuro, anda sempre.
## O jogador nunca deve ver o movimento, só o resultado dele.
## Nem sempre persegue: também vagueia, observa de longe e espera parado.

signal reached_player

enum Mood { IDLE, WANDER, WATCH, AMBUSH, STALK, HUNT }

const SIGHT_MASK := 1
const SOLID_MASK := 3

const REACTION := 0.35
const CATCH_DISTANCE := 0.8
const STEP_LENGTH := 0.42
const RICE_EVERY := 0.9
const MAX_RICE := 150
const REPATH := 0.3

var mood := Mood.IDLE
var mood_time := 0.0
var was_noticed := false
## Quanto tempo o jogador está encarando sem parar.
var stare_time := 0.0
var in_dark := false
var speed := 0.9
var player: Player

var _graph := AStar3D.new()
var _unseen_time := 0.0
var _step_distance := 0.0
var _rice_distance := 0.0
var _wander_goal := Vector3.ZERO
var _next := Vector3.ZERO
var _next_goal := Vector3.INF
var _repath := 0.0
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
	for a in _graph.get_point_ids():
		for b in _graph.get_point_ids():
			if a < b and _is_clear(_graph.get_point_position(a), _graph.get_point_position(b)):
				_graph.connect_points(a, b)


func set_mood(value: Mood) -> void:
	mood = value
	mood_time = 0.0
	was_noticed = false
	stare_time = 0.0
	_next_goal = Vector3.INF
	if mood == Mood.WANDER:
		_pick_wander_goal()


func _physics_process(delta: float) -> void:
	if mood == Mood.IDLE or player == null:
		return
	mood_time += delta
	var seen := is_seen()
	if seen and not in_dark:
		was_noticed = true
		stare_time += delta
		_unseen_time = 0.0
		return
	stare_time = maxf(stare_time - delta * 0.5, 0.0)
	_unseen_time += delta
	if _unseen_time < REACTION and not in_dark:
		return
	if mood != Mood.WANDER and not player.is_hidden and _flat_distance(player.global_position) < CATCH_DISTANCE \
			and _is_clear(global_position, player.global_position):
		set_mood(Mood.IDLE)
		reached_player.emit()
		return
	match mood:
		Mood.WANDER:
			if _step_unseen(_wander_goal, delta):
				_pick_wander_goal()
		Mood.STALK, Mood.HUNT:
			if not player.is_hidden:
				_step_unseen(player.global_position, delta)
		Mood.WATCH, Mood.AMBUSH:
			_pose()


## Um passo que o deixaria à vista não acontece: ele espera na quina.
func _step_unseen(goal: Vector3, delta: float) -> bool:
	var before := global_transform
	var arrived := walk_towards(goal, delta)
	if not in_dark and is_seen():
		global_transform = before
	return arrived


func _pick_wander_goal() -> void:
	var ids := _graph.get_point_ids()
	_wander_goal = _graph.get_point_position(ids[randi() % ids.size()])


## Devolve true quando chega.
func walk_towards(goal: Vector3, delta: float) -> bool:
	_repath -= delta
	if _repath <= 0.0 or _flat_distance(_next) < 0.05 or _next_goal.distance_to(goal) > 1.0:
		_repath = REPATH
		_next_goal = goal
		_next = _next_point(goal)
	var offset := _next - global_position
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
		query.collision_mask = SIGHT_MASK
		if space.intersect_ray(query).is_empty():
			return true
	return false


## Escolhe um lugar fora da vista entre as distâncias dadas. Com [param facing],
## exige linha de visão livre: é de lá que ele observa o jogador.
func relocate(nearest: float, farthest: float, facing := false) -> bool:
	var original := global_transform
	var ids := Array(_graph.get_point_ids())
	ids.shuffle()
	for id: int in ids:
		global_position = _graph.get_point_position(id)
		var distance := _flat_distance(player.global_position)
		if distance < nearest or distance > farthest or is_seen():
			continue
		if facing and not _has_sight_line():
			continue
		_pose()
		_next_goal = Vector3.INF
		return true
	global_transform = original
	return false


## Chega mais perto num piscar de luz, sem encostar.
func lunge(gap: float) -> void:
	var offset := player.global_position - global_position
	offset.y = 0.0
	var travel := offset.length() - gap
	if travel > 0.0 and _is_clear(global_position, player.global_position):
		global_position += offset.normalized() * minf(travel, offset.length() * 0.6)
	_pose()


func distance_to_player() -> float:
	return _flat_distance(player.global_position)


func _has_sight_line() -> bool:
	var chest := global_position + Vector3.UP * 0.6 * scale.y
	var query := PhysicsRayQueryParameters3D.create(player.camera.global_position, chest)
	query.exclude = [player.get_rid()]
	query.collision_mask = SIGHT_MASK
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func sit_at(spot: Marker3D) -> void:
	set_mood(Mood.IDLE)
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
	var side := (b - a).normalized().cross(Vector3.UP) * 0.22
	var space := get_world_3d().direct_space_state
	for shift: Vector3 in [side, -side]:
		var query := PhysicsRayQueryParameters3D.create(a + shift, b + shift)
		query.exclude = [player.get_rid()]
		query.collision_mask = SOLID_MASK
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
