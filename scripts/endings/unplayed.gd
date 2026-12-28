extends Chapter
## Quem escreveu o nome dela não precisa mais brincar. A casa se acende com luzes
## pequenas até a varanda, onde ela olha o jardim. A que sobra é para o altar.
## Começa e termina no preto. Nada aqui assusta.

const Past := preload("res://scripts/sound/night_2007.gd")
const Sounds := preload("res://scripts/sound/endings.gd")
const LIT := Color(1.0, 0.74, 0.42)
## Do quarto de costura até perto dela.
const PATH: Array[Vector3] = [
	Vector3(-6.2, 0.0, -1.7), Vector3(-4.75, 0.0, -1.55), Vector3(-3.95, 0.0, -0.6),
	Vector3(-3.95, 0.0, 1.5), Vector3(-3.85, 0.0, 3.75), Vector3(-1.7, 0.0, 4.0),
]
const HER_PLACE := Vector3(0.35, 0.0, 3.45)
const HER_LAMP := Vector3(0.85, 0.0, 3.62)
const ALTAR := Vector3(2.9, 0.75, 7.75)
## O lugar ao lado do papai, onde nunca houve foto.
const EMPTY_PLACE := Vector3(2.805, 0.688, 8.015)
const ON_ALTAR := Vector3(3.06, 0.482, 7.86)

var _lights: Array[OmniLight3D] = []
var _her: Node3D
var _lamp: Node3D
var _glow := StandardMaterial3D.new()


func play() -> void:
	game.step = "luzes"
	_prepare_house()
	await game.wait(1.5)
	game.open_eyes(3.5)
	game.end_scene()
	await _she_was_here()
	await _take_the_light()
	await _altar()


func _prepare_house() -> void:
	game.close_eyes()
	game.set_notes("")
	game.doll.vanish()
	game.phone.visible = false
	game.has_phone = false
	game.house.get_node("TvScreen").visible = false
	game.house.get_node("Lights/Tv").visible = false
	game.set_mood(Game.Mood.RITUAL)
	game.set_light(0.55, 0.3)
	game.player.place_at(Vector3(-7.05, 0.02, -2.9), PI)
	_glow.albedo_color = Color(0.8, 0.7, 0.5)
	_glow.emission_enabled = true
	_glow.emission = LIT
	_glow.emission_energy_multiplier = 1.5
	for spot in PATH:
		_put_lamp(spot)
	_lamp = _put_lamp(HER_LAMP)
	_her = load("res://assets/furniture/sister_stand.glb").instantiate()
	add_child(_her)
	_her.global_position = HER_PLACE
	_her.rotation.y = PI - 0.15
	var frogs := AudioStreamPlayer3D.new()
	frogs.stream = Past.frogs()
	frogs.volume_db = -15.0
	frogs.unit_size = 6.0
	add_child(frogs)
	frogs.play()


## Quem chega perto não a encontra. As luzes baixam, sem pressa, e voltam.
func _she_was_here() -> void:
	game.think("Alguém deixou luzes acesas.", 4.0)
	while Vector2(game.player.global_position.x - HER_PLACE.x, game.player.global_position.z - HER_PLACE.z).length() > 2.9:
		await game.next_frame()
	game.step = "ela_estava"
	await _dim(0.0, 2.2)
	_her.visible = false
	await game.wait(0.7)
	await _dim(1.0, 2.2)


func _take_the_light() -> void:
	game.think("Uma luz pequena.\nDessas que se deixam acesas para quem ainda não voltou.", 6.0)
	await game.wait_for_spot("luz", HER_LAMP + Vector3.UP * 0.1, "Pegar a luz")
	game.step = "levar_luz"
	var camera := game.player.camera
	_lamp.reparent(camera, false)
	_lamp.position = Vector3(0.21, -0.40, -0.55)
	_lamp.rotation = Vector3.ZERO
	var light := _lamp.get_node("Light") as OmniLight3D
	light.light_energy = 0.55
	light.omni_range = 4.5
	# O altar chama com o sino, uma vez.
	game.play_at(Sounds.altar_bell(), ALTAR, -10.0, 9.0)
	game.add_spot("altar", ALTAR, "Deixar a luz ao lado do papai", game.remove_spot.bind("altar"))


func _altar() -> void:
	while await game.spot_used != "altar":
		pass
	game.step = "altar"
	var player := game.player
	game.begin_scene()
	_lamp.reparent(self, false)
	_lamp.global_position = ON_ALTAR
	_lamp.rotation = Vector3(0.0, 0.2, 0.0)
	_lamp.scale = Vector3.ONE * 0.8
	(_lamp.get_node("Light") as OmniLight3D).light_energy = 0.8
	_put_her_page()
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(player, "global_position", Vector3(2.88, player.global_position.y, 6.85), 1.6)
	await game.wait(0.4)
	player.snap_look_at(Vector3(2.9, 0.68, 8.0), 1.6)
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(player.camera, "fov", 42.0, 5.0)
	game.play_at(Sounds.altar_bell(), ALTAR, -4.0, 7.0)
	await game.wait(3.0)
	# As outras luzes se apagam uma a uma. Esta fica.
	for light in _lights:
		if light.get_parent() != _lamp:
			create_tween().tween_property(light, "light_energy", 0.0, 1.4)
			await game.wait(0.5)
	await game.wait(1.5)
	game.say("mou ii yo\n[font_size=22]já está tudo bem[/font_size]")
	await game.wait(6.5)
	game.say("")
	await game.wait(3.0)
	var tween := create_tween()
	tween.tween_property(game.black, "color:a", 1.0, 5.0)
	await tween.finished
	await game.wait(1.5)


func _dim(level: float, seconds: float) -> void:
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	for light in _lights:
		tween.tween_property(light, "light_energy", light.get_meta("energy") * maxf(level, 0.06), seconds)
	tween.tween_property(_glow, "emission_energy_multiplier", 1.5 * maxf(level, 0.1), seconds)
	tween.tween_method(func(t: float) -> void: game.set_light(0.55 * t, 0.3 * t), 1.0 if level < 0.5 else 0.25, 0.25 if level < 0.5 else 1.0, seconds)
	await tween.finished


func _put_lamp(spot: Vector3) -> Node3D:
	var lamp: Node3D = load("res://assets/furniture/night_lamp.glb").instantiate()
	add_child(lamp)
	lamp.global_position = spot
	lamp.rotation.y = spot.x
	for part: MeshInstance3D in lamp.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in part.mesh.get_surface_count():
			if part.mesh.surface_get_material(i).resource_name == "Glow":
				part.set_surface_override_material(i, _glow)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = LIT
	light.light_energy = 0.7
	light.omni_range = 3.0
	light.set_meta("energy", light.light_energy)
	lamp.add_child(light)
	light.position = Vector3(0.0, 0.3, 0.0)
	_lights.append(light)
	return lamp


## A folha em que a vovó escolhe o nome, no lugar da foto que faltava.
func _put_her_page() -> void:
	var page: Node3D = load("res://assets/furniture/diary_page.glb").instantiate()
	add_child(page)
	page.global_position = EMPTY_PLACE
	# De pé, virada para quem reza.
	page.basis = Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, PI / 2.0 - 0.18) * Basis.from_scale(Vector3.ONE * 0.74)
	var paper := StandardMaterial3D.new()
	paper.albedo_texture = load("res://assets/diary/luz.webp")
	paper.roughness = 0.95
	paper.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	for part: MeshInstance3D in page.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			part.set_surface_override_material(i, paper)
