## Casa de teste: entra em todo cômodo, por mais de um caminho, andando como quem joga.
## Com uma pasta no fim e janela, só tira fotos: claras, escuras e a planta de cima.
## Com --house=new, os mesmos caminhos no jogo de verdade, e não na casa de teste.
## Uso: godot --headless --path . --script tools/trial_walk.gd [-- --house=new]
##      godot --path . --audio-driver Dummy --script tools/trial_walk.gd -- <pasta>
extends SceneTree

const SPEED_UP := 8
const HALF_KEN := 0.91
## Caminhos na planta, em meio ken. Cada um começa onde o anterior acabou.
const ROUTES := [
	["sala de receber", [[3.0, -4.7], [3.5, -4.3], [3.5, -3.6], [3.0, -3.0]]],
	["escritório", [[3.0, -3.5], [1.2, -3.5], [0.5, -4.2]]],
	["quarto dos pais", [[1.2, -3.5], [3.0, -3.5], [3.0, -1.5], [1.0, -1.5], [0.0, -1.8]]],
	["cozinha pela sala de receber", [[1.0, -1.5], [3.0, -1.5], [3.0, -3.52], [5.4, -3.52], [6.8, -3.9]]],
	["costura", [[8.6, -3.95], [9.5, -4.2]]],
	["depósito", [[10.4, -4.45], [11.8, -4.45]]],
	["sala da família", [[10.4, -4.45], [8.6, -3.95], [7.2, -3.95], [5.5, -3.6], [5.6, -2.6], [5.7, -1.8]]],
	["vestiário", [[5.7, -1.8], [6.4, -1.4], [6.55, -0.5], [7.6, -0.5], [8.55, -0.5]]],
	["banho", [[8.55, -1.5], [9.0, -1.8]]],
	["quarto das crianças pelo vestiário", [[8.55, -1.4], [8.55, 0.8], [9.2, 1.6]]],
	["quartinho da roupa", [[11.4, 1.1], [13.0, 1.2]]],
	["sanitário do leste", [[13.5, 1.6], [13.5, 2.5], [14.5, 2.5]]],
	["varanda inteira", [[13.5, 2.5], [13.5, 4.5], [-0.5, 4.5]]],
	["sanitário do oeste", [[-1.7, 4.55], [-1.7, 5.5]]],
	["visitas", [[-1.7, 4.55], [2.5, 4.5], [2.5, 3.3], [3.4, 2.0]]],
	["altar", [[4.6, 2.0], [5.8, 2.0]]],
	["crianças pelas salas", [[7.2, 2.5], [8.8, 2.5]]],
	["sala da família pelo altar", [[7.2, 2.5], [5.5, 0.9], [5.5, -0.35]]],
	["volta à entrada", [[5.5, 0.9], [4.6, 1.5], [3.4, 1.5], [3.5, 0.6], [3.4, -0.6], [3.0, -3.0], [3.5, -3.6], [3.5, -4.3], [3.0, -5.3]]],
]
## [x, y, altura] de onde e para onde.
const VIEWS := {
	"entrada": [[3.0, -5.6, 1.15], [3.2, -2.0, 0.9]],
	"receber": [[3.7, -3.7, 1.45], [2.2, -0.2, 0.9]],
	"escritorio": [[1.6, -3.4, 1.45], [0.0, -5.8, 0.8]],
	"pais": [[1.7, -2.7, 1.45], [-1.4, -0.4, 0.7]],
	"familia": [[6.7, -2.7, 1.45], [4.4, -0.6, 0.6]],
	"cozinha": [[7.4, -3.4, 1.45], [4.8, -5.8, 0.8]],
	"costura": [[8.4, -3.4, 1.45], [10.2, -5.8, 0.7]],
	"banho": [[8.4, -1.3, 1.45], [10.5, -2.5, 0.4]],
	"visitas": [[3.7, 0.5, 1.45], [-0.6, 2.6, 0.9]],
	"tres_salas": [[0.5, 3.6, 1.45], [11.0, 1.4, 0.8]],
	"altar": [[4.8, 3.4, 1.45], [7.2, 0.3, 0.8]],
	"criancas": [[8.4, 3.6, 1.45], [11.4, 0.6, 0.5]],
	"varanda": [[13.3, 4.5, 1.45], [-1.0, 4.6, 1.1]],
	"sanitario": [[13.6, 2.6, 1.45], [15.4, 2.4, 0.3]],
}

var house: Node3D
var failures := 0


func _initialize() -> void:
	Settings.path = OS.get_user_data_dir() + "/settings_trial_test.cfg"
	seed(1)
	Memory.path = OS.get_user_data_dir() + "/memory_trial_test.json"
	change_scene_to_file("res://scenes/game.tscn" if _in_game() else "res://scenes/trial_house.tscn")
	_run()


func _run() -> void:
	while current_scene == null or current_scene.get("player") == null:
		await process_frame
	house = current_scene
	await create_timer(1.0).timeout
	var args := OS.get_cmdline_user_args()
	if _in_game():
		await _walk()
	elif args.is_empty():
		await _walk()
	else:
		await _photograph(args[0])
	print("falhas: ", failures)
	quit(1 if failures > 0 else 0)


func _in_game() -> bool:
	return "--house=new" in OS.get_cmdline_user_args()


func _walk() -> void:
	# Mais quadros de física na mesma proporção: o passo continua do tamanho do jogo.
	Engine.time_scale = SPEED_UP
	Engine.physics_ticks_per_second = 60 * SPEED_UP
	Engine.max_physics_steps_per_frame = 64
	for route: Array in ROUTES:
		var points: Array = route[1].map(func(point: Array) -> Vector2: return Vector2(point[0], point[1]) * HALF_KEN)
		await _go(route[0], points)


func _go(what: String, points: Array) -> void:
	for point: Vector2 in points:
		var frames := 0
		while true:
			var at := Vector2(house.player.position.x, house.player.position.z)
			if at.distance_to(point) < 0.12:
				break
			frames += 1
			if frames > 60 * 12:
				_check(false, "%s: parou em %s indo para %s" % [what, at, point])
				house.player.position = Vector3(point.x, 0.05, point.y)
				break
			house.player.rotation.y = atan2(at.x - point.x, at.y - point.y)
			Input.action_press("move_forward")
			await physics_frame
	Input.action_release("move_forward")
	_check(house.player.position.y > -0.5, what)


func _check(is_good: bool, what: String) -> void:
	print("ok     " if is_good else "FALHOU ", what)
	failures += 0 if is_good else 1


func _photograph(folder: String) -> void:
	root.size = Vector2i(1280, 720)
	house.player.can_walk = false
	house.player.set_physics_process(false)
	house._hint.visible = false
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var camera: Camera3D = house.player.camera
	for view: String in VIEWS:
		for is_lit: bool in [true, false]:
			house.set_lit(is_lit)
			camera.global_position = _spot(VIEWS[view][0])
			camera.look_at(_spot(VIEWS[view][1]))
			for i in 25:
				await process_frame
			print("%s %.1f ms" % [view, RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())])
			root.get_texture().get_image().save_png("%s/%s%s.png" % [folder, view, "" if is_lit else "_escuro"])
	# A planta: de cima, sem o forro.
	house.set_lit(true)
	for cover in house.house.get_children():
		cover.visible = cover.visible and not cover.name.begins_with("Ceiling")
	house._environment.volumetric_fog_enabled = false
	house._environment.ambient_light_energy = 3.0
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 13.5
	camera.far = 60.0
	camera.global_position = Vector3(6.0, 30.0, 0.2)
	camera.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	camera.global_rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	for i in 25:
		await process_frame
	root.get_texture().get_image().save_png(folder + "/planta.png")


func _spot(at: Array) -> Vector3:
	return Vector3(at[0] * HALF_KEN, at[2], at[1] * HALF_KEN)
