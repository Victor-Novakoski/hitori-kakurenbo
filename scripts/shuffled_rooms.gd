class_name ShuffledRooms
extends Node3D
## Os cômodos que trocam de lugar. Cada um é uma cópia recortada da casa como ela está
## agora, com as portas fechadas. O cômodo de trás de uma porta é encostado nela antes de
## a folha correr: o que se vê pela porta é onde se entra. Passada a porta, ela se fecha
## fora da vista, e o cômodo de antes some. A oitava porta é sempre o banho.
##
## Só o mecanismo. O que espera em cada cômodo: scripts/rounds/lost_rooms.gd.

## Uma porta começou a abrir, e já se vê o cômodo número [param count].
signal opened(count: int)
## Quem joga entrou pela primeira vez no cômodo número [param count].
signal entered(count: int)

const PastSounds := preload("res://scripts/sound/night_2007.gd")
const LAST := 8
const BATH := "bath"
## Longe da casa montada, que fica parada e escondida.
const AWAY := Vector3(300.0, 0.0, 0.0)
## Onde o próximo cômodo espera a sua porta.
const WAITING := Vector3(300.0, -40.0, 0.0)
## Entre as duas meias paredes corre a folha.
const GAP := 0.05
const DOOR_TOP := 1.8
const CEILING := 2.4
const HALF_KEN := 0.91
## Onde ele fica parado: precisa caber quem entra e ainda sobrar distância.
const WIDE: Array[String] = ["altar_room", "guest_room", "kids_room"]
const RICE: Array[String] = ["altar_room", "guest_room", "kids_room", "kitchen", "hall", "tv_room"]


## Uma porta, com o eixo z apontando para fora do cômodo.
class Door:
	var frame: Transform3D
	var width: float
	var leaf: Node3D


class Room:
	var name: String
	var number: int
	## Os filhos estão nas medidas da casa montada: a transformação leva da casa ao mundo.
	var node: Node3D
	var area: Rect2
	var doors: Array[Door] = []
	## A porta por onde se entra.
	var entry: Door
	## Luz -> a força dela, sem o momento.
	var lights := {}
	var brightness := 1.0
	var is_ready := false
	var was_entered := false

	func to_world(door: Door) -> Transform3D:
		return node.transform * door.frame


var game: Game
## Enfeita um cômodo antes de ele ser visto (await): recebe o Room.
var dress := Callable()
## Portas abertas até agora.
var count := 0
var current: Room
## O cômodo do outro lado da porta aberta, ou null.
var beyond: Room
## A porta aberta, de current.
var way: Door
## Os cômodos sorteados: names[0] é onde tudo começa, e names[n], o da porta n.
var names: Array[String] = []

var _next: Room
var _sleeve: Node3D
var _is_moving := false
var _spots_of: Room
var _open_side := 1.0
var _wood: Material
var _paper: Material
var _dark := StandardMaterial3D.new()


func _ready() -> void:
	_dark.albedo_color = Color(0.012, 0.012, 0.014)
	_dark.roughness = 1.0
	_wood = (game.house.get_node("LeafStudyEdge") as MeshInstance3D).material_override
	_paper = (game.house.get_node("LeafStudy") as MeshInstance3D).material_override


func _exit_tree() -> void:
	_drop_spots()
	if is_instance_valid(game) and is_instance_valid(game.house):
		game.house.to_house = Callable()
		game.house.props_parent = null
		game.house.visible = true


# --- O sorteio ----------------------------------------------------------------

## Os cômodos de uma passagem, sem repetir nenhum: o do começo, sete e o banho. O 6 é
## grande, o 5 tem chão para o arroz, e o 3 e o 7, outra porta por onde as pegadas saem.
static func draw(start: String, rooms: Dictionary) -> Array[String]:
	var left: Array = rooms.keys().filter(func(room: String) -> bool: return room != start and room != BATH)
	left.shuffle()
	var picked := {0: start, LAST: BATH}
	var needs := {
		6: func(room: String) -> bool: return room in WIDE,
		5: func(room: String) -> bool: return room in RICE,
		3: func(room: String) -> bool: return rooms[room][1].size() > 1,
		7: func(room: String) -> bool: return rooms[room][1].size() > 1,
	}
	for number: int in needs:
		var options: Array = left.filter(needs[number])
		picked[number] = options[0]
		left.erase(options[0])
	for number: int in [1, 2, 4]:
		picked[number] = left.pop_back()
	var order: Array[String] = []
	for number in LAST + 1:
		order.append(picked[number])
	return order


# --- Começo e fim ---------------------------------------------------------------

## O cômodo avulso em que o ponto da casa está, longe das paredes, ou "".
static func room_for(house: ChangingHouse, point: Vector3, margin := 0.4) -> String:
	for room: String in house.loose_rooms:
		if room != BATH and (house.loose_rooms[room][0] as Rect2).grow(-margin).has_point(Vector2(point.x, point.z)):
			return room
	return ""


## Monta o cômodo em que o jogador está e o leva para dentro da cópia (await). Chamar com a
## luz apagada: nada muda de lugar para quem olha.
func begin(start: String) -> void:
	names = draw(start, game.house.loose_rooms)
	current = _make_room(start, 0)
	current.node.position = AWAY
	current.node.visible = true
	current.was_entered = true
	await _settle_physics()
	_move_player(game.player.global_position + AWAY, game.player.rotation.y)
	game.house.to_house = _in_house
	game.house.visible = false
	_show_spots(current)
	_prepare()


## Devolve o jogador à casa montada, no mesmo ponto do cômodo em que está.
func finish() -> void:
	_drop_spots()
	var here := _room_of_player()
	var back := here.node.transform.affine_inverse()
	_move_player(back * game.player.global_position, game.player.rotation.y + back.basis.get_euler().y)
	game.house.to_house = Callable()
	game.house.visible = true


func _move_player(spot: Vector3, yaw: float) -> void:
	var pitch := game.player.camera.rotation.x
	game.player.place_at(spot, wrapf(yaw, -PI, PI))
	game.player.camera.rotation.x = pitch
	game.player.reset_physics_interpolation()


func _in_house(point: Vector3) -> Vector3:
	return _room_of_player().node.transform.affine_inverse() * point


func _settle_physics() -> void:
	for i in 2:
		await get_tree().physics_frame


# --- Portas -------------------------------------------------------------------

func _process(_delta: float) -> void:
	for room: Room in [current, beyond]:
		if room == null:
			continue
		for light: Light3D in room.lights:
			light.light_energy = room.lights[light] * game.room_light * room.brightness * randf_range(0.88, 1.0)
	if current == null or _is_moving:
		return
	var here := _room_of_player()
	if here != _spots_of:
		_show_spots(here)
	if not here.was_entered and (beyond == null or _depth() > 0.35):
		here.was_entered = true
		entered.emit(here.number)
	# Ninguém está olhando: a porta se fecha.
	if beyond != null and _depth() > 1.0 and not _is_in_view(current.to_world(way)):
		close_behind()


## Quanto o jogador já passou da porta aberta, em metros; negativo, ainda não passou.
func _depth() -> float:
	return (current.to_world(way).affine_inverse() * game.player.global_position).z - GAP / 2.0


func _room_of_player() -> Room:
	return beyond if beyond != null and _depth() > 0.0 else current


## O cômodo em que o jogador já entrou e está, ou null enquanto uma porta corre.
func current_room() -> Room:
	if current == null or _is_moving:
		return null
	var here := _room_of_player()
	return here if here.was_entered else null


## As portas de [param room] que estão fechadas agora.
func closed_doors(room: Room) -> Array[Door]:
	return room.doors.filter(func(door: Door) -> bool: return door != way and not (beyond == room and door == room.entry))


func _show_spots(room: Room) -> void:
	_drop_spots()
	_spots_of = room
	for i in room.doors.size():
		var door := room.doors[i]
		if door == way or (beyond == room and door == room.entry):
			continue
		game.add_spot("porta_%d" % i, room.to_world(door) * Vector3(0.0, 1.05, -0.02), "Abrir", _refuse if room.number == LAST else open.bind(room, door))


func _drop_spots() -> void:
	_spots_of = null
	if is_instance_valid(game):
		for i in 6:
			game.remove_spot("porta_%d" % i)


## Do banho não se sai: a porta daria noutro banho.
func _refuse() -> void:
	game.play(Sfx.knock(), -10.0)
	game.think("Trancada.\nVocê não trancou.", 3.0)


## Abre [param door] (await): fecha a que estiver aberta, encosta o cômodo sorteado e corre
## a folha. Voltar pela mesma porta também conta, e dá noutro cômodo.
func open(room: Room, door: Door) -> void:
	if _is_moving or room != _room_of_player() or (beyond != null and absf(_depth()) < 0.35):
		return
	if beyond != null:
		await close_behind(0.22)
	_is_moving = true
	_drop_spots()
	while _next == null or not _next.is_ready:
		await game.next_frame()
	beyond = _next
	_next = null
	way = door
	count += 1
	var turned := Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, GAP))
	beyond.node.transform = current.to_world(door) * turned * beyond.entry.frame.affine_inverse()
	beyond.node.visible = true
	# Só a folha desta porta fecha o vão; a do outro lado espera a vez dela.
	_set_leaf(beyond.entry, false)
	_open_side = 1.0 if randf() < 0.5 else -1.0
	_make_sleeve(door)
	await _settle_physics()
	opened.emit(count)
	game.play_at(PastSounds.sliding_door(1.0, false), current.to_world(door).origin + Vector3.UP, 0.0)
	(door.leaf.get_node("Body") as StaticBody3D).collision_layer = 0
	await _slide(door, _open_side * (door.width - 0.03), 0.75)
	_is_moving = false
	_prepare()


## Fecha a porta aberta (await) e some com o cômodo em que o jogador não está.
func close_behind(seconds := 0.45) -> void:
	_is_moving = true
	_drop_spots()
	var here := _room_of_player()
	var gone := current if here == beyond else beyond
	game.play_at(PastSounds.sliding_door(0.5, true), current.to_world(way).origin + Vector3.UP, 1.0)
	(way.leaf.get_node("Body") as StaticBody3D).collision_layer = 1
	await _slide(way, 0.0, seconds)
	_set_leaf(here.entry if here == beyond else way, true)
	_sleeve.queue_free()
	gone.node.queue_free()
	current = here
	beyond = null
	way = null
	_is_moving = false


func _slide(door: Door, to: float, seconds: float) -> void:
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(door.leaf, "position:x", to, seconds)
	await tween.finished


func _set_leaf(door: Door, value: bool) -> void:
	door.leaf.visible = value
	(door.leaf.get_node("Body") as StaticBody3D).collision_layer = 1 if value else 0


func _is_in_view(door: Transform3D) -> bool:
	var camera := game.player.camera
	for x: float in [-0.4, 0.0, 0.4]:
		for y: float in [0.3, 1.0, 1.7]:
			if camera.is_position_in_frustum(door * Vector3(x, y, 0.0)):
				return true
	return false


# --- Cômodos --------------------------------------------------------------------

## Monta o próximo longe daqui, para a porta não esperar por ele.
func _prepare() -> void:
	var number := mini(count + 1, LAST)
	var room := _make_room(names[number], number)
	_next = room
	room.node.position = WAITING
	await _settle_physics()
	if dress.is_valid():
		await dress.call(room)
	room.is_ready = true


func _make_room(name: String, number: int) -> Room:
	var house := game.house
	var plan: Array = house.loose_rooms[name]
	var room := Room.new()
	room.name = name
	room.number = number
	room.area = plan[0]
	room.node = Node3D.new()
	room.node.name = "Room%d" % number
	room.node.visible = false
	add_child(room.node, true)
	for item: Node in house.get_children():
		# Sem dono é o que o capítulo pôs: folhas, pegadas, linhas. O telhado e o quintal
		# nascem na origem da casa, que cai dentro de um cômodo.
		if item is Node3D and item.owner != null and not item.name.begins_with("Leaf") and not item.name.begins_with("Roof") and not item.name.begins_with("Yard"):
			_copy(item, room)
	for light: Light3D in house.get_node("Lights").get_children():
		if light is OmniLight3D and light.visible and room.area.has_point(_flat(light.position)):
			var copy := light.duplicate() as OmniLight3D
			room.node.add_child(copy)
			room.lights[copy] = game._base_energy[light]
	_make_shell(room, plan[1])
	for hole: Array in plan[2]:
		var frame := _side_frame(room.area, hole[0], (hole[1] + hole[2]) / 2.0)
		_make_panel(room.node, frame * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.02)), hole[2] - hole[1], _paper)
	for entry: Array in plan[1]:
		var door := Door.new()
		door.frame = _side_frame(room.area, entry[0], entry[1])
		door.width = entry[2]
		var holder := Node3D.new()
		room.node.add_child(holder)
		holder.transform = door.frame
		# Meia soleira e meia verga: a outra metade é do cômodo vizinho.
		var sill := AABB(Vector3(-door.width / 2.0 - 0.06, -0.05, -0.01), Vector3(door.width + 0.12, 0.052, GAP / 2.0 + 0.012))
		_add_box(holder, sill, _wood)
		_add_body(holder, sill, 1)
		sill.position.y = DOOR_TOP
		_add_box(holder, sill, _wood)
		door.leaf = _make_panel(holder, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, GAP / 2.0)), door.width + 0.06, _paper if door.width > 0.88 else _wood)
		room.doors.append(door)
	room.entry = room.doors.pick_random()
	return room


## Onde fica o ponto [param along] de um lado, com z para fora.
func _side_frame(area: Rect2, side: int, along: float) -> Transform3D:
	match side:
		0:
			return Transform3D(Basis(Vector3.UP, PI), Vector3(along, 0.0, area.position.y))
		1:
			return Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(area.end.x, 0.0, along))
		2:
			return Transform3D(Basis.IDENTITY, Vector3(along, 0.0, area.end.y))
	return Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(area.position.x, 0.0, along))


func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


## Copia uma peça da casa, se ela é deste cômodo. Caixa reta é cortada na linha da parede;
## o resto vai inteiro.
func _copy(item: Node3D, room: Room) -> void:
	var is_straight := item.basis.is_equal_approx(Basis.IDENTITY)
	if item is MeshInstance3D and item.mesh is BoxMesh and is_straight:
		# A terra de baixo da casa.
		if item.position.y + item.mesh.size.y / 2.0 < -0.4:
			return
		var box := _cut(AABB(item.position - item.mesh.size / 2.0, item.mesh.size), room.area)
		if box.size == Vector3.ZERO:
			return
		# Fitas dos tatames: do terceiro cômodo em diante os cantos se juntam.
		if item.mesh.size.y < 0.0035 and room.number >= 3 and room.name != BATH:
			return
		var copy := _add_box(room.node, box, item.material_override)
		copy.visible = item.visible
		copy.cast_shadow = item.cast_shadow
		var body := item.get_node_or_null("Body") as StaticBody3D
		if body != null:
			_add_body(room.node, box, body.collision_layer)
		if room.number >= 3 and body != null and _is_tatami(item.material_override):
			_lay_grid(room, box)
		return
	if item is StaticBody3D and is_straight and item.get_child(0) is CollisionShape3D:
		var size: Vector3 = (item.get_child(0).shape as BoxShape3D).size
		var box := _cut(AABB(item.position - size / 2.0, size), room.area)
		if box.size != Vector3.ZERO:
			_add_body(room.node, box, item.collision_layer)
		return
	if item.name in ["Hideouts", "Places", "Lights"] or not room.area.grow(0.04).has_point(_flat(item.position)):
		return
	var copy := item.duplicate() as Node3D
	room.node.add_child(copy)
	copy.position = _pull_in(item.position, room.area, 0.02)
	for sound in copy.find_children("*", "AudioStreamPlayer3D", true, false):
		sound.free()


## O ponto, trazido para dentro se está a menos de [param margin] da linha, ou já fora dela.
func _pull_in(at: Vector3, area: Rect2, margin: float) -> Vector3:
	var inner := area.grow(-margin)
	return Vector3(clampf(at.x, inner.position.x, inner.end.x), at.y, clampf(at.z, inner.position.y, inner.end.y))


## A caixa cortada na área, ou vazia se não é daqui. Folha fina na linha da parede entra
## inteira: cada lado tem a sua.
func _cut(box: AABB, area: Rect2) -> AABB:
	for axis: int in [0, 2]:
		var low: float = area.position.x if axis == 0 else area.position.y
		var high: float = area.end.x if axis == 0 else area.end.y
		var middle := box.get_center()[axis]
		if box.size[axis] <= 0.055 and minf(absf(middle - low), absf(middle - high)) < 0.05:
			var deep := maxf(minf(absf(middle - low), absf(middle - high)), box.size[axis] / 2.0)
			var is_low := absf(middle - low) < absf(middle - high)
			box.position[axis] = (low + deep if is_low else high - deep) - box.size[axis] / 2.0
		var from := maxf(box.position[axis], low)
		var to := minf(box.end[axis], high)
		if to - from < minf(0.004, box.size[axis] * 0.9):
			return AABB()
		box.position[axis] = from
		box.size[axis] = to - from
	return box


func _is_tatami(material: Material) -> bool:
	return material is ShaderMaterial and material.get_shader_parameter("kind") == 2


## Os tatames todos no mesmo sentido, em grade, com os quatro cantos juntos: assim só se
## põem para velar alguém. Ninguém explica.
func _lay_grid(room: Room, floor_box: AABB) -> void:
	var edge: Material = (game.house.find_child("LeafStudyEdge", false, false) as MeshInstance3D).material_override
	for item: Node in game.house.get_children():
		if item is MeshInstance3D and item.mesh is BoxMesh and item.mesh.size.y < 0.0035:
			edge = item.material_override
			break
	var is_wide := floor_box.size.x >= floor_box.size.z
	var long := 0 if is_wide else 2
	var short := 2 - long
	var add := func(axis: int, at: float, width: float, height: float) -> void:
		var strip := AABB(Vector3(floor_box.position.x, 0.0, floor_box.position.z), Vector3(floor_box.size.x, height, floor_box.size.z))
		strip.position[axis] = at - width / 2.0
		strip.size[axis] = width
		var part := _cut(strip, room.area)
		if part.size != Vector3.ZERO:
			_add_box(room.node, part, edge)
	for i in roundi(floor_box.size[short] / HALF_KEN) + 1:
		add.call(short, floor_box.position[short] + i * HALF_KEN, 0.062, 0.003)
	for i in ceili(floor_box.size[long] / (HALF_KEN * 2.0)) + 1:
		add.call(long, minf(floor_box.position[long] + i * HALF_KEN * 2.0, floor_box.end[long]), 0.006, 0.0032)


## O avesso das paredes: fecha tudo por fora, menos as portas. Sem isto, o vazio apareceria
## pelas ripas e pela bandeira de cima das folhas.
func _make_shell(room: Room, doors: Array) -> void:
	for side in 4:
		var is_across := side in [0, 2]
		var from: float = room.area.position.x if is_across else room.area.position.y
		var to: float = room.area.end.x if is_across else room.area.end.y
		var holes: Array = doors.filter(func(door: Array) -> bool: return door[0] == side)
		holes.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
		# Um centímetro além das quinas, para as duas paredes se cruzarem sem vão.
		var start := from - 0.01
		for hole: Array in holes + [[side, to + 0.01, 0.0]]:
			var end: float = hole[1] - hole[2] / 2.0
			_add_shell(room, side, start, end, -0.5, CEILING)
			_add_shell(room, side, end, hole[1] + hole[2] / 2.0, DOOR_TOP, CEILING)
			start = hole[1] + hole[2] / 2.0


func _add_shell(room: Room, side: int, from: float, to: float, y0: float, y1: float) -> void:
	if to - from < 0.01:
		return
	var frame := _side_frame(room.area, side, (from + to) / 2.0)
	var center := frame * Vector3(0.0, (y0 + y1) / 2.0, 0.005)
	var size := Vector3(to - from, y1 - y0, 0.008) if side in [0, 2] else Vector3(0.008, y1 - y0, to - from)
	var box := AABB(center - size / 2.0, size)
	_add_box(room.node, box, _dark)
	_add_body(room.node, box, 1)


## Folha de correr: papel com moldura de madeira, ou madeira.
func _make_panel(parent: Node3D, frame: Transform3D, width: float, material: Material) -> Node3D:
	var panel := Node3D.new()
	parent.add_child(panel)
	panel.transform = frame
	var box := AABB(Vector3(-width / 2.0, 0.003, -0.011), Vector3(width, DOOR_TOP + 0.005, 0.022))
	_add_body(panel, box, 1)
	if material == _wood:
		# A mesma folha de tábuas das portas estreitas da casa, do tamanho do vão.
		var leaf: Node3D = preload("res://assets/furniture/plank_door.glb").instantiate()
		panel.add_child(leaf)
		leaf.position.y = 0.003
		leaf.scale = Vector3(width / 0.84, (DOOR_TOP + 0.005) / 1.76, 0.8)
		return panel
	_add_box(panel, box, material)
	for x: float in [-width / 2.0 + 0.045, width / 2.0 - 0.045]:
		_add_box(panel, AABB(Vector3(x - 0.015, 0.003, -0.0125), Vector3(0.03, DOOR_TOP + 0.005, 0.025)), _wood)
	# O puxador, dos dois lados.
	_add_box(panel, AABB(Vector3(-width / 2.0 + 0.11, 0.85, -0.013), Vector3(0.06, 0.08, 0.026)), _wood)
	return panel


## O batente entre as duas meias paredes, do lado contrário ao que a folha correu.
func _make_sleeve(door: Door) -> void:
	_sleeve = Node3D.new()
	add_child(_sleeve)
	_sleeve.transform = current.to_world(door)
	var post := -_open_side * (door.width / 2.0 + 0.055) - 0.025
	_add_box(_sleeve, AABB(Vector3(post, 0.0, 0.0), Vector3(0.05, DOOR_TOP, GAP)), _wood)


func _add_box(parent: Node3D, box: AABB, material: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box.size
	item.mesh = mesh
	item.material_override = material
	parent.add_child(item)
	item.position = box.get_center()
	return item


func _add_body(parent: Node3D, box: AABB, layer: int) -> void:
	var shape := CollisionShape3D.new()
	var form := BoxShape3D.new()
	form.size = box.size
	shape.shape = form
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.add_child(shape)
	body.name = "Body"
	parent.add_child(body, true)
	body.position = box.get_center()


# --- O que há num cômodo ------------------------------------------------------------

## Se [param what] cabe no ponto do cômodo, nas medidas da casa, sem bater em nada.
func fits(room: Room, at: Vector3, radius: float, height := 1.2) -> bool:
	var body := CapsuleShape3D.new()
	body.radius = radius
	body.height = maxf(height, radius * 2.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = 3
	query.exclude = [game.player.get_rid()]
	query.transform.origin = room.node.transform * Vector3(at.x, 0.06 + body.height / 2.0, at.z)
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Diante de uma porta, do lado de dentro.
func inside(door: Door, depth := 0.45) -> Vector3:
	return door.frame * Vector3(0.0, 0.0, -depth)


## O ponto livre mais longe da entrada, nas medidas da casa, entre os que se veem do outro
## cômodo por quem para diante da porta.
func far_spot(room: Room) -> Vector3:
	var eye := inside(room.entry, 0.1) + Vector3.UP * 0.9
	var best := room.area.get_center()
	var farthest := 0.0
	var inner := room.area.grow(-0.4)
	for i in 100:
		var spot := inner.position + inner.size * Vector2(i % 10, i / 10) / 9.0
		var at := Vector3(spot.x, 0.0, spot.y)
		var away := Vector2(eye.x, eye.z).distance_to(spot)
		var seen := room.entry.frame.affine_inverse() * at
		# Mesmo de quem não para bem no meio da porta.
		if [-0.22, 0.22].any(func(eye_x: float) -> bool: return absf(lerpf(eye_x, seen.x, 0.6 / (0.6 - seen.z))) > room.entry.width / 2.0 - 0.1):
			continue
		if away <= farthest or is_soft(at) or not fits(room, at, 0.24):
			continue
		var query := PhysicsRayQueryParameters3D.create(room.node.transform * eye, room.node.transform * (at + Vector3.UP * 0.9), 1, [game.player.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			farthest = away
			best = spot
	return Vector3(best.x, 0.0, best.y)


## Futon e almofada não barram o passo, mas ninguém pisa neles.
func is_soft(at: Vector3) -> bool:
	return game.house.soft_floor.any(func(area: Rect2) -> bool: return area.grow(0.05).has_point(_flat(at)))


## Por onde se anda dentro do cômodo de um ponto a outro, desviando dos móveis.
## [param radius] é a largura de quem anda: fina para as pegadas dela.
func path_in(room: Room, from: Vector3, to: Vector3, radius := 0.14) -> Array[Vector3]:
	const CELL := 0.18
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, Vector2i((room.area.size / CELL).ceil()))
	grid.cell_size = Vector2.ONE * CELL
	grid.offset = room.area.position + Vector2.ONE * CELL / 2.0
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for x in grid.region.size.x:
		for y in grid.region.size.y:
			var at := grid.get_point_position(Vector2i(x, y))
			var spot := Vector3(at.x, 0.0, at.y)
			grid.set_point_solid(Vector2i(x, y), (radius < 0.2 and is_soft(spot)) or not fits(room, spot, radius, 0.5))
	var cell := func(point: Vector3) -> Vector2i:
		return Vector2i(((_flat(point) - room.area.position) / CELL).floor()).clamp(Vector2i.ZERO, grid.region.size - Vector2i.ONE)
	for end: Vector3 in [from, to]:
		grid.set_point_solid(cell.call(end), false)
	var points := grid.get_point_path(cell.call(from), cell.call(to), true)
	var path: Array[Vector3] = [from]
	# De três em três quadrados, a pegada segue uma linha de gente. Um corpo largo não pode
	# cortar a quina da mesa: segue todos.
	var stride := 3 if radius < 0.2 else 1
	for i in range(stride, points.size() - stride + 1, stride):
		path.append(Vector3(points[i].x, 0.0, points[i].y))
	path.append(to)
	return path
