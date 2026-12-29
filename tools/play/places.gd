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
	var steps := house.steps_between(house.at("kitchen"), house.at("parents_room"), 6)
	check(steps.size() == 6 and steps[-1].is_equal_approx(house.at("parents_room")), "os passos chegam ao fim")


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
