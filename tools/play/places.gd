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
	await _check_hideouts(body)
	await _check_her_ways()
	await _walk_everywhere()


## Em cada esconderijo: alcança-se do cômodo dele e não do vizinho, e de dentro ela
## aparece diante das ripas e some nas duas pontas do caminho. Da banheira, ela para mais
## longe do que o braço de quem joga alcança.
func _check_hideouts(body: Shape3D) -> void:
	var player := game.player
	var round_part := game.make_part("res://scripts/rounds/round_1.gd") as Round
	player.set_physics_process(false)
	for spot: Marker3D in game.hideouts.get_children():
		var front: Vector3 = spot.get_node("Front").global_position
		for i in 12:
			var here := spot.global_position + Vector3(1.2, 0.0, 0.0).rotated(Vector3.UP, i * TAU / 12.0)
			here.y = 0.0
			player.place_at(here, 0.0)
			player.rotation.y = atan2(here.x - spot.global_position.x, here.z - spot.global_position.z)
			var room := game.house.room_at(here)
			if room != "" and room != game.house.room_at(front) and _hit_between(here, here, body).is_empty():
				check(game.hideout_in_reach() != spot, "%s está ao alcance de quem está em %s" % [spot.name, room])
		player.place_at(front, spot.global_rotation.y + PI)
		check(game.hideout_in_reach() == spot or spot.name == "TubSpot", "%s não está ao alcance de quem está na frente" % spot.name)
		game.hide_in(spot)
		await tree.physics_frame
		game.doll.appear(front, Round.AT_SLATS)
		check(game.doll.is_seen(), "%s: de dentro não se vê quem para na frente" % spot.name)
		for end in round_part.sides_of(front, spot):
			game.doll.appear(end, Round.AT_SLATS)
			check(not game.doll.is_seen(), "%s: ela aparece e some à vista, em %s" % [spot.name, _plan(end)])
		game.doll.vanish()
		game.leave_hideout()
		check(player.global_position.is_equal_approx(front), "%s: quem sai volta para onde estava" % spot.name)
	player.set_physics_process(true)
	game.drop_part(round_part)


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


## Quem joga chega a todo cômodo, a todo esconderijo, onde se usa cada ponto e ao jardim,
## de onde só se volta pela varanda.
func _walk_everywhere() -> void:
	var goals: Array[Vector3] = []
	for room: Array in game.house.rooms:
		goals.append(game.house.at(room[1]))
	for spot in game.hideouts.get_children():
		goals.append(spot.get_node("Front").global_position)
	for id: String in NEAR:
		goals.append(near(id))
	goals.append_array([game.house.at("lantern", Vector3(-0.8, 0.0, 0.1)), game.house.at("garden", Vector3(2.2, 0.0, 0.0)), game.house.at("altar_room")] as Array[Vector3])
	for goal in goals:
		if not await route(goal):
			check(false, "o robô não chegou a " + _plan(goal))
			game.player.place_at(goal, 0.0)


## Longe da vista, ela também anda por portas: nenhum passo da caça nem da busca
## atravessa parede.
func _check_her_ways() -> void:
	var hunt := game.make_part("res://scripts/rounds/round_2.gd") as Hunt
	hunt.begin()
	var search := hunt.game.make_part("res://scripts/rounds/search.gd") as Search
	search.radar = hunt.radar
	search.water = hunt.water
	for room: String in ["study", "kids_room", "store", "guest_room"]:
		game.player.place_at(game.house.at(room), 0.0)
		await _watch(hunt.stay_far.bind(8.0), hunt.radar, "stay_far com o jogador em " + room)
		await _watch(hunt._walk.bind(hunt._arrival(hunt.haunt), 4.0), hunt.radar, "a vinda até " + hunt.haunt.name)
		await _watch(hunt._driven_off, hunt.radar, "a fuga do sal")
		await _watch(search._go_hide, hunt.radar, "a troca de esconderijo")
		await _watch(search._run_from.bind(search._front(search.place), 7), hunt.radar, "a corrida")
	hunt._told_old_place = true
	game.drop_part(search)
	game.drop_part(hunt)
	game.say("")
	game.clear_thought()


## Joga [param action] e confere cada passo que ela dá, pela TV.
func _watch(action: Callable, radar: Radar, what: String) -> void:
	var state := {"done": false}
	var run := func() -> void:
		await action.call()
		state.done = true
	run.call()
	var last := radar.source
	while not state.done:
		await tree.process_frame
		var now := radar.source
		# De um salto a outro ela já não está ali: só o que é andado conta.
		if last.is_finite() and now.is_finite() and last.distance_to(now) < 1.0:
			var query := PhysicsRayQueryParameters3D.create(last + Vector3.UP * 1.1, now + Vector3.UP * 1.1, 1, [game.player.get_rid()])
			var hit := game.get_world_3d().direct_space_state.intersect_ray(query)
			if last.distance_to(now) > 0.001 and not hit.is_empty():
				check(false, "%s atravessa %s em %s" % [what, game.house.get_path_to(hit.collider), _plan(now)])
				return
		last = now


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
