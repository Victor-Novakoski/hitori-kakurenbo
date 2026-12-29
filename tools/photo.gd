## Fotografa cômodos de dentro do jogo e mede o tempo de quadro na placa.
## Uso: godot --path . --disable-vsync --audio-driver Dummy --script tools/photo.gd -- <pasta> [vista ...]
## Com --house=new no fim, a casa japonesa: as vistas são as de NEW_VIEWS, e "planta" é de cima e
## tira o forro (peça por último).
## Sem vistas, fotografa todas. Cenas montadas: braco, fileira, arroz, pegadas,
## reflexo e reflexo_trocado.
## "varanda" tem o boneco a um metro. Para medir, abra uma cópia só de cada vez.
## "dentro_KidsWardrobe" é de dentro do esconderijo, com ela passando.
## "rua" abre a porta da frente e fotografa a saída, de noite e ao amanhecer.
## "nome:ritual" usa a luz de depois da contagem, com lanterna.
extends SceneTree

# nome: [de onde, para onde]
const VIEWS := {
	"lavanderia": [Vector3(-5.2, 1.45, -4.7), Vector3(-7.6, 0.9, -7.0)],
	"lavanderia_porta": [Vector3(-6.3, 1.45, -3.9), Vector3(-6.5, 1.0, -7.5)],
	"lavanderia_perto": [Vector3(-6.4, 1.45, -5.6), Vector3(-7.9, 0.4, -4.8)],
	"costura": [Vector3(-7.6, 1.45, -0.6), Vector3(-5.2, 0.9, -4.0)],
	"manequim": [Vector3(-5.6, 1.45, -2.5), Vector3(-4.9, 0.95, -3.7)],
	"cozinha": [Vector3(1.0, 1.45, -5.0), Vector3(2.9, 0.7, -8.0)],
	"geladeira": [Vector3(2.2, 1.45, -6.0), Vector3(3.95, 0.95, -5.0)],
	"desenho": [Vector3(3.0, 1.45, -5.0), Vector3(3.95, 1.25, -5.0)],
	"criancas": [Vector3(6.4, 1.45, -1.6), Vector3(4.9, 0.4, -4.0)],
	"criancas_futon": [Vector3(7.2, 1.45, -2.4), Vector3(4.6, 0.4, -0.6)],
	"desenhos": [Vector3(5.6, 1.45, -1.2), Vector3(4.37, 1.15, -1.2)],
	"pais": [Vector3(7.3, 1.45, 3.6), Vector3(5.0, 0.2, 0.8)],
	"visitas": [Vector3(-7.4, 1.45, 3.6), Vector3(-5.0, 0.2, 0.8)],
	"deposito": [Vector3(5.2, 1.45, 6.9), Vector3(8.0, 0.4, 5.3)],
	"altar": [Vector3(1.8, 1.45, 5.4), Vector3(2.9, 0.4, 7.6)],
	"entrada": [Vector3(-2.2, 1.45, 5.4), Vector3(-2.8, 0.7, 8.2)],
	"sapatos": [Vector3(-2.9, 1.1, 6.6), Vector3(-2.85, 0.0, 7.6)],
	"escritorio": [Vector3(-5.6, 1.45, 7.2), Vector3(-8.1, 0.9, 5.5)],
	"sala": [Vector3(-1.2, 1.45, -5.2), Vector3(-3.6, 0.4, -6.2)],
	"jardim": [Vector3(-2.2, 1.45, 3.6), Vector3(0.8, 0.8, -0.8)],
	"jardim_perto": [Vector3(3.6, 1.45, 2.6), Vector3(-0.6, 0.6, 0.0)],
	"ceu": [Vector3(-2.4, 1.45, -2.0), Vector3(-1.2, 4.2, 0.4)],
	"ceu_varanda": [Vector3(-3.6, 1.45, -2.6), Vector3(0.5, 3.4, 1.8)],
	"varanda": [Vector3(3.62, 1.45, 0.3), Vector3(3.3, 0.8, -1.2)],
	"arvore": [Vector3(3.6, 1.45, 0.8), Vector3(1.4, 1.5, -1.5)],
}

## Na casa japonesa: [x, y, altura] de onde e para onde, em meio ken, como em house_plan.gd.
const NEW_VIEWS := {
	"entrada": [[3.0, -5.6, 1.15], [3.2, -2.0, 0.9]],
	"sapatos": [[3.4, -3.9, 1.45], [2.9, -5.7, 0.0]],
	"receber": [[3.7, -3.7, 1.45], [2.2, -0.2, 0.9]],
	"escritorio": [[1.6, -3.4, 1.45], [0.0, -5.8, 0.8]],
	"pais": [[1.7, -2.7, 1.45], [-1.4, -0.4, 0.7]],
	"familia": [[6.7, -2.7, 1.45], [4.4, -0.6, 0.6]],
	"familia_armario": [[4.3, -2.3, 1.45], [7.0, -1.3, 0.9]],
	"cozinha": [[7.4, -3.4, 1.45], [4.8, -5.8, 0.8]],
	"costura": [[8.4, -3.4, 1.45], [10.2, -5.8, 0.7]],
	"deposito": [[11.3, -4.4, 1.45], [12.6, -4.6, 0.8]],
	"vestiario": [[7.4, -0.5, 1.45], [10.6, -0.5, 0.7]],
	"banho": [[8.4, -1.3, 1.45], [10.5, -2.5, 0.4]],
	"visitas": [[3.7, 0.5, 1.45], [-0.6, 2.6, 0.9]],
	"tres_salas": [[0.5, 3.6, 1.45], [11.0, 1.4, 0.8]],
	"altar": [[4.8, 3.4, 1.45], [7.2, 0.3, 0.8]],
	"criancas": [[8.4, 3.6, 1.45], [11.4, 0.6, 0.5]],
	"criancas_armario": [[8.5, 0.6, 1.45], [12.0, 3.0, 0.8]],
	"roupa": [[13.6, 2.4, 1.45], [12.6, 0.3, 0.9]],
	"varanda": [[13.3, 4.5, 1.45], [-1.0, 4.6, 1.1]],
	"varanda_jardim": [[5.5, 4.3, 1.45], [5.2, 9.0, 0.0]],
	"jardim": [[7.0, 11.5, 0.9], [4.5, 4.0, 1.0]],
	"jardim_casa": [[1.5, 12.8, 0.9], [7.0, 3.0, 1.3]],
	"beiral": [[5.5, 6.6, 1.0], [11.0, 4.6, 2.2]],
	"sair": [[5.5, 3.6, 1.45], [5.5, 6.5, -0.2]],
	"sanitario": [[13.6, 2.6, 1.45], [15.4, 2.4, 0.3]],
	"sanitario_oeste": [[-1.3, 4.6, 1.45], [-1.9, 6.3, 0.2]],
}


var _is_new := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_is_new = "--house=new" in args
	args = PackedStringArray(Array(args).filter(func(arg: String) -> bool: return not arg.begins_with("--")))
	Memory.path = args[0] + "/memory_test.json"
	Settings.path = args[0] + "/settings_test.cfg"
	_run(args[0], args.slice(1) if args.size() > 1 else PackedStringArray((NEW_VIEWS if _is_new else VIEWS).keys()))


## De onde e para onde, no mundo.
func _view(name: String) -> Array:
	if not _is_new:
		return VIEWS[name]
	return NEW_VIEWS[name].map(func(spot: Array) -> Vector3: return Vector3(spot[0] * 0.91, spot[2], spot[1] * 0.91))


func _run(folder: String, names: PackedStringArray) -> void:
	seed(1)
	Game.start = {"flags": {}}
	change_scene_to_file("res://scenes/game.tscn")
	await create_timer(3.4).timeout
	var game: Game = current_scene
	game.clear_thought()
	game.player.can_walk = false
	game.player.set_physics_process(false)
	# A janela pode não caber na tela: desenha sempre como se fosse 1920x1080.
	root.scaling_3d_scale = clampf(1080.0 / root.size.y, 0.25, 2.0)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for entry in names:
		if entry in ["braco", "fileira", "arroz", "reflexo", "reflexo_trocado", "pegadas"]:
			await _stage(game, entry)
			root.get_texture().get_image().save_png("%s/%s.png" % [folder, entry])
			continue
		if entry == "planta":
			await _shoot_plan(game, folder)
			continue
		if entry.begins_with("rua"):
			await _shoot_street(game, folder)
			continue
		if entry.begins_with("dentro_"):
			await _shoot_inside(game, folder, entry)
			continue
		var parts := entry.split(":")
		var dark := parts.size() > 1
		game.set_mood(game.Mood.RITUAL if dark else game.Mood.SAFE)
		game.phone.visible = dark
		var camera: Camera3D = game.player.camera
		camera.global_position = _view(parts[0])[0]
		camera.look_at(_view(parts[0])[1])
		if parts[0] == "varanda" and not _is_new:
			game.doll.appear(Vector3(3.62, 0.0, -0.8), 1.35)
		else:
			game.doll.vanish()
		await create_timer(0.4).timeout
		var times: Array[float] = []
		for i in 150:
			await process_frame
			times.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		times.sort()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [folder, entry.replace(":", "_")])
		print("%s %.1f ms" % [entry, times[75]])
	quit()


## A porta da frente aberta e a rua: da entrada, do degrau, do portão para fora e para trás.
func _shoot_street(game: Game, folder: String) -> void:
	var outside: Node3D = load("res://scripts/endings/outside.gd").new()
	outside.game = game
	game.add_child(outside)
	outside.stage()
	game.set_mood(game.Mood.RITUAL)
	outside.open_door(0.1)
	var door := func(x: float, y: float, z: float) -> Vector3: return game.house.at("front_door", Vector3(x, y, z))
	var camera: Camera3D = game.player.camera
	for is_day: bool in [false, true]:
		if is_day:
			outside.dawn(0.0)
			outside.set_screens(0.4)
		for view: Array in [["entrada", door.call(-0.35, 1.45, 1.6), door.call(-0.35, 1.0, -5.0)], ["degrau", door.call(-0.35, 1.45, -0.6), door.call(-0.6, 1.2, -6.0)], ["portao", door.call(-0.35, 1.47, -6.63), door.call(-3.35, 1.92, -13.63)], ["casa", door.call(-2.6, 1.47, -8.6), door.call(1.0, 1.6, 0.0)]]:
			camera.global_position = view[1]
			camera.look_at(view[2])
			await create_timer(0.5).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/rua_%s%s.png" % [folder, view[0], "_dia" if is_day else ""])
	outside.queue_free()
	await create_timer(0.2).timeout


## De dentro de um esconderijo, com ela a caminho, parada diante das ripas e encostada
## nelas: dentro_KidsWardrobe, dentro_Tub.
func _shoot_inside(game: Game, folder: String, entry: String) -> void:
	var round_part := game.make_part("res://scripts/rounds/round_1.gd") as Round
	game.set_mood(game.Mood.DARK)
	game.phone.visible = false
	game.player.camera.transform = Transform3D.IDENTITY
	game.hide_in(game.hideouts.get_node(entry.trim_prefix("dentro_") + "Spot"))
	var front := game.hideout_front()
	var sides := round_part.sides_of(front, game.hideout)
	var doll := game.doll
	for end in sides:
		doll.appear(end, Round.AT_SLATS)
		await create_timer(0.05).timeout
		print("%s: ponta %s %s" % [entry, end, "À VISTA" if doll.is_seen() else "fora da vista"])
	var against := front.lerp(game.player.global_position, 0.42) + Vector3.DOWN * 0.1
	for shot: Array in [["vem", sides[0].lerp(front, 0.7)], ["para", front], ["encosta", against], ["vai", sides[1].lerp(front, 0.7)]]:
		doll.appear(shot[1], Round.AT_SLATS)
		if shot[0] in ["vem", "vai"]:
			var way: Vector3 = (front - shot[1]) * (1.0 if shot[0] == "vem" else -1.0)
			doll.watching = false
			doll.rotation.y = atan2(way.x, way.z)
		else:
			doll.lit = true
			doll.look_at(game.player.global_position + Vector3.UP * doll.global_position.y, Vector3.UP, true)
		await create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [folder, entry, shot[0]])
	doll.vanish()
	game.player.leave_hideout()
	game.drop_part(round_part)


## A planta: de cima, sem o que cobre a casa.
func _shoot_plan(game: Game, folder: String) -> void:
	for cover in game.house.get_children():
		if cover.name.begins_with("Ceiling") or cover.name.begins_with("Roof"):
			cover.visible = false
	var camera: Camera3D = game.player.camera
	var night := game.get_node("WorldEnvironment").environment as Environment
	game.set_light(3.8, 3.0)
	night.volumetric_fog_enabled = false
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 13.5
	camera.global_position = Vector3(6.0, 30.0, 0.2)
	camera.global_rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder + "/planta.png")


## Monta de improviso o que só aparece no fim da história.
func _stage(game: Game, what: String) -> void:
	var camera: Camera3D = game.player.camera
	if what == "pegadas":
		game.player.place_at(Vector3(-6.5, 0.02, 0.6), 0.0)
		game.has_phone = true
		game.make_part("res://scripts/rounds/round_1.gd").finds_you()
		await create_timer(9.7).timeout
		await RenderingServer.frame_post_draw
		return
	if what == "reflexo_trocado":
		game.flags.swapped = true
	if what.begins_with("reflexo"):
		game.player.enter_hideout(game.seat)
		if not game.flags.swapped:
			game.doll.lose_arm()
		game.make_part("res://scripts/chapters/c4_who_writes.gd").show_reflection()
		await create_timer(9.0).timeout
		await RenderingServer.frame_post_draw
		return
	game.house.set_changed(true)
	game.house.set_process(false)
	game.set_mood(game.Mood.MAZE)
	game.phone.visible = true
	game.say("")
	game.house._side = ChangingHouse.Side.WEST
	var side: int = game.house.next_side()
	var from: Vector3 = game.house.point_on(side, -0.5, 1.45)
	var to: Vector3 = game.house.point_on(side, 0.1)
	match what:
		"braco":
			from = game.house.point_on(side, 0.2, 1.45)
			to = game.house.point_on(side, 0.62)
			game.house.put_torn_arm(game.doll.lose_arm(), to, from)
		"fileira":
			game.house.clear_props()
			game.make_part("res://scripts/chapters/c3_its_turn.gd").on_corridor(3)
		"arroz":
			game.house.clear_props()
			game.house.scatter_rice(side, 420)
	camera.global_position = from
	camera.look_at(to.lerp(from, 0.25) if what == "braco" else to)
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
