## A planta da casa japonesa, em meio ken (0,91 m, a largura de um tatame), e a
## montagem dela em peças. Quem chama e grava a cena é tools/build_scenes.gd.
##
## A planta é a de uma casa de Tóquio do século XIX: Morse, "Japanese Homes and Their
## Surroundings", fig. 98 (domínio público). x cresce para leste e y para o sul, onde
## ficam a varanda e o jardim; a porta da frente fica ao norte. _at(x, y) leva da planta
## para o mundo. Ver docs/casa-japonesa.md.
extends RefCounted

const HALF_KEN := 0.91
const DOOR_TOP := 1.8
const CEILING := 2.4
const GROUND := -0.45
const GENKAN_FLOOR := -0.3
## O quintal da frente, um pouco mais alto que o jardim: na altura da rua.
const YARD := -0.38
## Quanto o beiral passa da parede.
const EAVES := 0.95
## O meio da porta dos fundos, que nunca se abre, na parede norte da cozinha. Em metros.
const BACK_DOOR := 6.86
## Os arbustos junto do muro, em metros: x, z e largura. Os mesmos de tools/blender/yard.py.
const BUSHES := [[-6.9, 11.7, 1.3], [-4.6, 11.9, 1.0], [-1.4, 11.85, 1.2], [3.4, 11.95, 1.0], [5.3, 11.85, 1.25], [10.3, 11.8, 1.35], [11.7, 12.0, 0.9], [15.6, 11.8, 1.3], [18.9, 11.4, 1.5], [19.2, 6.6, 1.1], [-7.2, 6.3, 1.1]]
const MOON_WAY := Vector3(-0.35, -0.42, -1.0)
const LAMP_COLOR := Color(1.0, 0.8, 0.55)
## A força de uma lâmpada; o jogo multiplica pela luz do momento (Game.LIGHT).
const LAMP_ENERGY := 0.24

## Os cômodos: nome do lugar -> [retângulo na planta, meio livre, parte da casa]. As partes
## são as que o capítulo 5 conta: 0 frente, 1 fundos, 2 banho, 3 salas do sul, 4 varanda.
const ROOMS := {
	"genkan": [Rect2(2, -6, 2, 2), Vector2(3.4, -4.9), 0],
	"hall": [Rect2(2, -4, 2, 4), Vector2(3.1, -2.4), 0],
	"study": [Rect2(-2, -6, 4, 3), Vector2(0.6, -4.2), 0],
	"parents_room": [Rect2(-2, -3, 4, 3), Vector2(0.0, -1.7), 0],
	"tv_room": [Rect2(4, -3, 3, 3), Vector2(5.74, -1.5), 1],
	"kitchen": [Rect2(4, -6, 4, 3), Vector2(6.0, -4.0), 1],
	"sewing_room": [Rect2(8, -6, 3, 3), Vector2(9.4, -4.2), 1],
	"store": [Rect2(11, -6, 2, 3), Vector2(11.9, -4.45), 1],
	"dressing": [Rect2(7, -1, 4, 1), Vector2(8.55, -0.5), 2],
	"bath": [Rect2(8, -3, 3, 2), Vector2(8.8, -2.0), 2],
	"guest_room": [Rect2(-1, 0, 5, 4), Vector2(3.2, 2.2), 3],
	"altar_room": [Rect2(4, 0, 4, 4), Vector2(5.8, 2.2), 3],
	"kids_room": [Rect2(8, 0, 4, 4), Vector2(9.9, 1.55), 3],
	"laundry": [Rect2(12, 0, 2, 2), Vector2(13.0, 1.5), 4],
	"toilet_passage": [Rect2(13, 2, 1, 2), Vector2(13.5, 3.2), 4],
	"toilet_east": [Rect2(14, 2, 1.6, 1), Vector2(14.45, 2.5), 4],
	"veranda_floor": [Rect2(-1, 4, 15, 1), Vector2(5.5, 4.5), 4],
	"washstand": [Rect2(-2.5, 4, 1.5, 1), Vector2(-1.6, 4.6), 4],
	"toilet_west": [Rect2(-2.5, 5, 1.5, 1.5), Vector2(-1.7, 5.4), 4],
}

## Os cômodos que trocam de lugar no capítulo 3 (scripts/shuffled_rooms.gd): [retângulo,
## portas, vãos a tapar]. Porta: [lado, meio, largura]; vão: [lado, de, até]. O lado é 0 ao
## norte, 1 a leste, 2 ao sul e 3 a oeste. As portas são as da casa. A entrada vai com a sala
## de receber, e o escritório, sem o armário embutido.
const LOOSE := {
	"hall": [Rect2(2, -6, 2, 6), [[3, -3.5, 1.0], [3, -1.5, 1.0], [1, -3.525, 0.85], [1, -2.5, 1.0], [2, 3.5, 1.0]], []],
	"study": [Rect2(-1, -6, 3, 3), [[1, -3.5, 1.0]], []],
	"parents_room": [Rect2(-2, -3, 4, 3), [[1, -1.5, 1.0]], []],
	"tv_room": [Rect2(4, -3, 3, 3), [[3, -2.5, 1.0], [0, 5.5, 1.0], [2, 5.5, 1.0], [1, -0.5, 0.8]], []],
	"kitchen": [Rect2(4, -6, 4, 3), [[3, -3.525, 0.85], [2, 5.5, 1.0], [1, -3.95, 0.9]], []],
	"sewing_room": [Rect2(8, -6, 3, 3), [[3, -3.95, 0.9], [1, -4.45, 0.9]], []],
	"altar_room": [Rect2(4, 0, 4, 4), [[0, 5.5, 1.0], [3, 2.5, 1.0], [1, 2.5, 1.0], [2, 5.5, 1.0]], [[3, 1.0, 2.0]]],
	"guest_room": [Rect2(-1, 0, 5, 4), [[0, 3.5, 1.0], [1, 2.5, 1.0], [2, 2.5, 1.0]], [[1, 1.0, 2.0]]],
	"kids_room": [Rect2(8, 0, 4, 4), [[3, 2.5, 1.0], [0, 8.55, 0.9], [1, 1.45, 0.9], [2, 11.5, 1.0]], []],
	"bath": [Rect2(8, -3, 3, 2), [[2, 8.55, 0.9]], []],
}

## Luzes: nome -> [x, y, alcance]. As de papel no teto. Hall-1 é a sala
## de receber, e Hall1, o vestiário.
const LAMPS := {
	"Genkan": [3.0, -5.0, 3.5], "Hall-1": [3.0, -2.4, 4.0], "Study": [0.5, -4.5, 4.5], "Parents": [0.0, -1.5, 5.0],
	"Family": [5.5, -1.5, 4.5], "Kitchen": [6.0, -4.4, 5.0], "Sewing": [9.5, -4.5, 4.5], "Store": [12.0, -4.5, 3.5],
	"Bath": [9.3, -2.0, 3.5], "Hall1": [8.6, -0.5, 2.5], "Guest": [2.0, 2.0, 5.5], "AltarRoom": [6.0, 2.0, 5.5],
	"Kids": [10.0, 2.0, 5.5], "Laundry": [13.0, 1.25, 3.0], "ToiletEast": [14.8, 2.5, 2.0], "ToiletWest": [-1.75, 5.7, 2.5],
}

## Lugares com nome (ver at() em scripts/changing_house.gd): nome -> [x, y, giro, altura].
## O giro é o do móvel: +z sai dele para dentro do cômodo; o das portas aponta para o
## cômodo que a porta tem no nome.
const PLACES := {
	"computer": [0.5, -5.55, 0.0], "beside_computer": [0.06, -4.18, 0.6 - PI], "bookshelf": [1.72, -5.0, -PI / 2.0],
	"tv": [4.6, -0.6, PI * 0.75], "low_table": [4.89, -1.6, 0.0], "counting_wall": [6.5, -3.0, 0.0], "wall_clock": [6.5, -0.07, PI],
	"counter": [5.593, -5.6, 0.0], "fridge": [4.45, -4.6, PI / 2.0],
	"tub": [10.4, -2.24, -PI / 2.0],
	"kids_wardrobe": [12.385, 2.5, -PI / 2.0], "kids_desk": [10.3, 0.42, 0.0], "kids_futon": [10.27, 2.7, 0.0], "drawings": [11.3, 0.07, 0.0],
	"parents_wardrobe": [0.6, -0.52, PI], "parents_futon": [-1.35, -2.4, PI / 2.0],
	"store_wardrobe": [12.2, -3.5, PI], "crates": [12.3, -5.6, 0.0],
	"altar": [7.1, 0.42, 0.0], "cushion": [7.1, 1.5, 0.0],
	"front_door": [3.0, -5.95, 0.0, GENKAN_FLOOR], "step": [3.1, -5.33, 0.0, GENKAN_FLOOR],
	"guest_wardrobe": [7.385, -1.5, -PI / 2.0], "guest_futon": [1.2, 0.42, 0.0],
	"sewing": [9.5, -5.55, 0.0], "mannequin": [10.5, -5.4, -0.4],
	"laundry_wardrobe": [13.28, 0.46, 0.0], "clothesline": [13.0, 0.95, 0.0], "washtub": [9.75, -0.34, PI],
	"garden": [5.5, 9.1, 0.0, GROUND], "lantern": [3.9, 7.9, 0.0, GROUND], "veranda": [5.5, 4.45, PI],
	"door_tv_room": [4.0, -2.5, PI / 2.0], "door_kitchen": [4.0, -3.525, PI / 2.0], "door_kids": [11.5, 4.0, PI], "door_parents": [2.0, -1.5, -PI / 2.0],
	"door_altar": [5.5, 4.0, PI], "door_genkan": [3.5, -4.0, PI], "door_guest": [2.5, 4.0, PI], "door_sewing": [8.0, -3.95, PI / 2.0],
	"door_kids_parents": [8.0, 2.5, -PI / 2.0],
}

## Por onde ela anda, de porta em porta. Cada linha é um caminho, ponto a ponto.
const WAYS := [
	[[3.4, -4.9], [3.5, -4.0], [3.4, -3.525], [3.1, -2.5], [3.1, -1.5], [3.4, -0.5], [3.5, 0.0], [3.35, 0.9], [3.35, 2.0]],
	[[3.4, -3.525], [2.0, -3.5], [0.6, -3.7], [0.6, -4.3]],
	[[3.1, -1.5], [2.0, -1.5], [0.6, -1.65], [-0.4, -1.65]],
	[[3.4, -3.525], [4.0, -3.525], [5.65, -3.6], [6.9, -3.95], [8.0, -3.95], [9.2, -4.2], [11.0, -4.45], [11.9, -4.45]],
	[[3.1, -2.5], [4.0, -2.5], [5.74, -2.5]],
	[[5.65, -3.6], [5.65, -3.0], [5.74, -2.5], [5.74, -1.5], [5.74, -0.5], [5.65, 0.0], [5.65, 2.0], [5.5, 3.2], [5.5, 4.0], [5.5, 4.5]],
	[[5.74, -0.5], [7.0, -0.5], [8.55, -0.5], [8.55, -1.0], [8.6, -2.0]],
	[[8.55, -0.5], [8.55, 0.0], [8.5, 1.52], [11.2, 1.52], [12.0, 1.45], [13.45, 1.45], [13.5, 2.0], [13.5, 2.5], [13.5, 4.5]],
	[[13.5, 2.5], [14.0, 2.5], [14.45, 2.5]],
	[[11.2, 1.52], [11.23, 2.9], [11.4, 4.0], [11.4, 4.5]],
	[[8.5, 1.52], [8.5, 2.5], [8.0, 2.5], [7.2, 2.5], [5.65, 2.0], [4.0, 2.0], [3.35, 2.0], [2.6, 3.2], [2.5, 4.0], [2.5, 4.5]],
	[[13.5, 4.5], [11.4, 4.5], [5.5, 4.5], [2.5, 4.5], [-0.5, 4.5], [-1.0, 4.5], [-1.7, 4.6], [-1.7, 5.0], [-1.7, 5.4]],
]

var root: Node3D

var _lights: Node3D
var _hideouts: Node3D
var _lamp_paper := StandardMaterial3D.new()
var _shoji_paper := StandardMaterial3D.new()
## Medida -> forma: as peças iguais usam a mesma, e o arquivo da cena fica menor.
var _meshes := {}
var _shapes := {}

var _plaster := _surface(Color(0.46, 0.42, 0.34), 0.95, 0)
var _wood := _surface(Color(0.2, 0.115, 0.07), 0.65, 1)
var _plank := _surface(Color(0.3, 0.19, 0.115), 0.5, 3)
var _tatami := _surface(Color(0.5, 0.48, 0.29), 0.9, 2)
var _mat_edge := _surface(Color(0.07, 0.075, 0.06), 1.0, 6)
var _boards := _surface(Color(0.24, 0.17, 0.11), 0.85, 3)
var _tile := _surface(Color(0.4, 0.48, 0.48), 0.3, 4)
var _stone := _surface(Color(0.34, 0.35, 0.35), 0.95, 5)
var _soil := _ground(0.85)
## Na frente o caminho é de pedra: sem cascalho.
var _front_soil := _ground(0.0)
var _door_paper := _surface(Color(0.42, 0.39, 0.32), 1.0, 6)


## A casa inteira, pronta para PackedScene.pack().
func build() -> Node3D:
	root = Node3D.new()
	root.name = "House"
	root.set_script(load("res://scripts/changing_house.gd"))
	_hideouts = _group("Hideouts")
	# Cada tatame tem a sua fita: sem as faixas do desenho.
	_tatami.set_shader_parameter("mat_band", 0.0)
	# Papel que deixa passar a luz de trás: a sombra da árvore aparece do lado de dentro.
	_shoji_paper.albedo_color = Color(0.5, 0.5, 0.47)
	_shoji_paper.roughness = 1.0
	_shoji_paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shoji_paper.backlight_enabled = true
	_shoji_paper.backlight = Color(0.75, 0.75, 0.7)
	_shoji_paper.emission_enabled = true
	_shoji_paper.emission = Color(0.28, 0.36, 0.48)
	_make_floors()
	_make_walls()
	_make_garden()
	_make_front()
	_make_roof()
	for furnish: Callable in [_genkan, _hall, _study, _parents, _family, _kitchen, _sewing, _store, _bath, _guest, _altar, _kids, _laundry, _toilets]:
		furnish.call()
	_make_lights()
	_make_places()
	_own(root)
	return root


func _group(name: String) -> Node3D:
	var group := Node3D.new()
	group.name = name
	root.add_child(group)
	return group


## Tudo o que foi posto aqui vai para a cena; o que já é de um modelo fica com ele.
func _own(node: Node) -> void:
	for child in node.get_children():
		if child.owner == null:
			child.owner = root
			_own(child)


# --- Planta -----------------------------------------------------------------

func _at(x: float, y: float, height := 0.0) -> Vector3:
	return Vector3(x * HALF_KEN, height, y * HALF_KEN)


func _area(plan: Rect2) -> Rect2:
	return Rect2(plan.position * HALF_KEN, plan.size * HALF_KEN)


func _spot(place: String, offset := Vector3.ZERO) -> Vector3:
	var entry: Array = PLACES[place]
	return _at(entry[0], entry[1], entry[3] if entry.size() > 3 else 0.0) + offset.rotated(Vector3.UP, entry[2])


func _yaw(place: String, turn := 0.0) -> float:
	return wrapf(PLACES[place][2] + turn, -PI, PI)


func _make_places() -> void:
	var group := _group("Places")
	for place: String in PLACES:
		_mark(group, place, _spot(place), _yaw(place))
	for room: String in ROOMS:
		var middle: Vector2 = ROOMS[room][1]
		_mark(group, room, _at(middle.x, middle.y, GENKAN_FLOOR if room == "genkan" else 0.0), 0.0)
		root.rooms.append([_area(ROOMS[room][0]), room])
		root.wings.append([_area(ROOMS[room][0]), ROOMS[room][2]])
	for room: String in LOOSE:
		var scaled := func(entry: Array) -> Array: return [entry[0], entry[1] * HALF_KEN, entry[2] * HALF_KEN]
		root.loose_rooms[room] = [_area(LOOSE[room][0]), LOOSE[room][1].map(scaled), LOOSE[room][2].map(scaled)]
	# A água e a borda da banheira, para as mãos e o rosto no lugar certo.
	_mark(group, "tub_water", _spot("tub") + Vector3.UP * 0.405, _yaw("tub"))
	_mark(group, "tub_rim", _spot("tub", Vector3(0.0, 0.5, 0.44)), _yaw("tub"))
	root.garden = _area(Rect2(0, 5.8, 12, 6.5))
	root.floors.append([_area(Rect2(-9, 5, 32, 9)), StepSounds.Floor.EARTH])
	root.bounds = _area(Rect2(-2, -6, 16, 18.5))
	root.soft_floor.assign([_soft("kids_futon", 1.2, 1.6), _soft("cushion", 0.7, 0.7), _soft("parents_futon", 0.6, 0.9), _soft("guest_futon", 0.9, 0.6)])
	var points := PackedVector3Array()
	var links := PackedInt32Array()
	for way: Array in WAYS:
		var last := -1
		for spot: Array in way:
			var here := _at(spot[0], spot[1])
			var number := points.find(here)
			if number == -1:
				number = points.size()
				points.append(here)
			if last != -1:
				links.append_array([last, number])
			last = number
	root.way_points = points
	root.way_links = links


func _soft(place: String, width: float, depth: float) -> Rect2:
	var spot := _spot(place)
	return Rect2(spot.x - width / 2.0, spot.z - depth / 2.0, width, depth)


func _mark(parent: Node3D, name: String, at: Vector3, yaw: float) -> Marker3D:
	var marker := Marker3D.new()
	marker.name = name
	parent.add_child(marker)
	marker.position = at
	marker.rotation.y = yaw
	return marker


func _make_floors() -> void:
	const TATAMI := StepSounds.Floor.TATAMI
	const WOOD := StepSounds.Floor.WOOD
	const TILE := StepSounds.Floor.TILE
	_floor(2, 4, -6, -4.6, _stone, TILE, GENKAN_FLOOR)
	_floor(2, 4, -4.6, -4, _plank, WOOD)
	_mats(2, -4, ["AA", "BB", "CC"])
	_floor(2, 4, -1, 0, _plank, WOOD)
	_mats(-1, -6, ["AAB", "CDB", "CEE"])
	_floor(-2, -1, -6, -3, _plank, WOOD)
	_mats(-2, -3, ["ABBC", "ADDC", "EEFF"])
	_mats(4, -3, ["AAB", "CDB", "CEE"])
	_floor(7, 8, -3, -1, _plank, WOOD)
	_floor(4, 8, -6, -3, _plank, WOOD)
	_mats(8, -6, ["AAB", "CDB", "CEE"])
	_floor(11, 13, -6, -3, _plank, WOOD)
	_floor(8, 11, -3, -1, _tile, TILE)
	_floor(7, 11, -1, 0, _plank, WOOD)
	for x in [0, 4, 8]:
		_mats(x, 0, ["AABB", "CDDE", "CFFE", "GGHH"])
	_floor(-1, 0, 0, 4, _wood, WOOD)
	_floor(12, 14, 0, 4, _plank, WOOD)
	_floor(-1, 14, 4, 5, _plank, WOOD)
	_floor(14, 15.6, 2, 3, _tile, TILE)
	_floor(-2.5, -1, 4, 5, _plank, WOOD)
	_floor(-2.5, -1, 5, 6.5, _tile, TILE)
	const COVERS := [[-2.1, 13.1, -6.1, 0], [-1.1, 14.1, 0, 5.1], [14.1, 15.7, 1.9, 3.1], [-2.6, -1.1, 3.9, 6.6]]
	for i in COVERS.size():
		var cover: Array = COVERS[i]
		_box(_at((cover[0] + cover[1]) / 2.0, (cover[2] + cover[3]) / 2.0, CEILING + 0.05), Vector3((cover[1] - cover[0]) * HALF_KEN, 0.1, (cover[3] - cover[2]) * HALF_KEN), _boards, false).name = "Ceiling%d" % i


func _make_walls() -> void:
	# Fachada e entrada: porta ao norte, estrado de madeira e a sala de receber.
	_wall_at(true, -6, -2, 2)
	_wall_at(true, -6, 2, 4, [[2.1, 3.9]], GENKAN_FLOOR)
	_strip(true, -6 * HALF_KEN, 2.1 * HALF_KEN, 3.9 * HALF_KEN, GENKAN_FLOOR + 2.0, DOOR_TOP, 0.08, _wood, false)
	_wall_at(true, -6, 4, 13)
	_wall_at(false, 2, -6, -4, [], GENKAN_FLOOR)
	_wall_at(false, 4, -6, -4, [], GENKAN_FLOOR)
	_strip(true, -4.6 * HALF_KEN, 2 * HALF_KEN, 4 * HALF_KEN, GENKAN_FLOOR, 0.0, 0.06, _wood, false)
	_ramp(_at(3, -4.6), _at(3, -5.3, GENKAN_FLOOR), 1.7)
	_fusuma(true, -4, 2, 4, [1])
	_fusuma(false, 2, -4, -3, [], true)
	_fusuma(false, 2, -3, -1, [1])
	_wall_at(false, 2, -1, 0)
	_wall_at(false, 4, -4, -3, [[-3.95, -3.1]])
	_fusuma(false, 4, -3, -1, [0])
	_wall_at(false, 4, -1, 0)
	_beam(true, -1, 2, 4)
	# Escritório e quarto dos pais, a oeste, com um armário embutido entre os dois.
	_wall_at(false, -2, -6, 0)
	_fusuma(false, -1, -5, -3, [])
	_wall_at(false, -1, -6, -5)
	_wall_at(true, -5, -2, -1)
	_fusuma(true, -3, -2, -1, [])
	_wall_at(true, -3, -1, 2)
	_wall_at(true, 0, -2, 2)
	# Sala da família e cozinha: papel entre as duas, armário embutido a leste.
	_fusuma(true, -3, 4, 7, [1])
	_wall_at(true, -3, 7, 8)
	_slats("guest_wardrobe", -HALF_KEN)
	_beam(false, 7, -3, -1)
	_wall_at(true, -1, 7, 8)
	_wall_at(false, 7, -1, 0, [[-0.9, -0.1]])
	_wall_at(false, 8, -6, -1, [[-4.4, -3.5]])
	# Costura, depósito e, atrás da sala, vestiário e banho.
	_wall_at(false, 11, -6, 0, [[-4.9, -4.0]])
	_wall_at(false, 13, -6, -3)
	_wall_at(true, -3, 8, 13)
	_wall_at(true, -1, 8, 11, [[8.1, 9.0]], 0.0, _plaster)
	for side: Array in [[true, -2.94, 8, 11], [false, 8.06, -3, -1], [false, 10.94, -3, -1]]:
		_strip(side[0], side[1] * HALF_KEN, side[2] * HALF_KEN, side[3] * HALF_KEN, 0.0, 1.3, 0.03, _tile, false)
	# As três salas do sul, abertas umas para as outras e para a varanda.
	_fusuma(true, 0, 2, 4, [1])
	_fusuma(true, 0, 4, 6, [1])
	_wall_at(true, 0, 6, 12, [[8.1, 9.0]])
	_fusuma(false, 4, 0, 4, [1, 2], false, true)
	_fusuma(false, 8, 0, 4, [2], false, true)
	_wall_at(false, -1, 0, 4)
	_wall_at(true, 0, -1, 0)
	_wall_at(true, 4, -1, 0)
	_shoji(true, 4, 0, 4, [2])
	_shoji(true, 4, 4, 8, [1])
	_shoji(true, 4, 8, 12, [3])
	# Leste: quartinho da roupa, armário das crianças e o braço da varanda.
	_wall_at(false, 12, 0, 2, [[1.0, 1.9]])
	_slats("kids_wardrobe", HALF_KEN)
	_beam(false, 12, 2, 4)
	_wall_at(false, 13, 2, 4)
	_wall_at(true, 4, 12, 13)
	_wall_at(true, 2, 12, 14, [[13.1, 13.9]])
	_wall_at(true, 0, 12, 14)
	_wall_at(false, 14, 0, 4, [[2.1, 2.9]])
	_wall_at(true, 2, 14, 15.6)
	_wall_at(true, 3, 14, 15.6)
	_wall_at(false, 15.6, 2, 3)
	# Oeste: o outro sanitário, depois da pia.
	_wall_at(false, -1, 4, 5, [[4.1, 4.9]])
	_wall_at(true, 4, -2.5, -1)
	_wall_at(false, -2.5, 4, 6.5)
	_wall_at(true, 5, -2.5, -1, [[-2.1, -1.3]])
	_wall_at(false, -1, 5, 6.5)
	_wall_at(true, 6.5, -2.5, -1)
	# Varanda: vidro para o jardim.
	_glass(true, 5, -1, 14, 5)
	_glass(false, 14, 4, 5)
	_make_leaves()
	for window: Array in [[true, -5.95, -0.3, 1.5], [true, -5.95, 8.6, 10.4], [false, -1.95, -2.4, -0.6]]:
		_window(window[0], window[1], window[2], window[3])


## A folha de cada porta estreita, aberta: a que corre fica ao lado do vão; onde não há
## parede para ela, a porta é de dobradiça e encosta na parede vizinha. O puxador fica do
## lado que fecha.
## Nome da folha -> [ao longo de x, a outra coordenada, meio da folha, lado do puxador]
const LEAVES := {
	"Kitchen": [false, 4.07, -4.45, 1], "Sewing": [false, 8.07, -4.9, 1], "Store": [false, 10.93, -5.4, 1],
	"Dressing": [true, -0.92, 7.52, 1], "Bath": [true, -0.93, 9.5, -1], "Kids": [true, 0.07, 9.5, -1],
	"Laundry": [false, 12.07, 0.52, 1], "Passage": [false, 13.07, 2.52, 1], "ToiletEast": [false, 13.93, 3.4, -1],
	"Washstand": [true, 4.07, -1.53, -1], "ToiletWest": [false, -1.07, 5.52, 1],
}


func _make_leaves() -> void:
	for leaf: String in LEAVES:
		var entry: Array = LEAVES[leaf]
		var at := _at(entry[2], entry[1], 0.02) if entry[0] else _at(entry[1], entry[2], 0.02)
		_model("Leaf" + leaf, "plank_door", at, (0.0 if entry[0] else -PI / 2.0) + (0.0 if entry[3] > 0 else PI))
	# A do escritório é de papel, como as da sala de receber: corre por fora da vizinha.
	_strip(false, 2.075 * HALF_KEN, -2.98 * HALF_KEN, -2.02 * HALF_KEN, 0.02, DOOR_TOP - 0.01, 0.03, _door_paper, false).name = "LeafStudy"
	for y: float in [-2.96, -2.04]:
		_strip(false, 2.075 * HALF_KEN, y * HALF_KEN - 0.015, y * HALF_KEN + 0.015, 0.02, DOOR_TOP - 0.01, 0.036, _wood, false).name = "LeafStudyEdge"
	_strip(false, 2.075 * HALF_KEN, -2.16 * HALF_KEN - 0.03, -2.16 * HALF_KEN + 0.03, 0.85, 0.93, 0.038, _wood, false).name = "LeafStudyPull"


func _make_garden() -> void:
	_box(Vector3(6.0, GROUND - 0.1, 2.0), Vector3(44.0, 0.2, 44.0), _soil)
	_strip(true, 12.5, -9.0, 21.0, GROUND, 1.35, 0.08, _boards)
	for x: float in [-8.0, 20.0]:
		_strip(false, x, -4.5, 12.5, GROUND, 1.35, 0.08, _boards)
	_model("TreeModel", "tree", Vector3(7.6, GROUND, 8.2), 0.4)
	_solid("Trunk", Vector3(7.6, 0.75, 8.2), Vector3(0.24, 2.4, 0.24))
	_model("TreeBack", "tree", Vector3(1.0, GROUND, 9.6), 2.3)
	_solid("TrunkBack", Vector3(1.0, 0.75, 9.6), Vector3(0.24, 2.4, 0.24))
	_model("GardenModel", "garden", _spot("garden"), 0.0)
	_model("LanternModel", "stone_lantern", _spot("lantern"), 0.0)
	_solid("LanternBase", _spot("lantern", Vector3(0.0, 0.35, 0.0)), Vector3(0.2, 0.7, 0.2))
	# Da varanda ao jardim: duas pedras, e a rampa que ninguém vê.
	_box(_at(5.5, 5.33, -0.32), Vector3(0.84, 0.26, 0.4), _stone, false)
	_box(_at(5.5, 5.8, -0.4), Vector3(0.7, 0.12, 0.4), _stone, false)
	_ramp(_at(5.5, 5.02), _at(5.5, 6.05, GROUND), 0.84)
	# O que prende a casa ao chão e o que se vê por cima do muro: tools/blender/yard.py.
	for piece: String in ["yard_base", "yard_plants", "yard_beyond"]:
		_model(piece.to_pascal_case(), piece, Vector3.ZERO)
	for bush: Array in BUSHES:
		_solid("Bush", Vector3(bush[0], GROUND + 0.5, bush[1]), Vector3(bush[2] * 0.8, 1.0, bush[2] * 0.8))
	# Cercas curtas dos dois lados da casa: do jardim não se chega à frente.
	_strip(true, 4.0, -8.0, -2.5 * HALF_KEN, GROUND, 1.35, 0.08, _boards)
	_strip(true, 2.3, 15.6 * HALF_KEN, 20.0, GROUND, 1.35, 0.08, _boards)


## Do degrau ao portão: chão, pedras, muro de tábuas e a fachada vista de fora.
func _make_front() -> void:
	var door := _spot("front_door")
	var wall := -6.055 * HALF_KEN
	var fence := door.z - 5.8
	# A mesma rua do final e de 2007. O vidro é de changing_house.gd (street_glass).
	_model("StreetModel", "ending_street", _spot("front_door", Vector3(-0.35, 0.0, -6.03)), _yaw("front_door"))
	_strip(false, 6.0, fence - 3.0, wall, GROUND - 0.1, YARD, 28.0, _front_soil).name = "Yard"
	for i in 6:
		var shift := 0.09 * (i % 2) - 0.39
		_box(Vector3(door.x + shift, YARD + 0.015, wall - 0.75 - i * 0.82), Vector3(0.74 - 0.08 * (i % 3), 0.07, 0.56), _stone, false)
	_box(Vector3(door.x, YARD + 0.03, wall - 0.27), Vector3(1.8, 0.1, 0.5), _stone, false)
	# O muro com o portão aberto, de frente para a porta.
	const GATE := [-1.3, 0.6]
	for part: Array in [[-8.0, door.x + GATE[0]], [door.x + GATE[1], 20.0]]:
		_strip(true, fence, part[0], part[1], YARD, 1.2, 0.08, _boards)
		_strip(true, fence, part[0], part[1], 1.2, 1.26, 0.2, _wood, false)
	for x: float in GATE:
		_strip(true, fence, door.x + x - 0.07, door.x + x + 0.07, YARD, 1.75, 0.14, _wood)
	_strip(true, fence, door.x + GATE[0] - 0.3, door.x + GATE[1] + 0.3, 1.75, 1.86, 0.18, _wood, false)
	for x: float in [-8.0, 20.0]:
		_strip(false, x, fence, -4.5, YARD, 1.2, 0.08, _boards)
	# Ripas por fora das janelas, e o pé da parede em volta da casa.
	for window: Array in [[-0.3, 1.5], [8.6, 10.4]]:
		var from: float = window[0] * HALF_KEN
		var to: float = window[1] * HALF_KEN
		for y: float in [0.8, 1.25, 1.72]:
			_strip(true, wall - 0.05, from - 0.05, to + 0.05, y, y + 0.05, 0.06, _wood, false)
		for i in int((to - from) / 0.09) + 1:
			_strip(true, wall - 0.05, from + i * 0.09 - 0.012, from + i * 0.09 + 0.012, 0.8, 1.77, 0.04, _wood, false)
	_strip(true, wall - 0.01, -2.05 * HALF_KEN, 2 * HALF_KEN, YARD, 0.55, 0.05, _boards, false)
	_strip(true, wall - 0.01, 4 * HALF_KEN, BACK_DOOR - 0.36, YARD, 0.55, 0.05, _boards, false)
	_strip(true, wall - 0.01, BACK_DOOR + 0.36, 13.05 * HALF_KEN, YARD, 0.55, 0.05, _boards, false)
	_strip(true, wall - 0.01, BACK_DOOR - 0.36, BACK_DOOR + 0.36, YARD, 0.0, 0.05, _boards, false)
	_model("BackDoorOutside", "back_door", Vector3(BACK_DOOR, 0.0, wall), PI).scale.x = 0.94
	_box(Vector3(BACK_DOOR, YARD + 0.1, wall - 0.27), Vector3(0.8, 0.2, 0.45), _stone, false)
	for side: Array in [[false, -2.0, -6, 0], [false, 13.0, -6, 0], [false, 14.0, 0, 5], [true, 4.9, -1, 14], [false, -2.5, 4, 6.5], [true, 6.5, -2.5, -1], [false, -1.0, 5, 6.5], [false, 15.6, 2, 3], [true, 0.0, -2, -1], [true, 0.0, 13, 14], [true, 4.0, -2.5, -1], [true, 2.0, 14, 15.6], [true, 3.0, 14, 15.6]]:
		_strip(side[0], side[1] * HALF_KEN, side[2] * HALF_KEN, side[3] * HALF_KEN, GROUND, -0.02, 0.08, _boards, false)


## Telhado e forro do beiral. Só o forro faz sombra: é o que a lua encontra primeiro.
func _make_roof() -> void:
	_model("RoofModel", "house_roof", Vector3.ZERO)
	var west := -2 * HALF_KEN - EAVES
	var east := 14 * HALF_KEN + EAVES - 0.2
	var north := -6 * HALF_KEN - EAVES
	var south := 5 * HALF_KEN + EAVES
	for side: Array in [[true, north, -6 * HALF_KEN, west, east], [true, 5 * HALF_KEN, south, west, east], [false, west, -2 * HALF_KEN, -6 * HALF_KEN, 5 * HALF_KEN], [false, 14 * HALF_KEN, east, -6 * HALF_KEN, 5 * HALF_KEN]]:
		_strip(side[0], (side[1] + side[2]) / 2.0, side[3], side[4], 2.425, 2.44, side[2] - side[1], _boards, false).name = "RoofEave"


# --- Móveis, cômodo por cômodo ------------------------------------------------

func _genkan() -> void:
	_model("FrontDoorModel", "front_door", _spot("front_door"), _yaw("front_door"))
	_solid("FrontDoor", _spot("front_door", Vector3(0.0, 1.0, 0.0)), Vector3(1.64, 2.0, 0.08))
	_box(_at(3, -4.85, -0.225), Vector3(1.2, 0.15, 0.34), _stone, false).name = "Step"
	_piece("ShoeCabinet", "shoe_cabinet", _at(2.22, -5.35, GENKAN_FLOOR), PI / 2.0, Vector3(0.95, 0.7, 0.28))
	# Deixados com o bico para a porta; o par menor é o único torto.
	_model("ShoesMan", "shoes_man", _spot("step", Vector3(-0.2, 0.0, 0.0)), PI)
	_model("ShoesWoman", "shoes_woman", _spot("step", Vector3(0.08, 0.0, 0.0)), PI)
	_model("ShoesChild", "shoes_child", _spot("step", Vector3(0.33, 0.0, 0.03)), 0.12)


func _hall() -> void:
	_cupboard(_at(2.32, -0.5), PI / 2.0)
	_model("TelephoneModel", "telephone", _at(2.32, -0.5, 1.0), PI / 2.0)


func _study() -> void:
	_model("Computer", "computer", _spot("computer"), _yaw("computer"))
	_solid("StudyDesk", _spot("computer", Vector3(0.0, 0.36, 0.0)), Vector3(1.3, 0.72, 0.6))
	_model("ShelfModel", "bookshelf", _spot("bookshelf"), _yaw("bookshelf"))
	_solid("Shelf", _spot("bookshelf", Vector3(0.0, 0.95, 0.0)), Vector3(0.4, 1.9, 1.4))
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.02, 0.05, 0.045)
	glow.roughness = 0.9
	glow.emission_enabled = true
	glow.emission = Color(0.25, 0.6, 0.5)
	glow.emission_energy_multiplier = 1.2
	_screen("ComputerScreen", "computer", Vector3(0.0, 0.94, 0.175), Vector2(0.32, 0.25), glow)
	_mark(root, "ComputerSeat", _spot("computer", Vector3(0.0, 1.08, 0.7)), _yaw("computer"))
	_light(root, "ComputerLight", _spot("computer", Vector3(0.0, 1.1, 0.65)), Color(0.16, 0.42, 0.34), 1.1, 4.0)


func _parents() -> void:
	_cupboard(_at(-1.2, -0.32), PI)
	_wardrobe("ParentsWardrobe", "parents_wardrobe")
	_model("ParentsFuton", "futon_folded", _spot("parents_futon"), _yaw("parents_futon"))


func _family() -> void:
	_model("Tv", "tv", _spot("tv"), _yaw("tv"))
	_turned("TvStand", "tv", Vector3(0.0, 0.2, 0.0), Vector3(0.9, 0.4, 0.5))
	_turned("TvBody", "tv", Vector3(0.0, 0.68, -0.02), Vector3(0.68, 0.56, 0.5))
	var noise := ShaderMaterial.new()
	noise.shader = load("res://shaders/tv_static.gdshader")
	var screen := _screen("TvScreen", "tv", Vector3(0.0, 0.7, 0.235), Vector2(0.54, 0.4), noise)
	var hiss := AudioStreamPlayer3D.new()
	hiss.name = "Static"
	hiss.unit_size = 5.0
	hiss.volume_db = -12.0
	screen.add_child(hiss)
	_model("LowTableModel", "low_table", _spot("low_table"), _yaw("low_table"))
	_solid("LowTable", _spot("low_table", Vector3(0.0, 0.2, 0.0)), Vector3(0.9, 0.4, 0.7))
	for spot: Array in [[4.85, -2.4, 0.1], [5.2, -0.86, 3.3]]:
		_model("FamilyCushion", "cushion", _at(spot[0], spot[1]), spot[2])


func _kitchen() -> void:
	_model("CounterModel", "counter", _spot("counter"), _yaw("counter"))
	_solid("Counter", _spot("counter", Vector3(0.0, 0.42, 0.0)), Vector3(2.8, 0.84, 0.55))
	_model("ItemRice", "rice", _spot("counter", Vector3(-0.7, 0.841, 0.08)))
	_model("FridgeModel", "fridge", _spot("fridge"), _yaw("fridge"))
	_solid("Fridge", _spot("fridge", Vector3(0.0, 0.85, 0.0)), Vector3(0.6, 1.7, 0.6))
	# Mais estreito, para caber entre as duas portas.
	_cupboard(_at(7.473, -3.285), PI, 0.84)
	_model("BackDoor", "back_door", Vector3(BACK_DOOR, 0.0, -6 * HALF_KEN + 0.05)).scale.x = 0.94
	_model("Calendar", "calendar", _at(7.5, -3.07, 1.5), PI)


func _sewing() -> void:
	_model("SewMachine", "sewing", _spot("sewing"), _yaw("sewing"))
	_solid("SewTable", _spot("sewing", Vector3(0.0, 0.35, 0.0)), Vector3(1.2, 0.7, 0.6))
	_model("ItemDoll", "empty_doll", _spot("sewing", Vector3(-0.47, 0.701, 0.02)), _yaw("sewing"))
	_model("MannequinModel", "mannequin", _spot("mannequin"), _yaw("mannequin"))
	_solid("MannequinPole", _spot("mannequin", Vector3(0.0, 0.4, 0.0)), Vector3(0.05, 0.8, 0.05))


func _store() -> void:
	_wardrobe("StoreWardrobe", "store_wardrobe")
	for i in 4:
		var spot := _at(12.6 - 0.62 * (i % 2), -5.6 + 0.04 * (i / 2), 0.5 * (i / 2))
		_model("CrateModel%d" % i, "crate" if i in [0, 3] else "carton", spot, [0.0, 0.06, -0.09, 0.05][i])
		_solid("Crate%d" % i, spot + Vector3.UP * 0.25, Vector3(0.5, 0.5, 0.5))


func _bath() -> void:
	_model("Tub", "ofuro_deep", _spot("tub"), _yaw("tub"))
	_turned("TubFront", "tub", Vector3(0.0, 0.25, 0.44), Vector3(1.26, 0.5, 0.08))
	_turned("TubSide", "tub", Vector3(0.59, 0.25, 0.0), Vector3(0.08, 0.5, 0.96))
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.02, 0.03, 0.035)
	water.roughness = 0.05
	_box(_spot("tub", Vector3(0.0, 0.395, 0.0)), Vector3(0.85, 0.02, 1.15), water, false).name = "TubWater"
	_model("Knife", "knife", _spot("tub", Vector3(0.18, 0.504, 0.44)))
	_box(_at(9.4, -2.6, 0.13), Vector3(0.28, 0.26, 0.2), _wood, false)
	_model("WasherModel", "washer", _at(10.45, -0.5), -PI / 2.0)
	_solid("Washer", _at(10.45, -0.5, 0.4), Vector3(0.52, 0.8, 0.52))
	_model("WashtubModel", "washtub", _spot("washtub"), _yaw("washtub"))
	_solid("Washtub", _spot("washtub", Vector3(0.0, 0.11, 0.0)), Vector3(0.5, 0.22, 0.5))
	_hideout("TubSpot", _spot("tub", Vector3(0.03, 0.93, 0.0)), PI / 2.0, _at(8.62, -2.1), _spot("tub", Vector3(0.0, 0.3, 0.1)))


## Quase vazia. Tokonoma com rolo e vaso, e as prateleiras ao lado.
func _guest() -> void:
	_box(_at(-0.5, 3, 0.05), Vector3(0.88, 0.1, 1.8), _wood)
	_box(_at(0, 2, 1.2), Vector3(0.12, 2.4, 0.12), _wood)
	_strip(false, 0.0, 0.0, 4 * HALF_KEN, 1.95, CEILING, 0.08, _plaster, false)
	_strip(false, -0.45 * HALF_KEN, 2 * HALF_KEN - 0.02, 2 * HALF_KEN + 0.02, 0.0, CEILING, 0.8, _plaster)
	_box(_at(-0.93, 3, 1.15), Vector3(0.012, 1.25, 0.42), _door_paper, false).name = "Scroll"
	for height: float in [0.52, 1.78]:
		_box(_at(-0.93, 3, height), Vector3(0.03, 0.03, 0.5), _wood, false)
	var ink := Label3D.new()
	ink.name = "ScrollInk"
	ink.text = "待"
	ink.font_size = 110
	ink.pixel_size = 0.0026
	ink.outline_size = 0
	ink.modulate = Color(0.03, 0.025, 0.02)
	ink.shaded = true
	root.add_child(ink)
	ink.position = _at(-0.92, 3, 1.3)
	ink.rotation.y = PI / 2.0
	_model("Vase", "dry_vase", _at(-0.6, 3.5, 0.1), 0.5)
	var shelves := _holder("Shelves", Vector3(-HALF_KEN + 0.05, 0.0, 0.925), PI / 2.0)
	_model("Model", "alcove_shelves", Vector3.ZERO, 0.0, shelves)
	_solid("Body", Vector3(0.0, 0.225, 0.36), Vector3(1.74, 0.45, 0.72), 1, shelves)
	_model("GuestTableModel", "low_table", _at(2, 2), PI / 2.0)
	_solid("GuestTable", _at(2, 2, 0.2), Vector3(0.7, 0.4, 0.9))
	for x: float in [1.1, 2.9]:
		_model("GuestCushion", "cushion", _at(x, 2), PI / 2.0)
	_model("GuestFuton", "futon_folded", _spot("guest_futon"), _yaw("guest_futon"))


## Virado para o sul.
func _altar() -> void:
	_model("AltarModel", "altar", _spot("altar"), _yaw("altar"))
	_solid("Altar", _spot("altar", Vector3(0.0, 0.6, 0.0)), Vector3(0.9, 1.2, 0.5))
	_model("Cushion", "cushion", _spot("cushion"))


func _kids() -> void:
	_model("KidsDeskModel", "kids_desk", _spot("kids_desk"), _yaw("kids_desk"))
	_solid("KidsDesk", _spot("kids_desk", Vector3(0.0, 0.35, 0.0)), Vector3(1.0, 0.7, 0.5))
	_model("ItemThread", "spool", _spot("kids_desk", Vector3(0.0, 0.701, 0.05)))
	_model("KidsFuton", "futon", _spot("kids_futon"), _yaw("kids_futon"))
	_model("KidsFutonFolded", "futon_folded", _spot("kids_futon"), _yaw("kids_futon")).visible = false
	_model("Drawings", "wall_drawings", _spot("drawings"), _yaw("drawings"))
	_built_in("KidsWardrobe", "kids_wardrobe")
	_built_in("GuestWardrobe", "guest_wardrobe")


func _laundry() -> void:
	_wardrobe("LaundryWardrobe", "laundry_wardrobe")
	_model("BasketModel", "laundry_basket", _at(12.4, 0.36))
	_solid("Basket", _at(12.4, 0.36, 0.15), Vector3(0.44, 0.3, 0.44))
	_model("Clothesline", "clothesline_small", _spot("clothesline"), _yaw("clothesline"))


## Os dois sanitários, com os chinelos só deles, de bico para a porta: não há ninguém.
## Os do leste viram para dentro depois que a casa muda (LostRooms.leave_signs).
func _toilets() -> void:
	_model("Toilet", "squat_toilet", _at(15.0, 2.5), -PI / 2.0)
	_model("ToiletSlippers", "toilet_slippers", _at(14.35, 2.52), -PI / 2.0 + 0.09)
	_model("Toilet", "squat_toilet", _at(-1.7, 6.0), PI)
	_model("ToiletSlippersWest", "toilet_slippers", _at(-1.66, 5.36), PI - 0.07)
	_piece("Washstand", "washstand", _at(-2.2, 4.3), 0.0, Vector3(0.4, 0.8, 0.4))


## Armário de louça baixo, de 1 m de altura.
func _cupboard(at: Vector3, yaw: float, width := 0.9) -> void:
	_piece("Cupboard", "dish_cupboard", at, yaw, Vector3(width, 1.0, 0.4)).get_node("Model").scale.x = width / 0.9


## Móvel encostado na parede, com uma caixa de colisão em volta.
func _piece(name: String, file: String, at: Vector3, yaw: float, size: Vector3) -> Node3D:
	var holder := _holder(name, at, yaw)
	_model("Model", file, Vector3.ZERO, 0.0, holder)
	_solid("Body", Vector3(0.0, size.y / 2.0, 0.0), size, 1, holder)
	return holder


# --- Esconderijos -------------------------------------------------------------

## Por onde ela passa diante de cada um: [de onde vem, para onde vai], em meio ken. Os
## dois pontos ficam fora da vista de quem está dentro, atrás de uma parede ou folha.
const PASSES := {
	"GuestWardrobeSpot": [[5.65, -3.7], [5.65, 0.7]], "KidsWardrobeSpot": [[11.3, 4.67], [11.3, 0.4]],
	"ParentsWardrobeSpot": [[2.8, -1.6], [-1.4, -1.6]], "StoreWardrobeSpot": [[10.0, -4.5], [10.0, -4.5]],
	"LaundryWardrobeSpot": [[11.5, 1.4], [11.5, 1.4]], "TubSpot": [[8.55, -0.22], [8.55, -0.22]],
}


## Armário solto, de ripas, com quem joga dentro.
func _wardrobe(name: String, place: String) -> void:
	var holder := _holder(name, _spot(place), _yaw(place))
	_model("Model", "wardrobe", Vector3.ZERO, 0.0, holder)
	for side: float in [-0.54, 0.54]:
		_solid("Side", Vector3(side, 0.95, 0.0), Vector3(0.04, 1.9, 0.7), 1, holder)
	_solid("Top", Vector3(0.0, 1.92, 0.0), Vector3(1.12, 0.04, 0.7), 1, holder)
	_solid("Front", Vector3(0.0, 0.95, 0.35), Vector3(1.06, 1.9, 0.03), 2, holder)
	_hideout(name + "Spot", _spot(place, Vector3(0.0, 1.02, 0.0)), _yaw(place, PI), _spot(place, Vector3(0.0, 0.0, 1.0)), _spot(place))


## Armário embutido na parede: o lugar é o de quem se esconde, 35 cm atrás da folha.
func _built_in(name: String, place: String) -> void:
	var holder := _holder(name, _spot(place), _yaw(place))
	_solid("Front", Vector3(0.0, 0.9, 0.35), Vector3(HALF_KEN, DOOR_TOP, 0.04), 2, holder)
	_hideout(name + "Spot", _spot(place, Vector3(0.0, 1.02, 0.0)), _yaw(place, PI), _spot(place, Vector3(0.0, 0.0, 1.0)), _spot(place))


## As duas folhas de ripas de um armário embutido. A que fica a [param beside] do lugar
## tem uma tábua atrás: só se vê pela folha de quem se esconde.
func _slats(place: String, beside: float) -> void:
	_model("SlatDoor", "slat_door", _spot(place, Vector3(0.0, 0.01, 0.352)), _yaw(place))
	_model("SlatDoor", "slat_door", _spot(place, Vector3(beside, 0.01, 0.318)), _yaw(place))
	var board := _box(_spot(place, Vector3(beside, 0.9, 0.294)), Vector3(HALF_KEN, DOOR_TOP, 0.012), _boards)
	board.rotation.y = _yaw(place)


func _hideout(name: String, at: Vector3, yaw: float, front: Vector3, seat: Vector3) -> Marker3D:
	var marker := _mark(_hideouts, name, at, yaw)
	var ends: Array = PASSES[name]
	for part: Array in [["Front", front], ["Seat", seat], ["From", _at(ends[0][0], ends[0][1])], ["To", _at(ends[1][0], ends[1][1])]]:
		_mark(marker, part[0], (part[1] - at).rotated(Vector3.UP, -yaw), 0.0)
	return marker


# --- Luz ----------------------------------------------------------------------

func _make_lights() -> void:
	_lights = _group("Lights")
	_lamp_paper.albedo_color = Color(0.5, 0.46, 0.36)
	_lamp_paper.emission_enabled = true
	_lamp_paper.emission = Color(1.0, 0.86, 0.62)
	for lamp: String in LAMPS:
		var spot: Array = LAMPS[lamp]
		var shade := _box(_at(spot[0], spot[1], 2.12), Vector3(0.26, 0.2, 0.26), _lamp_paper, false)
		shade.name = "PaperLamp" if lamp == "Kitchen" else "PaperLamp_" + lamp
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var frame := _model("LampFrame_" + lamp, "lamp_frame", _at(spot[0], spot[1], 2.12))
		# A lâmpada fica logo abaixo: a sombra da armação cobriria a parede.
		root.set_editable_instance(frame, true)
		for mesh: MeshInstance3D in frame.find_children("*", "MeshInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_light(_lights, lamp, _at(spot[0], spot[1], 1.9), LAMP_COLOR, LAMP_ENERGY, spot[2])
	_light(_lights, "Tv", _spot("tv", Vector3(0.0, 0.7, 0.68)), Color(0.6, 0.75, 1.0), 1.5, 5.0)
	_light(_lights, "Altar", _spot("altar", Vector3(0.0, 1.1, 0.57)), Color(1.0, 0.2, 0.1), 0.13, 3.0)
	_light(_lights, "Lantern", _spot("lantern", Vector3(0.0, 0.88, 0.0)), Color(1.0, 0.6, 0.28), 0.9, 7.0)
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.5, 0.62, 0.95)
	moon.light_energy = 0.3
	moon.shadow_enabled = true
	# Um corte só: a casa cabe inteira nele, e quatro custavam quase 1 ms.
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon.shadow_blur = 0.45
	moon.directional_shadow_max_distance = 30.0
	_lights.add_child(moon)
	moon.basis = Basis.looking_at(MOON_WAY)


func _light(parent: Node3D, name: String, at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = name
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = true
	parent.add_child(light)
	light.position = at
	return light


# --- Peças ----------------------------------------------------------------------

func _ground(gravel: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/ground.gdshader")
	material.set_shader_parameter("gravel_width", gravel)
	return material


func _surface(color: Color, roughness: float, kind: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/surface.gdshader")
	material.set_shader_parameter("base_color", color)
	material.set_shader_parameter("base_roughness", roughness)
	material.set_shader_parameter("kind", kind)
	return material


func _holder(name: String, at: Vector3, yaw: float) -> Node3D:
	var holder := Node3D.new()
	holder.name = name
	root.add_child(holder, true)
	holder.position = at
	holder.rotation.y = yaw
	return holder


## Caixa à vista; com colisão, ela fica no filho "Body".
func _box(at: Vector3, size: Vector3, material: Material, is_solid := true, parent: Node3D = root) -> MeshInstance3D:
	var key := size.snappedf(0.0001)
	if not _meshes.has(key):
		_meshes[key] = BoxMesh.new()
		_meshes[key].size = size
	var item := MeshInstance3D.new()
	item.name = "Box"
	item.mesh = _meshes[key]
	item.material_override = material
	parent.add_child(item, true)
	item.position = at
	if is_solid:
		_solid("Body", Vector3.ZERO, size, 1, item)
	return item


func _solid(name: String, at: Vector3, size: Vector3, layer := 1, parent: Node3D = root) -> StaticBody3D:
	var key := size.snappedf(0.0001)
	if not _shapes.has(key):
		_shapes[key] = BoxShape3D.new()
		_shapes[key].size = size
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	shape.shape = _shapes[key]
	var body := StaticBody3D.new()
	body.name = name
	body.collision_layer = layer
	body.add_child(shape)
	parent.add_child(body, true)
	body.position = at
	return body


## Colisão medida a partir de um lugar, com o giro dele.
func _turned(name: String, place: String, offset: Vector3, size: Vector3) -> void:
	_solid(name, _spot(place, offset), size).rotation.y = _yaw(place)


func _model(name: String, file: String, at: Vector3, yaw := 0.0, parent: Node3D = root) -> Node3D:
	var model: Node3D = (load("res://assets/furniture/%s.glb" % file) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	model.name = name
	parent.add_child(model, true)
	model.position = at
	model.rotation.y = yaw
	return model


func _screen(name: String, place: String, offset: Vector3, size: Vector2, material: Material) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var screen := MeshInstance3D.new()
	screen.name = name
	screen.mesh = quad
	screen.material_override = material
	root.add_child(screen)
	screen.position = _spot(place, offset)
	screen.rotation.y = _yaw(place)
	return screen


## O degrau visto é de pedra; quem pisa sobe por uma rampa invisível.
func _ramp(top: Vector3, bottom: Vector3, width: float) -> void:
	var along := bottom - top
	var body := _solid("Ramp", Vector3.ZERO, Vector3(width, 0.1, along.length()))
	body.basis = Basis.looking_at(-along.normalized())
	body.position = (top + bottom) / 2.0 - body.basis.y * 0.05


## As peças daqui até _window recebem medidas da planta, em meio ken.
func _floor(x0: float, x1: float, y0: float, y1: float, material: Material, sound: StepSounds.Floor, height := 0.0) -> void:
	_box(_at((x0 + x1) / 2.0, (y0 + y1) / 2.0, height - 0.1), Vector3((x1 - x0) * HALF_KEN, 0.2, (y1 - y0) * HALF_KEN), material)
	root.floors.append([_area(Rect2(x0, y0, x1 - x0, y1 - y0)), sound])


## Tatames de um cômodo, com o canto noroeste em (x, y). Cada letra é um tatame, de
## dois quadrados; a sozinha é o meio tatame. Quatro cantos nunca se encontram.
func _mats(x: int, y: int, rows: Array) -> void:
	_floor(x, x + rows[0].length(), y, y + rows.size(), _tatami, StepSounds.Floor.TATAMI)
	var areas := {}
	for row in rows.size():
		for column: int in rows[row].length():
			var cell := Rect2(column, row, 1, 1)
			var letter: String = rows[row][column]
			areas[letter] = areas[letter].merge(cell) if letter in areas else cell
	for area: Rect2 in areas.values():
		var is_wide := area.size.x >= area.size.y
		var from := (x + area.position.x if is_wide else y + area.position.y) * HALF_KEN
		var length := (area.size.x if is_wide else area.size.y) * HALF_KEN
		var side := (y + area.position.y if is_wide else x + area.position.x) * HALF_KEN
		# Fita de pano nos lados compridos, e só uma fresta nos curtos.
		for line: float in [side + 0.016, side + HALF_KEN - 0.016]:
			_strip(is_wide, line, from, from + length, 0.0, 0.003, 0.03, _mat_edge, false)
		for end: float in [from, from + length]:
			_strip(not is_wide, end, side, side + HALF_KEN, 0.0, 0.002, 0.005, _mat_edge, false)


func _wall_at(along_x: bool, at: float, from: float, to: float, doors := [], y0 := 0.0, material: Material = null) -> void:
	var scaled := doors.map(func(door: Array) -> Array: return [door[0] * HALF_KEN, door[1] * HALF_KEN])
	_wall(along_x, at * HALF_KEN, from * HALF_KEN, to * HALF_KEN, scaled, y0, material)


func _beam(along_x: bool, at: float, from: float, to: float) -> void:
	_strip(along_x, at * HALF_KEN, from * HALF_KEN, to * HALF_KEN, DOOR_TOP, CEILING, 0.09, _plaster, false)
	_strip(along_x, at * HALF_KEN, from * HALF_KEN, to * HALF_KEN, DOOR_TOP, DOOR_TOP + 0.09, 0.13, _wood, false)
	for edge: float in [from, to]:
		_strip(along_x, at * HALF_KEN, edge * HALF_KEN - 0.055, edge * HALF_KEN + 0.055, 0.0, CEILING, 0.13, _wood, false)


## Divisória de folhas de papel, uma por tatame. As de [param open] correram para trás
## da vizinha; com [param is_gone], todas foram tiradas. [param has_ranma] troca o
## reboco de cima pela bandeira de ripas, por onde passa luz.
func _fusuma(along_x: bool, at: float, from: float, to: float, open: Array, is_gone := false, has_ranma := false) -> void:
	var line := at * HALF_KEN
	var count := roundi(to - from)
	for i in 0 if is_gone else count:
		var center := (from + i + 0.5) * HALF_KEN
		var track := 0.02 if i % 2 == 0 else -0.02
		if i in open:
			var beside := i + 1 if i + 1 < count and i + 1 not in open else i - 1
			center = (from + beside + 0.5) * HALF_KEN
		_strip(along_x, line + track, center - 0.455, center + 0.455, 0.02, DOOR_TOP - 0.01, 0.03, _door_paper)
		for edge: float in [-0.44, 0.44]:
			_strip(along_x, line + track, center + edge - 0.015, center + edge + 0.015, 0.02, DOOR_TOP - 0.01, 0.036, _wood, false)
		var pull := center + (0.34 if i % 2 == 0 else -0.34)
		_strip(along_x, line + track, pull - 0.03, pull + 0.03, 0.85, 0.93, 0.038, _wood, false)
	if not has_ranma:
		_beam(along_x, at, from, to)
		return
	var start := from * HALF_KEN
	var end := to * HALF_KEN
	_strip(along_x, line, start, end, DOOR_TOP, DOOR_TOP + 0.09, 0.13, _wood, false)
	_strip(along_x, line, start, end, 2.28, CEILING, 0.1, _wood, false)
	for i in int((end - start) / 0.07):
		var spot := start + 0.035 + i * 0.07
		_strip(along_x, line, spot - 0.01, spot + 0.01, DOOR_TOP + 0.09, 2.28, 0.03, _wood, false)
	for edge: float in [start, (start + end) / 2.0, end]:
		var foot := DOOR_TOP if edge == (start + end) / 2.0 else 0.0
		_strip(along_x, line, edge - 0.055, edge + 0.055, foot, CEILING, 0.13, _wood, false)


## Painéis de papel para a varanda; as folhas de [param open] estão atrás da vizinha.
func _shoji(along_x: bool, at: float, from: float, to: float, open: Array) -> void:
	for i in roundi(to - from):
		if i not in open:
			_paper_panel(along_x, at * HALF_KEN, (from + i) * HALF_KEN, (from + i + 1) * HALF_KEN, 0.35, DOOR_TOP)
			_strip(along_x, at * HALF_KEN, (from + i) * HALF_KEN, (from + i + 1) * HALF_KEN, 0.0, 0.35, 0.03, _wood)
			var middle := (from + i + 0.5) * HALF_KEN
			_solid("Panel", Vector3(middle, 1.0, at * HALF_KEN), Vector3(HALF_KEN, 1.6, 0.05))
	_beam(along_x, at, from, to)


func _paper_panel(along_x: bool, line: float, start: float, end: float, y0: float, y1: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(end - start, y1 - y0)
	var paper := MeshInstance3D.new()
	paper.name = "ShojiPaper"
	paper.mesh = quad
	paper.material_override = _shoji_paper
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var middle := (start + end) / 2.0
	paper.position = Vector3(middle, (y0 + y1) / 2.0, line) if along_x else Vector3(line, (y0 + y1) / 2.0, middle)
	# O papel dá as costas para a sala: a luz de fora o atravessa.
	paper.rotation.y = PI if along_x else PI / 2.0
	root.add_child(paper, true)
	for k in 4:
		var spot := start + (end - start) * k / 3.0
		var half := 0.02 if k in [0, 3] else 0.006
		_strip(along_x, line, spot - half, spot + half, y0, y1, 0.03, _wood, false)
	var rows := maxi(roundi((y1 - y0) / 0.24), 2)
	for k in rows + 1:
		var y := y0 + (y1 - y0) * k / rows
		var half := 0.018 if k in [0, rows] else 0.006
		_strip(along_x, line, start, end, y - half, y + half, 0.024, _wood, false)


## Vidro do chão ao teto. A folha que começa em [param open] correu para trás da vizinha,
## e por ali se sai.
func _glass(along_x: bool, at: float, from: float, to: float, open := INF) -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.6, 0.75, 0.85, 0.07)
	glass.roughness = 0.05
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var line := at * HALF_KEN
	# [de, até, embaixo, em cima, desvio da linha]
	var panes := [[from, to, 0.0, CEILING, 0.0]]
	var rails := [[from, to]]
	if is_finite(open):
		panes = [[from, open, 0.0, CEILING, 0.0], [open + 1, to, 0.0, CEILING, 0.0], [open, open + 1, 1.85, CEILING, 0.0], [open + 1, open + 2, 0.03, 1.85, -0.05]]
		rails = [[from, open], [open + 1, to]]
		_strip(along_x, line, open * HALF_KEN, (open + 1) * HALF_KEN, 1.82, 1.88, 0.05, _wood, false)
		for edge: float in [open + 1.03, open + 1.97]:
			_strip(along_x, line - 0.05, edge * HALF_KEN - 0.025, edge * HALF_KEN + 0.025, 0.03, 1.85, 0.03, _wood, false)
		for y: float in [0.06, 0.7, 1.8]:
			_strip(along_x, line - 0.05, (open + 1) * HALF_KEN, (open + 2) * HALF_KEN, y - 0.03, y + 0.03, 0.03, _wood, false)
	for entry: Array in panes:
		var pane := _strip(along_x, line + entry[4], entry[0] * HALF_KEN, entry[1] * HALF_KEN, entry[2], entry[3], 0.02, glass)
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Vidro barra o passo, mas não a vista. Ver Doll.SIGHT_MASK.
		(pane.get_node("Body") as StaticBody3D).collision_layer = 2
	for i in roundi(to - from) + 1:
		var spot := (from + i) * HALF_KEN
		_strip(along_x, line, spot - 0.03, spot + 0.03, 0.0, CEILING, 0.06, _wood, false)
	for y: float in [0.03, 0.7, 1.85]:
		for rail: Array in rails:
			_strip(along_x, line, rail[0] * HALF_KEN, rail[1] * HALF_KEN, y - 0.03, y + 0.03, 0.05, _wood, false)


## Janela de papel fechada, encostada por dentro na parede.
func _window(along_x: bool, at: float, from: float, to: float) -> void:
	var middle := (from + to) / 2.0
	for half: Array in [[from, middle], [middle, to]]:
		_paper_panel(along_x, at * HALF_KEN + 0.02, half[0] * HALF_KEN, half[1] * HALF_KEN, 0.85, 1.7)


## Caixa ao longo de uma linha: [param along_x] diz a direção, [param at] a outra
## coordenada, e de [param from] a [param to] o trecho.
func _strip(along_x: bool, at: float, from: float, to: float, y0: float, y1: float, thick: float, material: Material, is_solid := true) -> MeshInstance3D:
	if to - from < 0.01:
		return null
	var middle := (from + to) / 2.0
	var y := (y0 + y1) / 2.0
	var center := Vector3(middle, y, at) if along_x else Vector3(at, y, middle)
	var size := Vector3(to - from, y1 - y0, thick) if along_x else Vector3(thick, y1 - y0, to - from)
	return _box(center, size, material, is_solid)


## Parede com vãos [de, até], em ordem crescente depois de ordenados aqui.
func _wall(along_x: bool, at: float, from: float, to: float, doors: Array, y0 := 0.0, material: Material = null) -> void:
	var skin: Material = material if material != null else _plaster
	doors = doors.duplicate()
	doors.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var start := from
	for door: Array in doors:
		_strip(along_x, at, start, door[0], y0, CEILING, 0.1, skin)
		_strip(along_x, at, door[0], door[1], DOOR_TOP, CEILING, 0.1, skin)
		for edge: float in [door[0], door[1]]:
			_strip(along_x, at, edge - 0.03, edge + 0.03, y0, DOOR_TOP, 0.13, _wood, false)
		start = door[1]
	_strip(along_x, at, start, to, y0, CEILING, 0.1, skin)
	# Trave na altura das portas e rodapé, só no reboco. O chão da porta fica livre.
	if skin == _plaster:
		_strip(along_x, at, from, to, DOOR_TOP, DOOR_TOP + 0.09, 0.13, _wood, false)
	for edge: float in [from, to]:
		_strip(along_x, at, edge - 0.055, edge + 0.055, y0, CEILING, 0.13, _wood, false)
