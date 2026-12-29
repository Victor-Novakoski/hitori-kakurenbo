## Fotografa cômodos de dentro do jogo e mede o tempo de quadro na placa.
## Uso: godot --path . --disable-vsync --audio-driver Dummy --script tools/photo.gd -- <pasta> [vista ...]
## Sem vistas, fotografa todas as de VIEWS. "planta" é de cima e tira o forro (peça por último).
## Cenas montadas, uma por vez: pegadas, pegadas_jardim, reflexo e reflexo_trocado. Para medir, abra uma cópia só de cada vez.
## "dentro_KidsWardrobe" é de dentro do esconderijo, com ela passando.
## "rua" abre a porta da frente e fotografa a saída, de noite e ao amanhecer.
## "nome:ritual" usa a luz de depois da contagem, com lanterna.
extends SceneTree

## [x, y, altura] de onde e para onde, em meio ken, como em house_plan.gd.
const VIEWS := {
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
	"jardim_oeste": [[-6.5, 11.6, 1.0], [3.0, 3.0, 0.9]],
	"jardim_canto": [[-4.5, 9.0, 1.0], [-2.0, 6.0, -0.45]],
	"jardim_muro": [[6.0, 6.2, 1.0], [2.0, 13.7, 0.6]],
	"jardim_leste": [[10.5, 11.0, 1.05], [16.5, 0.0, 1.9]],
	"jardim_oeste_norte": [[2.0, 11.0, 1.0], [-6.0, 0.0, 1.9]],
	"beiral": [[5.5, 6.6, 1.0], [11.0, 4.6, 2.2]],
	"sair": [[5.5, 3.6, 1.45], [5.5, 6.5, -0.2]],
	"sanitario": [[13.6, 2.6, 1.45], [15.4, 2.4, 0.3]],
	"sanitario_oeste": [[-1.3, 4.6, 1.45], [-1.9, 6.3, 0.2]],
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	Memory.path = args[0] + "/memory_test.json"
	# Com um nome lembrado, a partida não passa pelas frases em tela preta da abertura.
	Memory.save_all({"name": "Teste"})
	Settings.path = args[0] + "/settings_test.cfg"
	_run(args[0], args.slice(1) if args.size() > 1 else PackedStringArray(VIEWS.keys()))


## De onde e para onde, no mundo.
func _view(name: String) -> Array:
	return VIEWS[name].map(func(spot: Array) -> Vector3: return Vector3(spot[0] * 0.91, spot[2], spot[1] * 0.91))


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
		if entry in ["reflexo", "reflexo_trocado", "pegadas", "pegadas_jardim"]:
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
	if what.begins_with("pegadas"):
		game.player.place_at(game.house.at("guest_room", Vector3.UP * 0.02) if what == "pegadas" else game.house.at("garden", Vector3(3.2, 0.02, 0.6)), 0.0)
		game.has_phone = true
		game.make_part("res://scripts/rounds/round_1.gd").finds_you()
		await create_timer(9.7).timeout
		await RenderingServer.frame_post_draw
		return
	if what == "reflexo_trocado":
		game.flags.swapped = true
	game.player.enter_hideout(game.seat)
	if not game.flags.swapped:
		game.doll.lose_arm()
	game.make_part("res://scripts/chapters/c4_who_writes.gd").show_reflection()
	await create_timer(9.0).timeout
	await RenderingServer.frame_post_draw
