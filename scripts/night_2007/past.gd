extends Node3D
## A mesma casa em abril de 2007. Tudo o que muda na casa e no jogo passa por
## change(), e restore() devolve como estava. O que só existe em 2007 é filho daqui.

const Sounds := preload("res://scripts/sound/night_2007.gd")
const StuffedDoll := preload("res://scripts/night_2007/stuffed_doll.gd")
const DOOR := Vector3(-2.6, 0.0, 8.27)
## O vão com a porta aberta, do lado da folha que corre.
const DOORWAY := Vector3(-2.215, 0.0, 8.27)
const WARM := Color(1.0, 0.77, 0.52)
## O que não é de 2007, ou está em outro lugar.
const GONE: Array[String] = [
	"KidsFutonFolded", "ShoesMan", "ShoesWoman", "ShoesChild", "Clothesline", "Knife",
	"FrontDoorModel", "OutS", "AltarModel", "ItemRice", "ItemThread", "TvScreen",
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
	_clock = _hum(Sounds.clock(), Vector3(-0.4, 1.7, -5.0), -10.0, 3.0)
	_fridge = _hum(Sounds.fridge(), Vector3(3.95, 0.4, -5.0), -10.0, 3.0)
	_garden = _hum(Sounds.frogs(), Vector3(0.0, 0.5, 0.0), -14.0, 5.0)
	# Estes ficam do lado de fora e nunca param: chamam para a porta.
	_hum(Sounds.frogs(), DOOR + Vector3(0.5, 0.5, 2.5), -9.0, 3.0)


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
	for light: String in ["Kitchen", "Bath", "Parents", "Store", "Study", "Guest", "Sewing", "Laundry"]:
		change(_light(light), "visible", false)
	_tv_room.visible = false
	for light: String in ["Hall-1", "Hall1"]:
		_light(light).light_color = Color(0.5, 0.58, 0.85)
	_ambient(Color(0.34, 0.38, 0.52))
	_paper().emission = Color(0.12, 0.14, 0.2)
	# A lâmpada de papel da entrada é a única acesa, e não pisca com as outras.
	var lamp: MeshInstance3D = _house.get_node("PaperLamp_Genkan")
	var lit: StandardMaterial3D = lamp.material_override.duplicate()
	lit.emission_energy_multiplier = 1.4
	change(lamp, "material_override", lit)


## A lanterna que ela deixou no canto da banheira, virada para o boneco. É o que
## ilumina o banheiro depois de apagada a luz de teto.
func leave_flashlight() -> void:
	var torch := put("flashlight", Vector3(7.03, 0.434, -6.63), 2.45)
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
		4:
			_fade(game.tv_sound, -60.0)


func open_door(seconds := 1.4) -> void:
	game.play_at(Sounds.sliding_door(seconds, false), DOORWAY + Vector3.UP, -4.0)
	await _slide(0.385, seconds)


func shut_door(seconds := 3.2) -> void:
	game.play_at(Sounds.sliding_door(seconds, true), DOORWAY + Vector3.UP, -2.0)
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
			if node.owner == null and node != get_parent() and "visible" in node:
				change(node, "visible", false)
	for item in GONE:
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
	put("futon_hers", Vector3(6.22, 0.0, -0.92), -0.05)
	put("altar_2007", _house.get_node("AltarModel").position, PI)
	your_shoes = put("shoes_yours", Vector3(-2.86, 0.06, 7.6), PI - 0.03)
	put("telephone", Vector3(-3.29, 0.4, -5.47))
	put("rice", Vector3(-8.0, 0.0, -2.35), 0.9)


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
	# A sala da TV não tem luz de teto na casa de hoje.
	var at := Vector3(-2.1, 2.16, -6.0)
	var lamp: MeshInstance3D = _house.get_node("PaperLamp").duplicate()
	var frame: Node3D = load("res://assets/furniture/lamp_frame.glb").instantiate()
	var light := OmniLight3D.new()
	light.light_color = WARM
	light.light_energy = 1.5
	light.omni_range = 5.0
	light.shadow_enabled = true
	add_child(_tv_room)
	for item: Node3D in [lamp, frame, light]:
		_tv_room.add_child(item)
		item.position = at
	light.position.y = 1.9


## Troca a parede da frente por outra com o vão da porta, e põe a noite lá fora.
func _open_front_wall() -> void:
	var wall: MeshInstance3D = _house.get_node("OutS")
	var plaster := wall.material_override
	var stone: Material = (_house.get_node("Step") as MeshInstance3D).material_override
	var wood: Material = (_house.get_node("RafterS0") as MeshInstance3D).material_override
	change(wall.get_node("Body"), "collision_layer", 0)
	_box(Vector3(-8.4, 0.0, 8.3), Vector3(-3.4, 2.4, 8.4), plaster, true)
	_box(Vector3(-1.8, 0.0, 8.3), Vector3(8.4, 2.4, 8.4), plaster, true)
	_box(Vector3(-3.4, 2.0, 8.3), Vector3(-1.8, 2.4, 8.4), plaster)
	_box(Vector3(-8.4, 2.36, 8.4), Vector3(8.4, 2.46, 9.3), wood)
	_box(Vector3(-9.0, -0.3, 8.4), Vector3(5.0, -0.08, 17.0), stone)
	for i in 5:
		_box(Vector3(-2.65 - 0.05 * (i % 2), -0.1, 8.75 + i * 0.85), Vector3(-1.8 - 0.07 * (i % 2), -0.03, 9.4 + i * 0.85), stone)
	_box(Vector3(-9.0, -0.1, 14.0), Vector3(-3.2, 1.5, 14.15), wood)
	_box(Vector3(-1.3, -0.1, 14.0), Vector3(5.0, 1.5, 14.15), wood)
	var street := OmniLight3D.new()
	street.light_color = Color(0.6, 0.72, 1.0)
	street.light_energy = 0.9
	street.omni_range = 8.0
	add_child(street)
	street.position = Vector3(-0.6, 3.4, 12.4)
	var holder := put("door_frame", DOOR, PI)
	for side: float in [-1.0, 1.0]:
		var panel: Node3D = load("res://assets/furniture/door_panel.glb").instantiate()
		holder.add_child(panel)
		panel.position = Vector3(side * 0.385, 0.0, -0.016 * side)
		if side < 0.0:
			_panel = panel


func _box(from: Vector3, to: Vector3, material: Material, solid := false) -> void:
	var item := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = to - from
	item.mesh = mesh
	item.material_override = material
	add_child(item)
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
