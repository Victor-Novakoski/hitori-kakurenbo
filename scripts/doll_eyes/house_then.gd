class_name HouseThen
extends Node3D
## A casa entre abril de 2007 e hoje, como ela a viu. Cada quina virada (na casa japonesa,
## cada parte da casa em que ela entra) leva a casa um
## tempo adiante, com turn_year(): uma mudança que se nota e outra que quase não.
## Nada muda à vista: o que está sendo olhado espera em later().
## Tudo o que muda na casa e no jogo passa por change(), e restore() devolve como estava.
## O que só existe nestes anos é filho daqui.

const NONE := Color(0.0, 0.0, 0.0)
const WARM := Color(1.0, 0.77, 0.52)
const DOLL_EYES := 0.8
const DOLL_SPEED := 1.55
## Meio e giro de cada desenho na parede, como em tools/blender/props.py.
const DRAWINGS: Array[Vector3] = [Vector3(-0.50, 1.10, 0.04), Vector3(-0.17, 1.16, -0.05), Vector3(0.17, 1.09, 0.02), Vector3(0.50, 1.13, -0.09)]
## O que ainda não estava na casa em abril de 2007.
const NOT_YET: Array[String] = ["ShoesMan", "ShoesWoman", "Clothesline", "Knife", "ItemDoll", "ItemRice", "ItemThread", "AltarModel", "TvScreen", "ComputerScreen", "ComputerLight", "GuestFuton"]
## Peças que têm a colisão à parte.
const BODIES := {
	"CrateModel0": "Crate0", "CrateModel1": "Crate1", "CrateModel2": "Crate2", "CrateModel3": "Crate3",
	"LowTableModel": "LowTable", "BasketModel": "Basket", "WashtubModel": "Washtub",
}
## A luz de cada tempo: [cômodos, ambiente, cor do ambiente, luzes acesas e quanto].
## Vai de quente a fria, e cada vez com menos cômodos: a luz acesa é para onde ir.
const LIGHTS := {
	"night": [2.4, 0.95, Color(0.33, 0.38, 0.54), {"Kids": 0.9, "Genkan": 0.35, "Altar": 0.3}],
	"home": [3.6, 0.95, Color(0.52, 0.42, 0.33), {"Kitchen": 1.0, "Bath": 1.0, "Kids": 1.0, "Parents": 1.0, "Store": 0.8, "Altar": 0.7, "Genkan": 1.3, "Study": 0.8, "Guest": 0.8, "Sewing": 1.0, "Laundry": 0.8}],
	"summer": [3.2, 0.9, Color(0.46, 0.42, 0.36), {"Sewing": 1.5, "Genkan": 0.8, "Kitchen": 0.7, "Parents": 1.0, "Altar": 0.5, "Bath": 0.4}],
	"autumn": [2.8, 0.85, Color(0.38, 0.40, 0.42), {"Kitchen": 1.3, "Laundry": 1.1, "Parents": 1.0, "Altar": 0.4, "Bath": 0.35}],
	"winter": [2.5, 0.9, Color(0.36, 0.41, 0.52), {"Kids": 1.0, "Parents": 1.0, "Kitchen": 0.3, "Bath": 0.35}],
	"years": [2.0, 0.85, Color(0.34, 0.38, 0.47), {"Altar": 1.3, "Genkan": 0.35}],
	"empty": [1.5, 1.0, Color(0.29, 0.34, 0.46), {"Guest": 0.35}],
	"nobody": [1.1, 0.95, Color(0.25, 0.31, 0.44), {}],
	"today": [0.7, 1.0, Color(0.27, 0.34, 0.48), {"Altar": 0.5}],
}
## O que muda nas luzes da casa japonesa: nela a sala e o altar têm lâmpada própria, e o
## armário das visitas fica na sala.
const NEW_HOUSE_LAMPS := {
	"home": {"Family": 1.0, "AltarRoom": 0.7},
	"years": {"AltarRoom": 0.8},
	"empty": {"Guest": 0.0, "Family": 0.35},
}

var game: Game
var arms: DollArms
## Desenhos que ela já pôs de volta na parede.
var drawings_up := 4

## O que é dela (corpo, olhos, passo) volta no fim; o que é da casa, já em today().
var _kept: Array[Array] = []
var _kept_body: Array[Array] = []
var _waiting: Array[Dictionary] = []
var _things := {}
var _lamps := {}
var _sheets: Array[MeshInstance3D] = []
var _season: GPUParticles3D
var _outside := AudioStreamPlayer3D.new()
var _light_tween: Tween
var _outside_tween: Tween

@onready var _house: Node3D = game.house
## A tela da TV.
@onready var tv_at := game.house.at("tv", Vector3(0.0, 0.7, 0.24))


func _exit_tree() -> void:
	restore()


func _process(_delta: float) -> void:
	for entry in _waiting.duplicate():
		if not entry.at.any(is_seen):
			_waiting.erase(entry)
			entry.action.call()


# --- Mudar e devolver ----------------------------------------------------------

func is_new_house() -> bool:
	return not game.house.rooms.is_empty()


## Muda [param property] de [param object], guardando o valor para restore().
func change(object: Object, property: StringName, value: Variant, list := _kept) -> void:
	list.append([object, property, object.get(property)])
	object.set(property, value)


## Devolve a casa e quem joga a como estavam.
func restore() -> void:
	_give_back(_kept)
	_give_back(_kept_body)
	for thing: Node in _things.values():
		thing.queue_free()
	_things.clear()
	if is_instance_valid(arms):
		arms.queue_free()


## Do mais novo para o mais antigo, para valer o primeiro valor guardado.
func _give_back(list: Array[Array]) -> void:
	if _light_tween != null:
		_light_tween.kill()
	list.reverse()
	for entry in list:
		if is_instance_valid(entry[0]):
			entry[0].set(entry[1], entry[2])
	list.clear()


## Faz [param action] assim que nenhum dos pontos estiver à vista.
func later(at: Array[Vector3], action: Callable) -> void:
	_waiting.append({"at": at, "action": action})


## Se o ponto está na tela, sem parede no meio. Vidro não esconde.
func is_seen(point: Vector3) -> bool:
	if game.black.color.a >= 1.0:
		return false
	var camera := game.player.camera
	if not camera.is_position_in_frustum(point):
		return false
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, point, Doll.SIGHT_MASK, [game.player.get_rid()])
	return game.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Espera (await) o jogador chegar a outra parte da casa: uma quina depois, pela varanda
## ou pelos cômodos. Na japonesa as partes são frente, fundos, banho, salas do sul e
## varanda.
func next_corner() -> void:
	var start := _wing()
	while _wing() in [-1, start]:
		if _wing() == -1:
			start = -1
		await game.next_frame()


## A parte da casa onde o jogador está, de 0 a 4, ou -1.
func _wing() -> int:
	return game.house.wing_at(game.player.global_position)


# --- Os tempos ------------------------------------------------------------------

## Na tela preta: o corpo do boneco, e a casa na noite em que ela sumiu.
func stage() -> void:
	_become_the_doll()
	_undo_tonight()
	for item in NOT_YET:
		hide_item(item)
	for i in 4:
		hide_item("CrateModel%d" % i)
	put("altar", "altar_early", _house.get_node("AltarModel").position, game.house.facing("altar"))
	hide_item("KidsFutonFolded")
	_show_item("KidsFuton")
	put("futon", "futon", _second_futon(0.0, -0.05), game.house.facing("kids_futon", -0.06))
	_put_door("door_kids", "door_kids_parents", -1.0)
	# Na casa japonesa é a única porta do quarto deles: só se fecha quando eles chegam.
	if not is_new_house():
		_put_door("door_hall", "door_parents", -1.0)
	_own_lamps()
	_outside.unit_size = 6.0
	_outside.bus = Game.WORLD_BUS
	add_child(_outside)
	_outside.position = game.house.at("garden", Vector3(0.0, 1.5, 0.0))
	change(game.tv_sound, "volume_db", -18.0)
	change(game.tv_sound, "playing", true)
	_show_item("TvScreen")
	change(_light("Tv"), "visible", true)
	set_lights("night", 0.0)


## Eles chegaram. Tudo se acende, e a porta do quarto deles se fecha.
func parents_home() -> void:
	set_lights("home", 0.0)
	if is_new_house():
		_put_door("door_hall", "door_parents", -1.0)
	_light_under("door_kids", true)
	_light_under("door_hall", true)
	put("man", "shoes_man", game.house.at("step", Vector3(-0.58, 0.0, 0.48)), game.house.facing("step", 1.15 - PI))
	put("woman", "shoes_woman", game.house.at("step", Vector3(0.45, 0.0, 0.62)), game.house.facing("step", PI - 0.5))


## Uma quina virada: [param year] é a chave de LIGHTS.
func turn_year(year: String) -> void:
	set_lights(year, 5.0)
	match year:
		"home":
			# Dias. A TV já não está ligada.
			later([tv_at], _turn_tv_off)
		"summer":
			later([game.house.at("sewing", Vector3(-0.48, 0.75, 0.17))], put.bind("tea", "tea_cup", game.house.at("sewing", Vector3(-0.46, 0.7, 0.19))))
			later([game.house.at("step", Vector3(-0.58, 0.1, 0.48))], take.bind("man"))
			_show_crate(0)
		"autumn":
			later([game.house.at("clothesline", Vector3(0.025, 1.2, 0.0)), game.house.at("clothesline", Vector3(-0.675, 1.2, 0.0)), game.house.at("clothesline", Vector3(0.725, 1.2, 0.0))], _show_item.bind("Clothesline"))
			later([game.house.at("sewing", Vector3(-0.46, 0.75, 0.19))], take.bind("tea"))
		"winter":
			later(_drawing_points(), _take_drawings_down)
			later([_second_futon(0.2, -0.05), _second_futon(0.2, -0.7)], take.bind("futon"))
			_show_crate(2)
		"years":
			later([game.house.at("cushion", Vector3(0.0, 0.15, 0.0)), game.house.at("altar", Vector3(0.0, 0.9, 0.2))], _change_altar)
			later([game.house.at("door_parents", Vector3(0.0, 1.0, 0.0))], _open_door.bind("door_hall"))
			later([game.house.at("door_kids_parents", Vector3(0.0, 1.0, 0.0))], _open_door.bind("door_kids"))
			_show_crate(1)
			_show_crate(3)
		"empty":
			later([game.house.at("lantern", Vector3(0.0, 0.9, 0.0))], change.bind(_light("Lantern"), "light_color", NONE))
			later(_box_points(), _put_boxes)
		"nobody":
			for item: String in ["LowTableModel", "BasketModel", "WashtubModel", "ParentsFuton", "Clothesline", "TubWater"]:
				later([(_house.get_node(item) as Node3D).global_position + Vector3.UP * 0.4], hide_item.bind(item))
			later(_box_points(), take.bind("boxes"))
			later([game.house.at("cushion", Vector3(0.0, 0.15, 0.0))], _clear_cushion)


## A casa desta noite, com a TV ligada e o monitor aceso: alguém voltou. Na tela preta.
func today() -> void:
	_waiting.clear()
	_give_back(_kept)
	for thing: Node in _things.values():
		thing.queue_free()
	_things.clear()
	weather("")
	_undo_tonight()
	_own_lamps()
	_show_item("TvScreen")
	_show_item("ComputerScreen")
	change(_light("Tv"), "visible", true)
	change(game.tv_sound, "volume_db", -14.0)
	change(game.tv_sound, "playing", true)
	set_lights("today", 0.0)


## Acende só as luzes de [param year], em [param seconds]. As de um cômodo à vista mudam
## depois, quando ninguém olha.
func set_lights(year: String, seconds: float) -> void:
	var look: Array = LIGHTS[year]
	if _light_tween != null:
		_light_tween.kill()
	if seconds <= 0.0:
		game.set_light(look[0], look[1])
		_environment().ambient_light_color = look[2]
	else:
		_light_tween = create_tween().set_parallel()
		_light_tween.tween_property(game, "room_light", look[0], seconds)
		_light_tween.tween_property(game, "ambient_light", look[1], seconds)
		_light_tween.tween_property(_environment(), "ambient_light_color", look[2], seconds)
	arms.dim(0.05 + 0.13 * look[1])
	var powers: Dictionary = look[3].merged(NEW_HOUSE_LAMPS.get(year, {}), true) if is_new_house() else look[3]
	for lamp: String in _lamps:
		var power: float = powers.get(lamp, 0.0)
		if seconds <= 0.0:
			light(lamp, power)
		else:
			later([_light(lamp).global_position], light.bind(lamp, power))


## A luz de um cômodo e a luminária dela. Zero apaga.
func light(lamp: String, power: float) -> void:
	_light(lamp).visible = power > 0.0
	_light(lamp).light_color = _lamps[lamp].color * power
	if _lamps[lamp].paper != null:
		_lamps[lamp].paper.emission = Color(1.0, 0.86, 0.62) * minf(power, 1.0)


## O tempo no jardim: "petals", "rain", "snow" ou "" (nada). Quem já caía termina de cair.
func weather(kind: String) -> void:
	if _season != null:
		_season.emitting = false
		var last := _season.create_tween()
		last.tween_interval(_season.lifetime + 0.5)
		last.tween_callback(_season.queue_free)
		_season = null
	if kind.is_empty():
		return
	const LOOK := {
		# [quantos, vida, queda, desvio em graus, tamanho, cor]
		"petals": [220, 8.0, 0.5, 28.0, Vector2(0.032, 0.022), Color(0.85, 0.62, 0.68)],
		"rain": [420, 0.55, 7.0, 3.0, Vector2(0.004, 0.16), Color(0.45, 0.52, 0.65)],
		"snow": [1100, 8.0, 0.55, 22.0, Vector2(0.026, 0.024), Color(0.8, 0.85, 0.95)],
	}
	var look: Array = LOOK[kind]
	var garden := game.house.garden
	var half := garden.size / 2.0
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(half.x, 0.1, half.y)
	process.direction = Vector3.DOWN
	process.spread = look[3]
	process.initial_velocity_min = look[2] * 0.8
	process.initial_velocity_max = look[2] * 1.2
	process.gravity = Vector3.ZERO
	var flake := QuadMesh.new()
	flake.size = look[4]
	var material := StandardMaterial3D.new()
	material.albedo_color = look[5]
	material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if kind == "rain" else BaseMaterial3D.BILLBOARD_ENABLED
	material.emission_enabled = true
	material.emission = look[5] * 0.12
	if kind != "rain":
		material.albedo_texture = _soft_dot()
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flake.material = material
	_season = GPUParticles3D.new()
	_season.amount = look[0]
	_season.lifetime = look[1]
	_season.process_material = process
	_season.draw_pass_1 = flake
	_season.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_season.visibility_aabb = AABB(Vector3(-half.x - 0.4, -4.5, -half.y - 0.4), Vector3(garden.size.x + 0.8, 5.0, garden.size.y + 0.8))
	add_child(_season)
	_season.position = Vector3(garden.get_center().x, 3.7, garden.get_center().y)


func _soft_dot() -> Texture2D:
	var fade := Gradient.new()
	fade.offsets = [0.35, 1.0]
	fade.colors = [Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)]
	var dot := GradientTexture2D.new()
	dot.width = 16
	dot.height = 16
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	dot.gradient = fade
	return dot


## O som de lá de fora, no lugar do anterior.
func outside(stream: AudioStream, volume: float) -> void:
	if _outside_tween != null:
		_outside_tween.kill()
	_outside_tween = create_tween()
	_outside_tween.tween_property(_outside, "volume_db", -50.0, 0.7)
	_outside_tween.tween_callback(func() -> void:
		_outside.stream = stream
		_outside.play())
	_outside_tween.tween_property(_outside, "volume_db", volume, 1.2)


# --- Coisas ---------------------------------------------------------------------

## Põe um modelo que só existe nestes anos. take() o leva embora.
func put(id: String, file: String, spot: Vector3, yaw := 0.0, size := 1.0) -> Node3D:
	take(id)
	var item: Node3D = load("res://assets/furniture/%s.glb" % file).instantiate()
	add_child(item)
	item.global_position = spot
	item.rotation.y = yaw
	item.scale = Vector3.ONE * size
	_things[id] = item
	return item


func take(id: String) -> void:
	if _things.has(id):
		_things[id].queue_free()
		_things.erase(id)


func has(id: String) -> bool:
	return _things.has(id)


func hide_item(item: String) -> void:
	_set_item(item, false)


func _show_item(item: String) -> void:
	_set_item(item, true)


func _set_item(item: String, value: bool) -> void:
	change(_house.get_node(item), "visible", value)
	if BODIES.has(item):
		change(_house.get_node(BODIES[item]), "collision_layer", int(value))


func _show_crate(number: int) -> void:
	later([(_house.get_node("Crate%d" % number) as Node3D).global_position], _show_item.bind("CrateModel%d" % number))


## Um desenho volta para a parede, no lugar de sempre. O último devolve a parede inteira.
func hang_drawing() -> void:
	_sheets[drawings_up].visible = true
	drawings_up += 1
	if drawings_up == _sheets.size():
		change(_house.get_node("Drawings"), "visible", true)
		take("drawings")
		take("drawings_box")


## Folha solta com o desenho [param number], de 0 a 3.
func drawing_sheet(number: int) -> MeshInstance3D:
	var sheet := MeshInstance3D.new()
	var paper := QuadMesh.new()
	paper.size = Vector2(0.27, 0.21)
	sheet.mesh = paper
	var material := StandardMaterial3D.new()
	material.albedo_texture = load("res://assets/furniture/wall_drawings_kid_drawings.png")
	material.uv1_scale = Vector3(0.25, 1.0, 1.0)
	material.uv1_offset = Vector3(0.25 * number, 0.0, 0.0)
	material.roughness = 0.9
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	sheet.material_override = material
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sheet


func _drawing_points() -> Array[Vector3]:
	var points: Array[Vector3] = [game.house.at("drawings", _drawings_box() + Vector3(0.0, 0.3, 0.02))]
	for spot in DRAWINGS:
		points.append(game.house.at("drawings", Vector3(spot.x, spot.y, 0.03)))
	return points


func _take_drawings_down() -> void:
	drawings_up = 0
	change(_house.get_node("Drawings"), "visible", false)
	var wall := Node3D.new()
	add_child(wall)
	wall.position = game.house.at("drawings")
	wall.rotation.y = game.house.facing("drawings")
	_things.drawings = wall
	var box := put("drawings_box", "carton", game.house.at("drawings", _drawings_box()), game.house.facing("drawings", 0.2 - PI / 2.0), 0.75)
	_sheets.clear()
	for i in DRAWINGS.size():
		var sheet := drawing_sheet(i)
		wall.add_child(sheet)
		sheet.position = Vector3(DRAWINGS[i].x, DRAWINGS[i].y, 0.004)
		sheet.rotation.z = -DRAWINGS[i].z
		sheet.visible = false
		_sheets.append(sheet)
	var loose := drawing_sheet(1)
	box.add_child(loose)
	loose.position = Vector3(0.02, 0.515, 0.03)
	loose.rotation = Vector3(-PI / 2.0 + 0.03, 0.0, 0.5)


## Onde fica a caixa dos desenhos. Na japonesa, a escrivaninha ocupa o lado esquerdo.
func _drawings_box() -> Vector3:
	return Vector3(0.4, 0.0, 0.265) if is_new_house() else Vector3(-0.77, 0.0, 0.265)


## O pai entra no altar. O outro retrato fica deitado na almofada.
func _change_altar() -> void:
	take("altar")
	change(_house.get_node("AltarModel"), "visible", true)
	put("photo", "photo_down", game.house.at("cushion", Vector3(0.03, 0.098, 0.03)), game.house.facing("cushion", 0.35))


func _clear_cushion() -> void:
	take("photo")
	hide_item("Cushion")


func _put_boxes() -> void:
	var group := Node3D.new()
	add_child(group)
	_things.boxes = group
	# Na casa japonesa o quarto é menor: empilhadas no canto, fora da passagem.
	var spots: Array[Vector3] = [Vector3(1.05, 0.0, 1.75), Vector3(1.58, 0.0, 1.7), Vector3(1.3, 0.5, 1.73)]
	if is_new_house():
		spots = [Vector3(0.4, 0.0, 1.32), Vector3(0.4, 0.0, 0.8), Vector3(0.4, 0.5, 1.06)]
	for entry: Array in [["carton", spots[0], 0.1], ["carton", spots[1], -0.12], ["crate", spots[2], 0.3]]:
		var box: Node3D = load("res://assets/furniture/%s.glb" % entry[0]).instantiate()
		group.add_child(box)
		box.global_position = game.house.at("guest_room", entry[1])
		box.rotation.y = game.house.facing("guest_room", entry[2])
		_solid(box, Vector3(0.0, 0.25, 0.0), Vector3(0.5, 0.5, 0.5))


func _box_points() -> Array[Vector3]:
	if is_new_house():
		return [game.house.at("guest_room", Vector3(0.4, 0.3, 1.3)), game.house.at("guest_room", Vector3(0.4, 0.7, 0.8))]
	return [game.house.at("guest_room", Vector3(1.1, 0.3, 1.7)), game.house.at("guest_room", Vector3(1.5, 0.7, 1.4))]


## O futon do outro filho, ao lado do dela. Na japonesa, do lado esquerdo não há armário.
func _second_futon(height: float, along: float) -> Vector3:
	return game.house.at("kids_futon", Vector3(-1.15 if is_new_house() else 1.15, height, along))


func _turn_tv_off() -> void:
	change(game.tv_sound, "playing", false)
	hide_item("TvScreen")
	change(_light("Tv"), "visible", false)


# --- As portas do quarto dos pais -------------------------------------------------

## Porta fechada com um risco de luz no chão. [param side]: de que lado se vê a luz.
func _put_door(id: String, place: String, side: float) -> void:
	var door := put(id, "fusuma", game.house.at(place), game.house.facing(place))
	_solid(door, Vector3(0.0, 0.975, 0.0), Vector3(0.96, 1.95, 0.05))
	var glow := Node3D.new()
	glow.name = "Glow"
	glow.visible = false
	door.add_child(glow)
	var strip := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.90, 0.014, 0.03)
	var material := StandardMaterial3D.new()
	material.albedo_color = NONE
	material.emission_enabled = true
	material.emission = WARM
	material.emission_energy_multiplier = 2.2
	mesh.material = material
	strip.mesh = mesh
	strip.position.y = 0.008
	glow.add_child(strip)
	var spill := OmniLight3D.new()
	spill.light_color = WARM
	spill.light_energy = 0.7
	spill.omni_range = 1.1
	spill.position = Vector3(0.0, 0.06, 0.13 * side)
	glow.add_child(spill)


func _light_under(id: String, value: bool) -> void:
	if _things.has(id):
		_things[id].get_node("Glow").visible = value


## Apaga a luz do quarto deles, vista por baixo da porta.
func parents_sleep() -> void:
	_light_under("door_kids", false)
	_light_under("door_hall", false)
	light("Parents", 0.0)


func _open_door(id: String) -> void:
	take(id)


func _solid(parent: Node3D, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	body.position = at


# --- Preparo --------------------------------------------------------------------

func _become_the_doll() -> void:
	var player := game.player
	for entry: Array in [
		[game, "has_phone", false], [game, "echo_steps", false], [game, "can_hide", false], [game, "must_stay_hidden", false],
		[game, "hideout", null], [game, "mood", Game.Mood.SAFE], [game, "room_light", game.room_light], [game, "ambient_light", game.ambient_light],
		[game.phone, "visible", false], [game.drone, "playing", false], [player.camera, "fov", player.camera.fov],
		[player, "eye_height", DOLL_EYES], [player, "speed", DOLL_SPEED],
		[player.get_node("Steps"), "stream", DollEyesSound.cloth_steps()], [player.get_node("Steps"), "volume_db", -17.0],
		[_environment(), "ambient_light_color", _environment().ambient_light_color],
	]:
		change(entry[0], entry[1], entry[2], _kept_body)
	# Os pontos de hoje falam de hoje. Voltam todos juntos no fim.
	var none: Array[Dictionary] = []
	change(game, "_spots", none, _kept_body)
	game.doll.vanish()
	arms = DollArms.new()
	arms.player = player
	player.camera.add_child(arms)


## Tira da casa o que os capítulos puseram: o corredor sem fim, o arroz, os escritos.
func _undo_tonight() -> void:
	var maze: Node3D = _house.get_node("Maze")
	change(_house, "changed", false)
	change(maze, "visible", false)
	for wall in maze.get_children():
		change(wall.get_node("Body"), "collision_layer", 0)
	for holder: Node in [game, _house]:
		for node in holder.get_children():
			# A casa japonesa também é posta em tempo de jogo: ela fica.
			if node is Node3D and node.owner == null and node not in [self, _house] and node is not AudioStreamPlayer3D:
				change(node, "visible", false)


## Cada luminária com o seu papel, para acender e apagar sozinha.
func _own_lamps() -> void:
	_lamps.clear()
	for lamp: Light3D in _house.get_node("Lights").get_children():
		if lamp is not OmniLight3D or lamp.name in ["Tv", "Lantern"] or lamp.name.begins_with("Hall"):
			continue
		var name_here := String(lamp.name)
		var paper: MeshInstance3D = _house.get_node_or_null("PaperLamp" if name_here == "Kitchen" else "PaperLamp_" + name_here)
		var own: StandardMaterial3D = null
		if paper != null:
			own = paper.material_override.duplicate()
			own.emission_energy_multiplier = 1.4
			change(paper, "material_override", own)
		change(lamp, "visible", false)
		change(lamp, "light_color", lamp.light_color)
		_lamps[name_here] = {"paper": own, "color": WARM.lerp(lamp.light_color, 0.25)}


func _light(lamp: String) -> Light3D:
	return _house.get_node("Lights/" + lamp)


func _environment() -> Environment:
	return (game.get_node("WorldEnvironment") as WorldEnvironment).environment
