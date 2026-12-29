## Os lugares da casa: todo nome que os scripts pedem existe, e os caminhos dela não
## saem da casa. É o primeiro teste a rodar depois de mexer na planta.
extends "res://tools/play/bot.gd"

const BRANCHES := {"casa": {}}


func play() -> void:
	var house := game.house
	var places := house.get_node("Places")
	for name in _asked_for():
		check(places.has_node(name), "os scripts pedem um lugar que não existe: " + name)
	for spot: Marker3D in places.get_children():
		check(house.bounds.grow(1.0).has_point(Vector2(spot.position.x, spot.position.z)), "lugar fora da casa: " + spot.name)
	for from: Marker3D in places.get_children():
		for to: Marker3D in places.get_children():
			var path := house.way(from.position, to.position)
			check(path[0] == from.position and path[-1] == to.position, "caminho de %s a %s" % [from.name, to.name])
			for i in range(2, path.size() - 1):
				check(house.on_way(path[i]).distance_to(path[i]) < 0.01, "fora do caminho entre %s e %s" % [from.name, to.name])
	await _check_new_house()
	var steps := house.steps_between(house.at("kitchen"), house.at("parents_room"), 6)
	check(steps.size() == 6 and steps[-1].is_equal_approx(house.at("parents_room")), "os passos chegam ao fim")


## Na casa japonesa: os nomes são os da antiga, todo lugar alcança os caminhos sem
## atravessar parede, e o corpo dela passa em todos eles.
func _check_new_house() -> void:
	var house := game.house
	if house.rooms.is_empty():
		return
	var old: Node = (load("res://scenes/house.tscn") as PackedScene).instantiate()
	for spot in old.get_node("Places").get_children():
		check(house.has_node("Places/" + spot.name), "a casa nova não tem o lugar " + spot.name)
	for item in old.get_children():
		check(house.has_node(String(item.name)) or DROPPED.any(func(start: String) -> bool: return item.name.begins_with(start)), "a casa nova não tem o nó " + item.name)
	old.free()
	await tree.physics_frame
	var body := CapsuleShape3D.new()
	body.radius = 0.24
	body.height = 1.4
	for i in range(0, house.way_links.size(), 2):
		var from := house.way_points[house.way_links[i]]
		var to := house.way_points[house.way_links[i + 1]]
		var hit := _hit_between(from, to, body)
		check(hit.is_empty(), "o caminho de %s a %s bate em %s" % [_plan(from), _plan(to), hit])
	for room: Array in house.rooms:
		var spot: Node3D = house.get_node("Places/" + room[1])
		check(house.room_at(spot.position) == room[1], "o meio de %s está em %s" % [room[1], house.room_at(spot.position)])
		var hit := _hit_between(spot.position, house.on_way(spot.position), body)
		check(hit.is_empty(), "de %s ao caminho bate em %s" % [room[1], hit])
	_check_tub()


## Boiando no ofurô, o boneco aparece para quem chega perto: a borda não o esconde.
func _check_tub() -> void:
	var camera := game.player.camera
	var before := camera.global_transform
	game.doll.appear(game.house.at("tub_water") + game.house.at("tub", Vector3(0.0, 0.025, -0.12)) - game.house.at("tub"), 0.6)
	game.doll.rotation = Vector3(-PI / 2.0, game.house.facing("tub", PI), 0.0)
	for away: float in [0.95, 1.4]:
		camera.global_position = game.house.at("tub", Vector3(0.0, 1.45, away))
		camera.look_at(game.house.at("tub_water"))
		check(game.doll.is_seen(), "a borda do ofurô esconde o boneco de quem está a %.2f m" % away)
	game.doll.vanish()
	camera.global_transform = before


## O que a casa nova tem de outro jeito: paredes, vigas, vidros e o anel.
const DROPPED: Array[String] = [
	"Floor", "Engawa", "Bath", "Kitchen", "Laundry", "Store", "Garden", "Ceil", "Out", "Line", "Split", "Shoji",
	"Glass", "Beam", "Frame", "Rafter", "PaperLamp", "LampFrame",
]


## Em que o corpo bate entre dois pontos, ou "".
func _hit_between(from: Vector3, to: Vector3, body: Shape3D) -> String:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = 3
	query.exclude = [game.player.get_rid()]
	var count := maxi(ceili(from.distance_to(to) / 0.1), 1)
	for i in count + 1:
		var spot := from.lerp(to, float(i) / count)
		query.transform.origin = Vector3(spot.x, 0.85, spot.z)
		for hit in game.get_world_3d().direct_space_state.intersect_shape(query, 1):
			var item: Node = hit.collider
			return "%s em %s" % [game.house.get_path_to(item), _plan(spot)]
	return ""


## O ponto na medida da planta, em meio ken.
func _plan(at: Vector3) -> String:
	return "(%.2f, %.2f)" % [at.x / 0.91, at.z / 0.91]


## Os nomes pedidos com at("...") e facing("...") em scripts/.
func _asked_for() -> Array[String]:
	var names: Array[String] = []
	var asks := RegEx.create_from_string("\\b(?:at|facing)\\(\"(\\w+)\"")
	var folders: Array[String] = ["res://scripts"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for inner in DirAccess.get_directories_at(folder):
			folders.append(folder.path_join(inner))
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".gd"):
				for found in asks.search_all(FileAccess.get_file_as_string(folder.path_join(file))):
					if found.get_string(1) not in names:
						names.append(found.get_string(1))
	return names
