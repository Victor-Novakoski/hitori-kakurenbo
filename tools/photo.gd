## Fotografa cômodos de dentro do jogo e mede o tempo de quadro na placa.
## Uso: godot --path . --disable-vsync --audio-driver Dummy --script tools/photo.gd -- <pasta> [vista ...]
## Sem vistas, fotografa todas. Cenas montadas: braco, fileira, arroz, pegadas,
## reflexo e reflexo_trocado.
## "varanda" tem o boneco a um metro. Para medir, abra uma cópia só de cada vez.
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


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	Memory.path = args[0] + "/memory_test.json"
	Settings.path = args[0] + "/settings_test.cfg"
	_run(args[0], args.slice(1) if args.size() > 1 else PackedStringArray(VIEWS.keys()))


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
		var parts := entry.split(":")
		var dark := parts.size() > 1
		game.set_mood(game.Mood.RITUAL if dark else game.Mood.SAFE)
		game.phone.visible = dark
		var camera: Camera3D = game.player.camera
		camera.global_position = VIEWS[parts[0]][0]
		camera.look_at(VIEWS[parts[0]][1])
		if parts[0] == "varanda":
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
