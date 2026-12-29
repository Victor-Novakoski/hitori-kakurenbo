class_name ChangingHouse
extends Node3D
## A casa e os seus lugares com nome. Script nenhum escreve posição da casa em número:
## pede at("tub", desvio), e a cena acompanha o móvel quando ele muda de parede. Os
## lugares, o chão e os caminhos vêm prontos de tools/build_scenes.gd.
##
## A casa que muda quando ninguém olha. O jardim some, as portas da varanda
## somem, e cada quina virada traz um corredor que não estava lá.

signal corridor_entered(count: int)

enum Side { NORTH, EAST, SOUTH, WEST }

const RING := 3.63
## Quanto um caminho de outro cômodo parece mais longe, em metros.
const OTHER_ROOM := 50.0
const NORMALS: Array[Vector3] = [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]

## [área no chão, StepSounds.Floor]: vale a primeira que contém o ponto; fora, tatame.
@export var floors: Array = []
## [área, número]: as partes da casa que o capítulo 5 conta. Ver wing_at().
@export var wings: Array = []
## [área, nome]: os cômodos da casa nova. Ver room_at().
@export var rooms: Array = []
## Os cômodos que trocam de lugar: nome -> [área, portas, vãos a tapar], em metros. Porta:
## [lado, meio, largura]. Ver shuffled_rooms.gd.
@export var loose_rooms := {}
## Futons e almofadas: não barram o passo, mas esconderiam as pegadas.
@export var soft_floor: Array[Rect2] = []
## Por onde ela anda: pontos, e pares de pontos ligados.
@export var way_points := PackedVector3Array()
@export var way_links := PackedInt32Array()
## A casa toda e o jardim, vistos de cima.
@export var bounds := Rect2()
@export var garden := Rect2()

var player: Player
## Enquanto os cômodos trocam: do ponto no mundo ao mesmo ponto na casa montada.
var to_house := Callable()
## Onde entra o que put_model() e as outras põem. Nulo, na própria casa.
var props_parent: Node3D
var changed := false
var corridors := 0

var _side := -1
var _direction := 1
var _props: Array[Node3D] = []
var _graph: AStar3D

@onready var _maze: Node3D = $Maze
@onready var _places: Node3D = $Places


func _ready() -> void:
	set_changed(false)


func _process(_delta: float) -> void:
	# Na casa japonesa quem conta são as portas.
	if not changed or player == null or not rooms.is_empty():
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


func put_model(file: String, spot: Vector3, yaw := 0.0) -> Node3D:
	var item: Node3D = load("res://assets/furniture/%s.glb" % file).instantiate()
	_put(item, spot, yaw)
	return item


## Grãos de arroz espalhados pelo corredor, num desenho só.
func scatter_rice(side: int, count: int) -> void:
	var spots: Array[Vector3] = []
	for i in count:
		spots.append(point_on(side, randf_range(-0.9, 1.0), 0.0015) + NORMALS[side] * clampf(randfn(0.0, 0.16), -0.5, 0.5))
	_put(rice_mesh(spots), Vector3.ZERO, 0.0)


static func rice_mesh(spots: Array[Vector3]) -> MultiMeshInstance3D:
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
	grains.instance_count = spots.size()
	for i in spots.size():
		var turned := Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(Vector3(0.004, 0.0036, 0.01))
		grains.set_instance_transform(i, Transform3D(turned, spots[i]))
	var item := MultiMeshInstance3D.new()
	item.multimesh = grains
	return item


## Se o ponto fica no piso baixo da entrada.
func is_low(point: Vector3) -> bool:
	return room_at(point) == "genkan"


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
	(props_parent if is_instance_valid(props_parent) else self).add_child(item)
	item.global_position = spot
	item.rotation.y = yaw
	_props.append(item)


func clear_props() -> void:
	for prop: Variant in _props:
		if is_instance_valid(prop):
			prop.queue_free()
	_props.clear()


# --- Lugares ----------------------------------------------------------------

## O ponto a [param offset] do lugar, medido como o móvel está virado: +z sai dele
## para dentro do cômodo, e +x é a direita de quem é o móvel.
func at(place: String, offset := Vector3.ZERO) -> Vector3:
	return _place(place).global_transform * offset


## O giro do lugar, mais [param turn].
func facing(place: String, turn := 0.0) -> float:
	return wrapf(_place(place).global_rotation.y + turn, -PI, PI)


func _place(place: String) -> Node3D:
	return _places.get_node(place)


func floor_at(point: Vector3) -> StepSounds.Floor:
	if to_house.is_valid():
		point = to_house.call(point)
	for zone: Array in floors:
		if (zone[0] as Rect2).has_point(Vector2(point.x, point.z)):
			return zone[1]
	return StepSounds.Floor.TATAMI


## Em que parte da casa o ponto está, ou -1 na passagem entre elas.
func wing_at(point: Vector3) -> int:
	for zone: Array in wings:
		if (zone[0] as Rect2).has_point(Vector2(point.x, point.z)):
			return zone[1]
	return -1


## O cômodo em que o ponto está, ou "".
func room_at(point: Vector3) -> String:
	for zone: Array in rooms:
		if (zone[0] as Rect2).has_point(Vector2(point.x, point.z)):
			return zone[1]
	return ""


# --- Caminhos ---------------------------------------------------------------

## O ponto mais perto por onde ela anda.
func on_way(point: Vector3) -> Vector3:
	return _nearest_link(point)[0]


## O ponto dos caminhos mais longe de [param point].
func far_from(point: Vector3) -> Vector3:
	var best := way_points[0]
	for spot in way_points:
		if spot.distance_squared_to(point) > best.distance_squared_to(point):
			best = spot
	return best


## O caminho de [param from] até o ponto mais longe de [param point] a que se chega sem
## passar perto dele. Na casa antiga, em linha reta, pelo jardim.
func way_away(point: Vector3, from: Vector3) -> Array[Vector3]:
	if rooms.is_empty():
		return [from, far_from(point)]
	var flat := Vector3(point.x, 0.0, point.z)
	var start := _nearest_link(from)
	var margin := minf(flat.distance_to(start[0]), 3.0) - 0.1
	var is_safe := func(a: Vector3, b: Vector3) -> bool:
		return Geometry3D.get_closest_point_to_segment(flat, a, b).distance_to(flat) >= margin
	# Ponto alcançado -> o anterior.
	var before := {}
	var open: Array[int] = []
	for end: int in [start[1], start[2]]:
		if is_safe.call(start[0], way_points[end]):
			before[end] = -1
			open.append(end)
	var best := -1
	var farthest := flat.distance_to(start[0])
	while not open.is_empty():
		var here: int = open.pop_front()
		if way_points[here].distance_to(flat) > farthest:
			farthest = way_points[here].distance_to(flat)
			best = here
		for next in _way_graph().get_point_connections(here):
			if next not in before and is_safe.call(way_points[here], way_points[next]):
				before[next] = here
				open.append(next)
	var path: Array[Vector3] = []
	while best != -1:
		path.push_front(way_points[best])
		best = before[best]
	path.push_front(start[0])
	path.push_front(from)
	return path


func _way_graph() -> AStar3D:
	if _graph == null:
		_graph = AStar3D.new()
		for i in way_points.size():
			_graph.add_point(i, way_points[i])
		for i in range(0, way_links.size(), 2):
			_graph.connect_points(way_links[i], way_links[i + 1])
	return _graph


## Por onde se anda de um ponto a outro, do primeiro ao último.
func way(from: Vector3, to: Vector3) -> Array[Vector3]:
	var enter := _nearest_link(from)
	var leave := _nearest_link(to)
	var middle: Array[Vector3] = []
	if enter[1] != leave[1] or enter[2] != leave[2]:
		var graph := _way_graph()
		var shortest := INF
		for start: int in [enter[1], enter[2]]:
			for end: int in [leave[1], leave[2]]:
				var points := graph.get_point_path(start, end)
				if points.is_empty():
					continue
				var length: float = enter[0].distance_to(points[0]) + points[-1].distance_to(leave[0])
				for i in points.size() - 1:
					length += points[i].distance_to(points[i + 1])
				if length < shortest:
					shortest = length
					middle.assign(points)
	var path: Array[Vector3] = [from, enter[0]]
	path.append_array(middle)
	path.append_array([leave[0], to] as Array[Vector3])
	return path


## [param count] pontos a intervalos iguais por esse caminho, sem o de partida.
func steps_between(from: Vector3, to: Vector3, count: int) -> Array[Vector3]:
	var path := way(from, to)
	var total := length_of(path)
	var steps: Array[Vector3] = []
	for i in count:
		steps.append(along(path, total * (i + 1) / count))
	return steps


static func length_of(path: Array[Vector3]) -> float:
	var total := 0.0
	for i in path.size() - 1:
		total += path[i].distance_to(path[i + 1])
	return total


## O ponto a [param distance] do começo do caminho.
static func along(path: Array[Vector3], distance: float) -> Vector3:
	for i in path.size() - 1:
		var length := path[i].distance_to(path[i + 1])
		if distance <= length and length > 0.0:
			return path[i].lerp(path[i + 1], distance / length)
		distance -= length
	return path[-1]


## [ponto, começo, fim] do trecho mais perto, de preferência no mesmo cômodo: o mais
## perto em linha reta pode estar do outro lado da parede.
func _nearest_link(point: Vector3) -> Array:
	var flat := Vector3(point.x, 0.0, point.z)
	var best := []
	var nearest := INF
	var room := room_at(point)
	for i in range(0, way_links.size(), 2):
		var spot := Geometry3D.get_closest_point_to_segment(flat, way_points[way_links[i]], way_points[way_links[i + 1]])
		var away := spot.distance_to(flat) + (0.0 if room.is_empty() or room_at(spot) == room else OTHER_ROOM)
		if away < nearest - 0.0001:
			nearest = away
			best = [spot, way_links[i], way_links[i + 1]]
	return best


# --- A casa que muda ----------------------------------------------------------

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
