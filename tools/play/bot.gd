## O robô que joga: anda, mira, conversa, confere e fotografa. Cada arquivo de
## capítulo desta pasta estende este e joga o seu capítulo em play(). Quem abre a
## cena e escolhe os ramos é tools/play/run.gd.
extends RefCounted

## Onde parar para usar um ponto: [lugar da casa, desvio]. Quem não está aqui é achado por
## _stand_near(). Ver near().
const NEAR := {
	"pc": ["computer", Vector3(0, 0, 1.05)], "boneco": ["sewing", Vector3(-0.5, 0, 0.75)], "costura": ["sewing", Vector3(-0.1, 0, 0.75)],
	"arroz": ["counter", Vector3(-0.7, 0, 0.78)], "linha": ["kids_desk", Vector3(0, 0, 0.75)], "banheira": ["tub", Vector3(0.18, 0, 1.03)],
	"furar": ["tub", Vector3(0.18, 0, 1.03)], "tv": ["tv", Vector3(-0.57, 0, 0.86)], "porta": ["front_door", Vector3(0, 0, 1.17)],
	"relogio": ["wall_clock", Vector3(0, 0, 0.885)],
}

var tree: SceneTree
var game: Game
## O que este ramo faz; cada capítulo diz quais chaves lê.
var plan := {}
var failures: Array[String] = []
## Pasta das fotos, ou "" para não fotografar.
var shots := ""
## Com --measure, aquece a placa antes de medir: de foto em foto ela volta a economizar
## energia, e a primeira medida sai uns 20% maior que a de quem joga.
var measures := false
var shot_count := 0


## Joga o capítulo até o fim, segundo plan. Cada capítulo escreve a sua.
func play() -> void:
	pass


## Anota uma falha quando [param ok] é falso.
func check(ok: bool, what: String) -> void:
	if not ok:
		var where := "capítulo %d, passo %s" % [game.chapter, game.step] if is_instance_valid(game) else "fora do jogo"
		failures.append("%s  (%s)" % [what, where])


## Conta daqui em diante quantas vezes [param sound] toca num ponto da casa: [vezes].
func count_plays(sound: AudioStream) -> Array[int]:
	var count: Array[int] = [0]
	game.child_entered_tree.connect(func(node: Node) -> void:
		if node is AudioStreamPlayer3D and node.stream == sound:
			count[0] += 1)
	return count


func secs(seconds: float) -> void:
	await tree.create_timer(seconds, true, true).timeout


## Espera [param done] ficar verdadeiro; passar do limite é falha.
func until(done: Callable, limit: float, what: String) -> void:
	var time := 0.0
	while not done.call():
		if time >= limit:
			check(false, "não aconteceu: " + what)
			return
		await secs(0.1)
		time += 0.1


func key(code: int, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)


## Aperta e solta. Para segurar, [param held] em segundos.
func tap(code: int, held := 0.07) -> void:
	key(code, true)
	await secs(held)
	key(code, false)
	await secs(0.05)


func shot(name: String) -> void:
	if shots.is_empty():
		return
	# A casa só é desenhada para a foto; neblina e brilho levam alguns quadros.
	tree.root.disable_3d = false
	# A janela pode ter qualquer tamanho: desenha e mede como se fosse 1920x1080.
	tree.root.scaling_3d_scale = clampf(1080.0 / tree.root.size.y, 0.25, 2.0)
	var view := tree.root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var costs: Array[float] = []
	# Os primeiros quadros ainda montam sombras e materiais.
	var warm := 60 if measures else 6
	# Quase parado, mas não parado: a cena não perde o tempo, e as sombras continuam mudando.
	if measures:
		Engine.time_scale = 0.05
	for i in warm + (40 if measures else 6):
		await RenderingServer.frame_post_draw
		if i >= warm:
			costs.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
	costs.sort()
	Engine.time_scale = 1.0
	print("quadro %5.1f ms  %02d_%s" % [costs[costs.size() / 2], shot_count, name])
	tree.root.get_texture().get_image().save_png("%s/%02d_%s.png" % [shots, shot_count, name])
	tree.root.disable_3d = true
	shot_count += 1


## Anda em linha reta até [param target].
func walk(target: Vector3, stop := 0.2, limit := 14.0) -> bool:
	var time := 0.0
	var last := game.player.global_position
	var until_look := 0.4
	var sideways := KEY_D
	var arrived := false
	key(KEY_W, true)
	while time < limit and not arrived:
		var offset := target - game.player.global_position
		offset.y = 0.0
		arrived = offset.length() < stop
		if game.player.can_look:
			game.player.rotation.y = atan2(-offset.x, -offset.z)
		if not Input.is_action_pressed("move_forward"):
			key(KEY_W, true)
		await tree.physics_frame
		time += Engine.time_scale / 60.0
		until_look -= Engine.time_scale / 60.0
		if until_look > 0.0:
			continue
		# Esbarrou num batente: um passo para o lado, como qualquer pessoa.
		key(sideways, false)
		if game.player.global_position.distance_to(last) < 0.05:
			sideways = KEY_A if sideways == KEY_D else KEY_D
			key(sideways, true)
		last = game.player.global_position
		until_look = 0.4
	key(KEY_W, false)
	key(KEY_A, false)
	key(KEY_D, false)
	return arrived


## Atravessa os cômodos que trocam, de porta em porta, até a casa voltar. Às vezes volta
## pela mesma porta. Ver scripts/rounds/lost_rooms.gd.
func through_rooms(photos := true) -> void:
	var part: LostRooms
	for child in game.get_children():
		for inner in [child] + child.get_children():
			if inner is LostRooms and not inner.is_queued_for_deletion():
				part = inner
	await until(func() -> bool: return part.rooms != null and part.rooms.current != null and not game._spots.is_empty() and game.room_light > 0.0, 5.0, "a casa mudar")
	if part.rooms == null:
		return
	var rooms := part.rooms
	var seen: Array[String] = [rooms.current.name]
	check(not game.house.visible and game.house.changed, "só o cômodo avulso está à vista")
	var laughs := count_plays(LaughSounds.behind_door())
	await secs(0.3)
	if photos:
		await shot("fechado")
	while game.step == "labirinto" and rooms.count < ShuffledRooms.LAST:
		await until(func() -> bool: return not rooms._is_moving and rooms._spots_of != null, 8.0, "as portas responderem")
		var here := rooms._room_of_player()
		if here.number == 4 and not rooms.closed_doors(here).is_empty():
			await until(func() -> bool: return part.has_laughed, 4.0, "a risada atrás da porta")
		check(here.node.get_children().all(func(item: Node) -> bool: return not item.name.begins_with("Yard") and not item.name.begins_with("Street")), "o quintal não entra em %s" % here.name)
		var doors := here.doors.filter(func(door: ShuffledRooms.Door) -> bool: return door != rooms.way and not (rooms.beyond == here and door == here.entry))
		if doors.is_empty():
			# Só há a porta por onde ele entrou: basta dar as costas, e ela se fecha.
			game.player.rotation.y += 0.5
			await walk_in(rooms, game.house.at(here.name) if here.name != "hall" else rooms.inside(here.entry, 1.3))
			var way_out := here.to_world(here.entry)
			await aim(game.player.global_position - way_out.basis.z * 2.0 + Vector3.UP)
			await until(func() -> bool: return rooms.beyond == null, 5.0, "a porta se fechar sozinha")
			continue
		var door: ShuffledRooms.Door = doors.pick_random()
		if rooms.beyond == null and here.entry in doors and randf() < 0.3:
			door = here.entry
		if not await walk_in(rooms, rooms.inside(door, 0.6)):
			check(false, "não chega à porta em %s, cômodo %d: parou em %s, a porta em %s" % [here.name, here.number, here.node.transform.affine_inverse() * game.player.global_position, door.frame.origin])
			return
		await aim(here.to_world(door) * Vector3(0.0, 1.05, 0.0))
		# A de trás pode estar se fechando agora.
		await until(func() -> bool: return not rooms._is_moving and rooms._spots_of == here, 3.0, "a porta responder")
		var spot := game.spot_in_reach()
		check(spot.get("label", "") == "Abrir", "a porta não responde em %s: %s" % [here.name, spot])
		var before := rooms.count
		await tap(KEY_E)
		await until(func() -> bool: return rooms.count > before and not rooms._is_moving, 6.0, "a porta abrir")
		if rooms.count == before:
			return
		var next := rooms.beyond
		check(next.name not in seen, "cômodo repetido: %s em %s" % [next.name, seen])
		seen.append(next.name)
		await secs(0.2)
		if photos:
			await shot("porta%d_%s" % [rooms.count, next.name])
		if rooms.count == 6 and not game.flags.swapped:
			check(game.doll.is_seen(), "ele está à vista pela porta aberta de %s: ele em %s, a porta em %s, quem joga em %s" % [next.name, next.node.transform.affine_inverse() * game.doll.global_position, next.entry.frame.origin, next.node.transform.affine_inverse() * game.player.global_position])
		if rooms.count == 6:
			check(game.doll.visible != game.flags.swapped, "o boneco espera no sexto cômodo")
		if not await walk(here.to_world(door) * Vector3(0.0, 0.0, 0.75), 0.15, 5.0):
			check(false, "não passa de %s a %s: parou em %s" % [here.name, next.name, next.node.transform.affine_inverse() * game.player.global_position])
			return
		check(rooms._room_of_player() == next, "entrou no cômodo que se via")
		await secs(0.4)
		if photos:
			await aim(next.node.transform * Vector3(next.area.get_center().x, 0.7, next.area.get_center().y))
			await shot("dentro%d_%s" % [rooms.count, next.name])
	if rooms.count >= ShuffledRooms.LAST:
		await walk_in(rooms, game.house.at("tub", Vector3(-0.2, 0.0, 1.35)))
		# Quem volta à porta por onde entrou não acha outro banho.
		await aim(rooms._room_of_player().node.transform * game.house.at("tub", Vector3(0.0, 0.4, 0.0)))
		await until(func() -> bool: return rooms.beyond == null and not game.find_spot("porta_0").is_empty(), 8.0, "a porta do banho se fechar")
		if not game.find_spot("porta_0").is_empty():
			game.find_spot("porta_0").action.call()
			await secs(0.3)
		check(rooms.beyond == null and rooms.count == ShuffledRooms.LAST, "a porta do banho dá noutro banho")
		await aim(rooms._room_of_player().node.transform * game.house.at("tub", Vector3(0.0, 0.4, 0.0)))
		if photos:
			await secs(0.5)
			await shot("banho")
	await until(func() -> bool: return not is_instance_valid(rooms) or rooms.is_queued_for_deletion() or game.house.visible, 25.0, "a casa voltar")
	check(game.house.visible and not game.house.changed, "a casa voltou")
	check(laughs[0] == 1, "uma risada só no labirinto: %d" % laughs[0])
	check(game.house.room_at(game.player.global_position) == "bath", "quem joga continua no banho")
	await secs(1.2)


## Anda dentro do cômodo avulso até um ponto nas medidas da casa.
func walk_in(rooms: ShuffledRooms, target: Vector3) -> bool:
	var room := rooms._room_of_player()
	var here := room.node.transform.affine_inverse() * game.player.global_position
	for point in rooms.path_in(room, here, target, 0.23):
		if not await walk(room.node.transform * point, 0.2, 6.0):
			return false
	return true


## Onde parar para usar o ponto [param id], que está em NEAR.
func near(id: String) -> Vector3:
	return game.house.at(NEAR[id][0], NEAR[id][1])


## Anda pelos caminhos dela, de porta em porta, desviando de paredes e móveis.
func route(target: Vector3, stop := 0.25) -> bool:
	var points: Array[Vector3] = []
	points.assign(game.house.way_points)
	# Ao pé das pedras, por onde se sai para o jardim, e o meio dele.
	points.append_array([game.house.at("veranda", Vector3(0.0, 0.0, -1.65)), game.house.at("garden")] as Array[Vector3])
	points.append(game.player.global_position)
	points.append(target)
	var graph := AStar3D.new()
	for i in points.size():
		graph.add_point(i, Vector3(points[i].x, 0.0, points[i].z))
	for i in points.size():
		for j in i:
			if _is_clear(points[i], points[j]):
				graph.connect_points(i, j)
	var path := graph.get_point_path(points.size() - 2, points.size() - 1)
	if path.is_empty():
		check(false, "sem caminho de %s para %s" % [game.player.global_position, target])
		return false
	for i in path.size():
		if not await walk(path[i], stop if i == path.size() - 1 else 0.15):
			# Uma cena que começa no meio do caminho segura o jogador: não é travar.
			check(game.busy, "travou em %s indo a %s" % [game.player.global_position, path[i]])
			return false
	return true


func aim(target: Vector3) -> void:
	var offset := target - game.player.camera.global_position
	game.player.rotation.y = atan2(-offset.x, -offset.z)
	game.player.camera.rotation.x = atan2(offset.y, Vector2(offset.x, offset.z).length())
	await secs(0.1)


## Vai até o ponto, mira e aperta [E], segurando por [param held].
func use(id: String, held := 0.07) -> void:
	await until(func() -> bool: return not game.find_spot(id).is_empty(), 10.0, "ponto " + id)
	var spot := game.find_spot(id)
	if spot.is_empty() or not await route(near(id) if id in NEAR else _stand_near(spot.at)):
		return
	await aim(spot.at)
	check(game.spot_in_reach().get("id", "nada") == id, "mirou %s e achou %s" % [id, game.spot_in_reach().get("id", "nada")])
	await tap(KEY_E, held)


## Responde ao terminal até [param done]. Lê do plano: name, doll, choice (0 ou
## 1) e look_back.
func talk(done: Callable) -> void:
	var terminal := game.terminal
	var time := 0.0
	while not done.call():
		if time >= 90.0:
			check(false, "a conversa parou")
			return
		await secs(0.1)
		time += 0.1
		if not terminal.visible:
			continue
		if terminal._input_line.visible:
			if terminal._forced != "":
				for i in 3:
					await tap(KEY_K)
			else:
				terminal._input_line.text = plan.get("name", "Bia") if game.flags.your_name == "" else plan.get("doll", "Momo")
				await secs(0.3)
				await shot("digitando")
				terminal._input_line.text_submitted.emit(terminal._input_line.text)
		elif terminal._choices.get_child_count() > 1:
			await secs(0.2)
			await tap(KEY_1 + int(plan.get("choice", 0)))
			await secs(0.3)
		if plan.get("look_back", false) and not terminal._lines.is_empty() and "não olha para trás" in terminal._lines[-1]:
			await shot("nao_olha")
			await tap(KEY_TAB)
			await secs(0.5)
			await shot("olhou")
			await secs(1.6)
			await shot("eu_pedi")


## Se alguma linha do terminal contém [param text].
func was_told(text: String) -> bool:
	return game.terminal._lines.any(func(line: String) -> bool: return text in line)


## A casa não pode ficar preta, e [F] tem de ligar a lanterna.
func check_light(where: String) -> void:
	await secs(0.6)
	game.phone.visible = true
	await secs(0.1)
	check(game.room_light > 0.0 and game.phone.light_energy > 0.0, "escuro demais: " + where)
	game.phone.visible = false
	await tap(KEY_F)
	await secs(0.1)
	check(game.phone.visible, "F não ligou a lanterna: " + where)


func _is_clear(from: Vector3, to: Vector3) -> bool:
	# Há degrau e tina baixos.
	for height: float in [0.3, 0.08]:
		if not _is_clear_at(from, to, height):
			return false
	return true


func _is_clear_at(from: Vector3, to: Vector3, height: float) -> bool:
	from.y = height
	to.y = height
	if from.distance_to(to) < 0.05:
		return true
	var side := (to - from).normalized().cross(Vector3.UP) * 0.25
	var space := game.get_world_3d().direct_space_state
	for offset: Vector3 in [side, -side]:
		var query := PhysicsRayQueryParameters3D.create(from + offset, to + offset, 3, [game.player.get_rid()])
		if not space.intersect_ray(query).is_empty():
			return false
	return true


## Um lugar no chão, a um passo de [param at], onde cabe o jogador.
func _stand_near(at: Vector3) -> Vector3:
	var body := CapsuleShape3D.new()
	body.radius = 0.26
	body.height = 1.5
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = 3
	query.exclude = [game.player.get_rid()]
	for distance: float in [0.7, 0.9, 1.1, 1.3]:
		for i in 16:
			var spot := at + Vector3(distance, 0.0, 0.0).rotated(Vector3.UP, i * TAU / 16.0)
			spot.y = 0.82
			query.transform.origin = spot
			# Do outro lado da parede não serve.
			var room := game.house.room_at(at)
			if room != "" and game.house.room_at(spot) != room:
				continue
			if game.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
				return Vector3(spot.x, 0.0, spot.z)
	return Vector3(at.x, 0.0, at.z)
