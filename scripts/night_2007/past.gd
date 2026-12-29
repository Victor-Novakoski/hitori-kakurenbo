extends Node3D
## A mesma casa em abril de 2007. Tudo o que muda na casa e no jogo passa por
## change(), e restore() devolve como estava. O que só existe em 2007 é filho daqui.

const Sounds := preload("res://scripts/sound/night_2007.gd")
const StuffedDoll := preload("res://scripts/night_2007/stuffed_doll.gd")
## O vão com a porta aberta, do lado da folha que corre, visto de "front_door".
const DOORWAY_OFFSET := Vector3(-0.385, 0.0, 0.0)
const WARM := Color(1.0, 0.77, 0.52)
## O que não é de 2007, ou está em outro lugar.
const GONE: Array[String] = [
	"KidsFutonFolded", "ShoesMan", "ShoesWoman", "ShoesChild", "Clothesline", "Knife",
	"FrontDoorModel", "AltarModel", "ItemRice", "ItemThread", "TvScreen", "TelephoneModel",
]
const QUIETEST := 4
const CHILD_EYES := 1.1
const CHILD_SPEED := 1.75

var game: Game
## Quantas coisas da casa já se calaram, até QUIETEST.
var quiet := 0
var your_shoes: Node3D
## O boneco na mesa de costura.
var doll := StuffedDoll.new()

var _kept: Array[Array] = []
var _fades: Array[Tween] = []
var _clock: AudioStreamPlayer3D
var _fridge: AudioStreamPlayer3D
var _garden: AudioStreamPlayer3D
var _panel: Node3D
var _tv_room := Node3D.new()
var _moonlight: Color
## O abajur entre os futons, só na casa japonesa.
var _night_lamp: Node3D
## A parede da frente e a rua, no referencial da porta.
var _front := Node3D.new()

@onready var _house: Node3D = game.house


func _exit_tree() -> void:
	restore()


## Muda [param property] de [param object], guardando o valor para restore().
func change(object: Object, property: StringName, value: Variant) -> void:
	keep(object, property)
	object.set(property, value)


## Só guarda o valor, para quem vai ser mudado por outro caminho.
func keep(object: Object, property: StringName) -> void:
	_kept.append([object, property, object.get(property)])


## Do mais novo para o mais antigo, para valer o primeiro valor guardado.
func restore() -> void:
	for fade in _fades:
		fade.kill()
	_kept.reverse()
	for entry in _kept:
		if is_instance_valid(entry[0]):
			entry[0].set(entry[1], entry[2])
	_kept.clear()


func stage() -> void:
	_become_a_child()
	_clean_house()
	_furnish()
	_warm_lights()
	_open_front_wall()
	if _is_japanese():
		_put_street()
	_clock = _hum(Sounds.clock(), game.house.at("wall_clock", Vector3(0.6, 1.7, 0.285)), -10.0, 3.0)
	_fridge = _hum(Sounds.fridge(), game.house.at("fridge", Vector3(0.0, 0.4, 0.0)), -10.0, 3.0)
	_garden = _hum(Sounds.frogs(), game.house.at("garden", Vector3(0.0, 0.5, 0.0)), -14.0, 5.0)
	# Estes ficam do lado de fora e nunca param: chamam para a porta.
	_hum(Sounds.frogs(), game.house.at("front_door", Vector3(-0.5, 0.5, -2.5)), -9.0, 3.0)


func put(file: String, spot: Vector3, yaw := 0.0) -> Node3D:
	var item: Node3D = load("res://assets/furniture/%s.glb" % file).instantiate()
	add_child(item)
	item.global_position = spot
	item.rotation.y = yaw
	return item


## As luzes de teto apagadas. Ficam a TV, o abajur do quarto, o altar e a entrada.
func lights_off() -> void:
	game.set_mood(Game.Mood.RITUAL)
	game.set_light(1.0, 1.0)
	for light: String in ["Kitchen", "Bath", "Parents", "Store", "Study", "Guest", "Sewing", "Laundry", "Family", "AltarRoom", "ToiletEast", "ToiletWest"]:
		if _house.has_node("Lights/" + light):
			change(_light(light), "visible", false)
	_tv_room.visible = false
	if _is_japanese():
		_leave_two_lights()
	for light: String in ["Hall-1", "Hall1"]:
		_light(light).light_color = Color(0.5, 0.58, 0.85)
	_ambient(Color(0.34, 0.38, 0.52))
	_paper().emission = Color(0.12, 0.14, 0.2)
	# A lâmpada de papel da entrada é a única acesa, e não pisca com as outras.
	var lamp: MeshInstance3D = _house.get_node("PaperLamp_Genkan")
	var lit: StandardMaterial3D = lamp.material_override.duplicate()
	lit.emission_energy_multiplier = 1.4
	change(lamp, "material_override", lit)


## As casas do outro lado, de janelas apagadas: o portão da casa japonesa dá para a rua.
func _put_street() -> void:
	var street := put("ending_street", game.house.at("front_door", Vector3(-0.35, 0.0, -6.03)), game.house.facing("front_door"))
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.012, 0.016, 0.026)
	dark.roughness = 0.4
	_paint(street, "Window", dark)


## Troca o material [param name] do modelo [param item].
func _paint(item: Node3D, name: String, material: Material) -> void:
	for part: MeshInstance3D in item.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			if part.mesh.surface_get_material(i).resource_name == name:
				part.set_surface_override_material(i, material)


## Na casa japonesa, o abajur entre os futons toma o lugar da lâmpada de teto, e a da
## entrada, a única que ninguém apagou, clareia o chão onde ficam os sapatos.
func _leave_two_lights() -> void:
	_light("Moon").light_color = _moonlight
	change(_light("Kids"), "position", _night_lamp.position + Vector3(0.0, 0.32, 0.0))
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.8, 0.7, 0.5)
	paper.emission_enabled = true
	paper.emission = WARM
	paper.emission_energy_multiplier = 0.9
	_paint(_night_lamp, "Glow", paper)
	var entrance := OmniLight3D.new()
	entrance.light_color = WARM
	entrance.light_energy = 0.5
	entrance.omni_range = 4.5
	entrance.shadow_enabled = true
	add_child(entrance)
	entrance.global_position = _light("Genkan").global_position


## Os sapatos dela, no vão da porta: é o que se vê de fora, no fim.
func leave_her_shoes() -> void:
	var shoes: Node3D = _house.get_node("ShoesChild")
	change(shoes, "position", game.house.at("step", Vector3(-0.2, _shoe_height(), 0.0)))
	change(shoes, "visible", true)


## A lanterna que ela deixou no canto da banheira, virada para o boneco. É o que
## ilumina o banheiro depois de apagada a luz de teto.
func leave_flashlight() -> void:
	var torch := put("flashlight", game.house.at("tub_rim", Vector3(0.57, 0.004, 0.0)), game.house.facing("tub", PI / 2.0 + 2.45))
	var beam := SpotLight3D.new()
	beam.light_color = Color(1.0, 0.86, 0.6)
	beam.light_energy = 3.2
	# Sem isto, a lâmina na borda estoura e apaga o texto.
	beam.light_specular = 0.1
	beam.spot_range = 5.0
	beam.spot_angle = 48.0
	beam.shadow_enabled = true
	torch.add_child(beam)
	beam.position = Vector3(0.0, 0.05, 0.09)
	beam.rotation = Vector3(0.0, PI, 0.0)
	# A claridade que volta da parede.
	var bounce := OmniLight3D.new()
	bounce.light_color = Color(1.0, 0.84, 0.62)
	bounce.light_energy = 0.45
	bounce.light_specular = 0.0
	bounce.omni_range = 3.2
	torch.add_child(bounce)
	bounce.position = Vector3(0.0, 0.7, 0.6)
	var lens := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.021
	disc.bottom_radius = 0.021
	disc.height = 0.002
	var glow := StandardMaterial3D.new()
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.9, 0.7)
	glow.emission_energy_multiplier = 3.0
	disc.material = glow
	lens.mesh = disc
	torch.add_child(lens)
	lens.position = Vector3(0.0, 0.027, 0.081)
	lens.rotation.x = PI / 2.0


## Mais uma coisa da casa se cala. Nada disso volta.
func hush() -> void:
	quiet = mini(quiet + 1, QUIETEST)
	match quiet:
		1:
			_fade(_clock)
		2:
			_fade(_fridge)
			change(_light("Altar"), "visible", false)
		3:
			_fade(_garden)
			_fade(game.tv_sound, -30.0)
			change(_light("Kids"), "visible", false)
			if _night_lamp != null:
				_paint(_night_lamp, "Glow", null)
		4:
			_fade(game.tv_sound, -60.0)


func open_door(seconds := 1.4) -> void:
	game.play_at(Sounds.sliding_door(seconds, false), game.house.at("front_door", DOORWAY_OFFSET + Vector3.UP), -4.0)
	await _slide(0.385, seconds)


func shut_door(seconds := 3.2) -> void:
	game.play_at(Sounds.sliding_door(seconds, true), game.house.at("front_door", DOORWAY_OFFSET + Vector3.UP), -2.0)
	await _slide(-0.385, seconds)


func _become_a_child() -> void:
	for entry: Array in [
		["has_phone", false], ["echo_steps", false], ["can_hide", false], ["must_stay_hidden", false],
		["hideout", null], ["busy", false], ["mood", Game.Mood.SAFE], ["room_light", 0.0], ["ambient_light", 0.0],
	]:
		change(game, entry[0], entry[1])
	change(game.phone, "visible", false)
	change(game.player, "eye_height", CHILD_EYES)
	change(game.player, "speed", CHILD_SPEED)
	# Os pontos de hoje falam de hoje. Voltam todos juntos no fim.
	var none: Array[Dictionary] = []
	change(game, "_spots", none)


func _clean_house() -> void:
	for property: StringName in [&"changed", &"corridors", &"_side"]:
		keep(_house, property)
	var maze: Node3D = _house.get_node("Maze")
	keep(maze, "visible")
	for wall in maze.get_children():
		keep(wall, "visible")
		keep(wall.get_node("Body"), "collision_layer")
	game.house.set_changed(false)
	# O que os capítulos puseram na casa: páginas, arroz, escritos, o braço.
	for holder: Node in [game, _house, game.diary]:
		for node in holder.get_children():
			# A casa japonesa também é posta em tempo de jogo: ela fica.
			if node.owner == null and node not in [get_parent(), _house] and "visible" in node:
				change(node, "visible", false)
	for item in GONE:
		if _house.has_node(item):
			change(_house.get_node(item), "visible", false)
	change(_house.get_node("KidsFuton"), "visible", true)
	# O boneco da mesa ainda está cheio; o murcho é o de hoje.
	var table: Node3D = _house.get_node("ItemDoll")
	change(table, "visible", false)
	add_child(doll)
	doll.global_transform = table.global_transform
	change(_light("Tv"), "visible", false)
	change(game.tv_sound, "volume_db", -14.0)
	change(game.tv_sound, "playing", false)
	change(game.drone, "playing", false)
	game.doll.vanish()
	change(game.doll.get_node("ArmLeft"), "visible", true)


func _furnish() -> void:
	put("futon_hers", game.house.at("kids_futon", Vector3(-1.04 if _is_japanese() else 1.02, 0.0, -0.02)), game.house.facing("kids_futon", -0.05))
	if _is_japanese():
		_night_lamp = put("night_lamp", game.house.at("kids_futon", Vector3(-0.52, 0.0, -0.92)))
	put("altar_2007", _house.get_node("AltarModel").position, game.house.facing("altar"))
	your_shoes = put("shoes_yours", game.house.at("step", Vector3(0.26, _shoe_height(), 0.0)), game.house.facing("step", -0.03))
	put("telephone", game.house.at("low_table", Vector3(0.21, 0.4, -0.17)), game.house.facing("low_table"))
	put("rice", game.house.at("sewing", Vector3(-0.85, 0.0, -0.05)), game.house.facing("sewing", 0.9 - PI / 2.0))


func _warm_lights() -> void:
	game.set_mood(Game.Mood.SAFE)
	game.set_light(3.8, 0.85)
	for light: Light3D in _house.get_node("Lights").get_children():
		if light is OmniLight3D and light.name not in ["Tv", "Lantern"]:
			change(light, "light_color", WARM)
	_light("Bath").light_color = Color(1.0, 0.86, 0.66)
	_light("Altar").light_color = Color(1.0, 0.5, 0.24)
	change(_paper(), "emission", Color(1.0, 0.74, 0.45))
	keep(_environment(), "ambient_light_color")
	_ambient(Color(0.55, 0.42, 0.3))
	add_child(_tv_room)
	if _is_japanese():
		_night_outside()
		return
	# A sala da TV da casa antiga não tem luz de teto hoje.
	var at := game.house.at("tv_room", Vector3(0.1, 2.16, 0.3))
	var lamp: MeshInstance3D = _house.get_node("PaperLamp").duplicate()
	var frame: Node3D = load("res://assets/furniture/lamp_frame.glb").instantiate()
	var light := OmniLight3D.new()
	light.light_color = WARM
	light.light_energy = 1.5
	light.omni_range = 5.0
	light.shadow_enabled = true
	for item: Node3D in [lamp, frame, light]:
		_tv_room.add_child(item)
		item.position = at
	light.position.y = 1.9


## Na casa japonesa as portas de papel são vistas por dentro. Com as lâmpadas acesas, a lua
## não pode parecer sol.
func _night_outside() -> void:
	_moonlight = _light("Moon").light_color
	change(_light("Moon"), "light_color", _moonlight * 0.2)
	_paper().emission = Color(0.4, 0.36, 0.34)


func _is_japanese() -> bool:
	return not game.house.rooms.is_empty()


## Na casa antiga os sapatos ficam em cima do degrau; na japonesa, no chão da entrada.
func _shoe_height() -> float:
	return (_house.get_node("ShoesMan") as Node3D).position.y - game.house.at("step").y


## Abre a porta da frente e acende a rua. Na casa japonesa o vão, o quintal e o portão
## já existem; na antiga, a parede da frente é trocada por outra com o vão.
func _open_front_wall() -> void:
	add_child(_front)
	_front.position = game.house.at("front_door")
	_front.rotation.y = game.house.facing("front_door")
	if _house.has_node("OutS"):
		_replace_front_wall(_house.get_node("OutS"))
	var street := OmniLight3D.new()
	street.light_color = Color(0.6, 0.72, 1.0)
	street.light_energy = 0.9
	street.omni_range = 8.0
	_front.add_child(street)
	street.position = Vector3(-2.0, 3.4, -4.13)
	var holder := put("door_frame", game.house.at("front_door"), game.house.facing("front_door"))
	for side: float in [-1.0, 1.0]:
		var panel: Node3D = load("res://assets/furniture/door_panel.glb").instantiate()
		holder.add_child(panel)
		panel.position = Vector3(side * 0.385, 0.0, -0.016 * side)
		if side < 0.0:
			_panel = panel


func _replace_front_wall(wall: MeshInstance3D) -> void:
	change(wall, "visible", false)
	var plaster := wall.material_override
	var stone: Material = (_house.get_node("Step") as MeshInstance3D).material_override
	var wood: Material = (_house.get_node("RafterS0") as MeshInstance3D).material_override
	change(wall.get_node("Body"), "collision_layer", 0)
	_box(Vector3(0.8, 0.0, -0.13), Vector3(5.8, 2.4, -0.03), plaster, true)
	_box(Vector3(-11.0, 0.0, -0.13), Vector3(-0.8, 2.4, -0.03), plaster, true)
	_box(Vector3(-0.8, 2.0, -0.13), Vector3(0.8, 2.4, -0.03), plaster)
	_box(Vector3(-11.0, 2.36, -1.03), Vector3(5.8, 2.46, -0.13), wood)
	_box(Vector3(-7.6, -0.3, -8.73), Vector3(6.4, -0.08, -0.13), stone)
	for i in 5:
		_box(Vector3(-0.8 + 0.07 * (i % 2), -0.1, -1.13 - i * 0.85), Vector3(0.05 + 0.05 * (i % 2), -0.03, -0.48 - i * 0.85), stone)
	_box(Vector3(0.6, -0.1, -5.88), Vector3(6.4, 1.5, -5.73), wood)
	_box(Vector3(-7.6, -0.1, -5.88), Vector3(-1.3, 1.5, -5.73), wood)


func _box(from: Vector3, to: Vector3, material: Material, solid := false) -> void:
	var item := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = to - from
	item.mesh = mesh
	item.material_override = material
	_front.add_child(item)
	item.position = (from + to) / 2.0
	if solid:
		item.create_convex_collision()


func _slide(to: float, seconds: float) -> void:
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(_panel, "position:x", to, seconds)
	await tween.finished


func _hum(stream: AudioStream, at: Vector3, volume: float, unit_size: float) -> AudioStreamPlayer3D:
	var source := AudioStreamPlayer3D.new()
	source.stream = stream
	source.volume_db = volume
	source.unit_size = unit_size
	source.bus = Game.WORLD_BUS
	add_child(source)
	source.global_position = at
	source.play()
	return source


func _fade(source: AudioStreamPlayer3D, volume := -60.0) -> void:
	var tween := create_tween()
	tween.tween_property(source, "volume_db", volume, 2.5)
	_fades.append(tween)


func _light(light: String) -> Light3D:
	return _house.get_node("Lights/" + light)


## O papel das portas para a varanda, aceso por dentro.
func _paper() -> StandardMaterial3D:
	return (_house.get_node("ShojiPaper") as MeshInstance3D).material_override


func _environment() -> Environment:
	return (game.get_node("WorldEnvironment") as WorldEnvironment).environment


func _ambient(color: Color) -> void:
	_environment().ambient_light_color = color
