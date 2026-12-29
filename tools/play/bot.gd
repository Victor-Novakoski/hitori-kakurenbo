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
## Pontos de passagem de um lado da casa antiga; o outro é espelhado. Na japonesa, o robô
## anda pelos caminhos dela, de porta em porta.
const WAY := [
	[6.3, -2.2], [6.3, 2.2], [2.2, -6.1], [2.2, 6.1], [6.1, -6.1], [6.1, 6.1], [3.6, -3.6], [3.6, 3.6],
	[3.6, -2.2], [3.6, 2.2], [2.2, -3.6], [2.2, 3.6], [4.9, -2.2], [4.9, 2.2], [2.2, -4.9], [2.2, 4.9],
	[4.9, -6.3], [4.9, 6.3], [3.7, -6.3], [3.7, 6.3], [6.3, -4.9], [6.3, 4.9], [6.3, -3.7], [6.3, 3.7],
	[0.7, -7.2], [0.7, 7.2], [7.2, -0.7], [7.2, 0.7], [7.2, -1.6], [3.6, 0.0],
]

var tree: SceneTree
var game: Game
## O que este ramo faz; cada capítulo diz quais chaves lê.
var plan := {}
var failures: Array[String] = []
## Pasta das fotos, ou "" para não fotografar.
var shots := ""
var shot_count := 0


## Joga o capítulo até o fim, segundo plan. Cada capítulo escreve a sua.
func play() -> void:
	pass


## Anota uma falha quando [param ok] é falso.
func check(ok: bool, what: String) -> void:
	if not ok:
		var where := "capítulo %d, passo %s" % [game.chapter, game.step] if is_instance_valid(game) else "fora do jogo"
		failures.append("%s  (%s)" % [what, where])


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
	var view := tree.root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var cost := 0.0
	for i in 12:
		await RenderingServer.frame_post_draw
		# Os primeiros quadros ainda montam sombras e materiais.
		if i >= 6:
			cost += RenderingServer.viewport_get_measured_render_time_gpu(view) / 6.0
	print("quadro %5.1f ms  %02d_%s" % [cost, shot_count, name])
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
		time += 1.0 / 60.0
		until_look -= 1.0 / 60.0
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


## Onde parar para usar o ponto [param id], que está em NEAR.
func near(id: String) -> Vector3:
	return game.house.at(NEAR[id][0], NEAR[id][1])


## Anda desviando de paredes e móveis.
func route(target: Vector3, stop := 0.25) -> bool:
	var points: Array[Vector3] = []
	if not game.house.rooms.is_empty():
		points.assign(game.house.way_points)
		# Ao pé das pedras, por onde se sai para o jardim, e o meio dele.
		points.append_array([game.house.at("veranda", Vector3(0.0, 0.0, -1.65)), game.house.at("garden")] as Array[Vector3])
	for side: float in [-1.0, 1.0] if points.is_empty() else []:
		for point: Array in WAY:
			points.append(Vector3(side * point[0], 0.0, point[1]))
		points.append(Vector3(0.0, 0.0, side * 3.6))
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
	# Na casa japonesa há degrau e tina baixos.
	for height: float in [0.3] if game.house.rooms.is_empty() else [0.3, 0.08]:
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
