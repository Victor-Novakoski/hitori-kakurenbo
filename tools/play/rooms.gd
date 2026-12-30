## Os cômodos que trocam de lugar, sem o resto do capítulo: o sorteio, cada cômodo avulso
## fechado por todos os lados, e passagens inteiras, com idas e voltas.
extends "res://tools/play/bot.gd"

const BRANCHES := {
	"sorteio": {"draws": 500},
	"fechados": {"sealed": true},
	"da_sala": {"from": "tv_room", "seed": 2},
	"das_criancas": {"from": "kids_room", "seed": 3},
	"dos_pais": {"from": "parents_room", "seed": 4},
	"da_entrada": {"from": "hall", "seed": 5, "swapped": true},
	"do_escritorio": {"from": "study", "seed": 6},
	"da_cozinha": {"from": "kitchen", "seed": 7},
}


func play() -> void:
	if plan.has("draws"):
		_draws()
	elif plan.has("sealed"):
		await _sealed()
	else:
		# Com --seed= diferente, outra passagem.
		seed(plan.seed + randi() % 100000)
		await _pass_through()


func _draws() -> void:
	var rooms := game.house.loose_rooms
	var ways := {}
	for i in int(plan.draws):
		var start: String = rooms.keys()[i % rooms.size()]
		if start == ShuffledRooms.BATH:
			continue
		var order := ShuffledRooms.draw(start, rooms)
		check(order.size() == 9 and order[0] == start and order[-1] == ShuffledRooms.BATH, "começo e fim: %s" % [order])
		for room in order:
			check(order.count(room) == 1, "repetido: %s" % [order])
		check(order[6] in ShuffledRooms.WIDE and rooms[order[3]][1].size() > 1 and rooms[order[7]][1].size() > 1, "o que cada um pede: %s" % [order])
		ways[",".join(order)] = true
	check(ways.size() > 400, "poucas passagens diferentes: %d" % ways.size())


## De dentro de cada cômodo, com as portas fechadas, nenhum olhar escapa. E de cada porta
## se chega a todas as outras.
func _sealed() -> void:
	var rooms := ShuffledRooms.new()
	rooms.game = game
	game.add_child(rooms)
	for name: String in game.house.loose_rooms:
		for number: int in [1, 4]:
			var room := rooms._make_room(name, number)
			room.node.position = ShuffledRooms.WAITING
			for i in 2:
				await tree.physics_frame
			var middle := rooms.inside(room.doors[0], 0.5)
			var space := game.get_world_3d().direct_space_state
			var reach := room.area.size.length() + 0.5
			for i in 600:
				var from := room.node.transform * (middle + Vector3.UP * (0.3 + 1.4 * randf()))
				var way := Vector3(randfn(0.0, 1.0), randfn(0.0, 0.5), randfn(0.0, 1.0)).normalized()
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * reach))
				# O forro não barra raio: quem olha para cima só o vê.
				if hit.is_empty() and from.y + way.y * reach > ShuffledRooms.WAITING.y + ShuffledRooms.CEILING:
					continue
				check(not hit.is_empty(), "%s tem uma fresta para %s" % [name, way])
				if hit.is_empty():
					break
			for door in room.doors:
				check(rooms.fits(room, rooms.inside(door, 0.45), 0.24, 1.5), "%s: móvel na frente de uma porta em %s" % [name, door.frame.origin])
				# Com a largura de quem joga. O caminho que não chega para longe do fim.
				var end := rooms.inside(door, 0.5)
				var path := rooms.path_in(room, middle, end, 0.25)
				check(path[-2].distance_to(end) < 1.2 or door == room.doors[0], "%s: sem caminho entre as portas" % name)
			check(rooms.far_spot(room).distance_to(rooms.inside(room.entry)) > 0.8, "%s: sem lugar para ele parar" % name)
			if name in ShuffledRooms.WIDE:
				for door in room.doors:
					room.entry = door
					var away := rooms.far_spot(room).distance_to(door.frame.origin)
					check(away > 2.5, "%s: perto demais da porta para ele: %.1f m" % [name, away])
			room.node.free()
	rooms.queue_free()


func _pass_through() -> void:
	game.flags.merge({"your_name": "Bia", "doll_name": "Momo", "swapped": plan.get("swapped", false)}, true)
	game.give_phone()
	game.player.place_at(game.house.at(plan.from, Vector3.UP * 0.02), 0.0)
	var part := game.make_part("res://scripts/rounds/lost_rooms.gd")
	var state := {"done": false}
	var run := func() -> void:
		await part.play()
		state.done = true
	run.call()
	# Quem fica parado também acaba lá, depois do respiro.
	await until(func() -> bool: return game.step == "labirinto", LostRooms.RELIEF_LIMIT + 2.0, "o respiro acabar")
	await through_rooms()
	await until(func() -> bool: return state.done, 5.0, "o trecho acabar")
	check(game.doll._arm_left.visible == game.flags.swapped, "o braço só fica para quem se escondeu")
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index(Game.WORLD_BUS)), "o som volta")
	game.drop_part(part)
	await secs(0.3)
	check(not game.house.to_house.is_valid() and game.house.props_parent == null, "a casa montada responde de novo")
	await route(game.house.at("tv_room"))
