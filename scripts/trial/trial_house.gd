extends Node3D
## Casa de teste: só para andar e sentir a planta. Sem boneco, sem susto e sem
## história; nada do jogo depende dela. Ver docs/casa-japonesa.md.
## Uso: godot --path . res://scenes/trial_house.tscn
##
## A planta é a de uma casa de Tóquio do século XIX: Morse, "Japanese Homes and Their
## Surroundings", fig. 98 (domínio público). Medidas em meio ken (0,91 m, a largura de
## um tatame): _at(x, y) leva da planta para o mundo. x cresce para leste e y para o
## sul, onde ficam a varanda e o jardim. A porta da frente fica ao norte.

const HALF_KEN := 0.91
const DOOR_TOP := 1.8
const CEILING := 2.4
const GROUND := -0.45
const GENKAN_FLOOR := -0.3
const MOON_WAY := Vector3(-0.35, -0.42, -1.0)
## Luz ambiente com as lâmpadas acesas e apagadas.
const LIT_AMBIENT := 0.55
const DARK_AMBIENT := 0.24
const BUS := "Trial"
const HINT := "Ande pela casa.\n\n[L] acender e apagar as luzes     [F] lanterna     [R] recomeçar     [Esc] sair"
## Lâmpadas de teto: [x, y, alcance].
const LAMPS := [
	[3.0, -5.0, 3.5], [3.0, -2.4, 4.0], [0.5, -4.5, 4.5], [0.0, -1.5, 5.0], [5.5, -1.5, 4.5], [6.0, -4.4, 5.0],
	[9.5, -4.5, 4.5], [12.0, -4.5, 3.5], [9.3, -2.0, 3.5], [8.6, -0.5, 2.5], [2.0, 2.0, 5.5], [6.0, 2.0, 5.5],
	[10.0, 2.0, 5.5], [13.0, 1.0, 3.0], [14.8, 2.5, 2.0], [-1.75, 5.7, 2.5],
]

var player: Player
var is_lit := true
## Tudo o que cobre a casa, para o teste fotografar a planta de cima.
var roof := Node3D.new()

var _phone: SpotLight3D
var _environment: Environment
var _tv_light: OmniLight3D
var _tree: Node3D
var _hint: Label
var _lamps: Array[OmniLight3D] = []
var _lamp_paper := StandardMaterial3D.new()
var _time := 0.0
var _until_settle := 14.0
var _until_drip := 3.0
var _until_cricket := 5.0
## [área no chão, tipo de chão].
var _zones: Array[Array] = []

var _plaster := _surface(Color(0.46, 0.42, 0.34), 0.95, 0)
var _wood := _surface(Color(0.2, 0.115, 0.07), 0.65, 1)
var _plank := _surface(Color(0.3, 0.19, 0.115), 0.5, 3)
var _tatami := _make_tatami()
var _mat_edge := _surface(Color(0.07, 0.075, 0.06), 1.0, 6)
var _boards := _surface(Color(0.24, 0.17, 0.11), 0.85, 3)
var _tile := _surface(Color(0.4, 0.48, 0.48), 0.3, 4)
var _stone := _surface(Color(0.34, 0.35, 0.35), 0.95, 5)
var _soil := _surface(Color(0.12, 0.14, 0.09), 1.0, 5)
var _door_paper := _surface(Color(0.42, 0.39, 0.32), 1.0, 6)
var _ceramic := _surface(Color(0.5, 0.52, 0.52), 0.3, 7)
var _shoji_paper := _make_shoji_paper()


func _ready() -> void:
	Settings.load_all()
	Settings.apply(get_tree().root)
	add_child(roof)
	_make_night()
	_make_floors()
	_make_walls()
	_make_garden()
	_furnish()
	_make_lights()
	_make_player()
	_make_ui()
	_make_sounds()
	set_lit(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	_time += delta
	_tv_light.light_energy = randf_range(0.75, 1.15) * (0.4 if is_lit else 1.0)
	_tree.rotation = Vector3(sin(_time * 0.9) * 0.018, 0.4, sin(_time * 0.63 + 1.0) * 0.025)
	_hint.modulate.a = move_toward(_hint.modulate.a, 1.0 if _time < 12.0 else 0.0, delta)
	_sing(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("light"):
		_phone.visible = not _phone.visible
	elif event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			get_tree().quit()
		elif event.physical_keycode == KEY_L:
			set_lit(not is_lit)


func set_lit(value: bool) -> void:
	is_lit = value
	_environment.ambient_light_energy = LIT_AMBIENT if value else DARK_AMBIENT
	_lamp_paper.emission_energy_multiplier = 0.9 if value else 0.0
	for light in _lamps:
		light.visible = value


# --- Planta -----------------------------------------------------------------

func _at(x: float, y: float, height := 0.0) -> Vector3:
	return Vector3(x * HALF_KEN, height, y * HALF_KEN)


func _make_floors() -> void:
	const TATAMI := StepSounds.Floor.TATAMI
	const WOOD := StepSounds.Floor.WOOD
	const TILE := StepSounds.Floor.TILE
	_floor(2, 4, -6, -4.6, _stone, TILE, GENKAN_FLOOR)
	_floor(2, 4, -4.6, -4, _plank, WOOD)
	_mats(2, -4, ["AA", "BB", "CC"])
	_floor(2, 4, -1, 0, _plank, WOOD)
	_mats(-1, -6, ["AAB", "CDB", "CEE"])
	_floor(-2, -1, -6, -3, _plank, WOOD)
	_mats(-2, -3, ["ABBC", "ADDC", "EEFF"])
	_mats(4, -3, ["AAB", "CDB", "CEE"])
	_floor(7, 8, -3, -1, _plank, WOOD)
	_floor(4, 8, -6, -3, _plank, WOOD)
	_mats(8, -6, ["AAB", "CDB", "CEE"])
	_floor(11, 13, -6, -3, _plank, WOOD)
	_floor(8, 11, -3, -1, _tile, TILE)
	_floor(7, 11, -1, 0, _plank, WOOD)
	for x in [0, 4, 8]:
		_mats(x, 0, ["AABB", "CDDE", "CFFE", "GGHH"])
	_floor(-1, 0, 0, 4, _wood, WOOD)
	_floor(12, 14, 0, 4, _plank, WOOD)
	_floor(-1, 14, 4, 5, _plank, WOOD)
	_floor(14, 15.6, 2, 3, _tile, TILE)
	_floor(-2.5, -1, 4, 5, _plank, WOOD)
	_floor(-2.5, -1, 5, 6.5, _tile, TILE)
	_cover(-2.1, 13.1, -6.1, 0)
	_cover(-1.1, 14.1, 0, 5.8)
	_cover(14.1, 15.7, 1.9, 4.1)
	_cover(-2.6, -1.1, 3.9, 6.6)


func _make_walls() -> void:
	# Fachada e entrada: porta ao norte, estrado de madeira e a sala de receber.
	_wall_at(true, -6, -2, 2)
	_wall_at(true, -6, 2, 4, [[2.1, 3.9]], GENKAN_FLOOR)
	_wall_at(true, -6, 4, 13)
	_wall_at(false, 2, -6, -4, [], GENKAN_FLOOR)
	_wall_at(false, 4, -6, -4, [], GENKAN_FLOOR)
	_strip(self, true, -4.6 * HALF_KEN, 2 * HALF_KEN, 4 * HALF_KEN, GENKAN_FLOOR, 0.0, 0.06, _wood, false)
	_box(self, _at(3, -4.85, -0.225), Vector3(1.2, 0.15, 0.34), _stone, false)
	_ramp(_at(3, -4.6), _at(3, -5.3, GENKAN_FLOOR), 1.7)
	_fusuma(true, -4, 2, 4, [1])
	_fusuma(false, 2, -4, -3, [], true)
	_fusuma(false, 2, -3, -1, [1])
	_wall_at(false, 2, -1, 0)
	_wall_at(false, 4, -4, -3, [[-3.95, -3.1]])
	_fusuma(false, 4, -3, -1, [0])
	_wall_at(false, 4, -1, 0)
	_beam(true, -1, 2, 4)
	# Escritório e quarto dos pais, a oeste, com um armário embutido entre os dois.
	_wall_at(false, -2, -6, 0)
	_fusuma(false, -1, -5, -3, [])
	_wall_at(false, -1, -6, -5)
	_wall_at(true, -5, -2, -1)
	_fusuma(true, -3, -2, -1, [])
	_wall_at(true, -3, -1, 2)
	_wall_at(true, 0, -2, 2)
	# Sala da família e cozinha: papel entre as duas, armário embutido a leste.
	_fusuma(true, -3, 4, 7, [1])
	_wall_at(true, -3, 7, 8)
	_fusuma(false, 7, -3, -1, [])
	_wall_at(true, -1, 7, 8)
	_wall_at(false, 7, -1, 0, [[-0.9, -0.1]])
	_wall_at(false, 8, -6, -1, [[-4.4, -3.5]])
	# Costura, depósito e, atrás da sala, vestiário e banho.
	_wall_at(false, 11, -6, 0, [[-4.9, -4.0]])
	_wall_at(false, 13, -6, -3)
	_wall_at(true, -3, 8, 13)
	_wall_at(true, -1, 8, 11, [[8.1, 9.0]], 0.0, _plaster)
	for side: Array in [[true, -2.94, 8, 11], [false, 8.06, -3, -1], [false, 10.94, -3, -1]]:
		_strip(self, side[0], side[1] * HALF_KEN, side[2] * HALF_KEN, side[3] * HALF_KEN, 0.0, 1.3, 0.03, _tile, false)
	# As três salas do sul, abertas umas para as outras e para a varanda.
	_fusuma(true, 0, 2, 4, [1])
	_fusuma(true, 0, 4, 6, [1])
	_wall_at(true, 0, 6, 12, [[8.1, 9.0]])
	_fusuma(false, 4, 0, 4, [1, 2], false, true)
	_fusuma(false, 8, 0, 4, [2], false, true)
	_wall_at(false, -1, 0, 4)
	_wall_at(true, 0, -1, 0)
	_wall_at(true, 4, -1, 0)
	_shoji(true, 4, 0, 4, [2])
	_shoji(true, 4, 4, 8, [1])
	_shoji(true, 4, 8, 12, [3])
	# Leste: quartinho da roupa, armário das crianças e o braço da varanda.
	_wall_at(false, 12, 0, 2, [[0.6, 1.5]])
	_fusuma(false, 12, 2, 4, [])
	_wall_at(false, 13, 2, 4)
	_wall_at(true, 4, 12, 13)
	_wall_at(true, 2, 12, 14, [[13.1, 13.9]])
	_wall_at(true, 0, 12, 14)
	_wall_at(false, 14, 0, 4, [[2.1, 2.9]])
	_wall_at(true, 2, 14, 15.6)
	_wall_at(true, 3, 14, 15.6)
	_wall_at(false, 15.6, 2, 3)
	# Oeste: o outro sanitário, depois da pia.
	_wall_at(false, -1, 4, 5, [[4.1, 4.9]])
	_wall_at(true, 4, -2.5, -1)
	_wall_at(false, -2.5, 4, 6.5)
	_wall_at(true, 5, -2.5, -1, [[-2.1, -1.3]])
	_wall_at(false, -1, 5, 6.5)
	_wall_at(true, 6.5, -2.5, -1)
	# Varanda: vidro para o jardim.
	_glass(true, 5, -1, 14)
	_glass(false, 14, 4, 5)
	# Folhas das portas estreitas, abertas ao lado do vão.
	for leaf: Array in [[true, -0.93, 9.5], [true, 0.07, 9.5], [false, 8.07, -4.9], [false, 10.93, -5.4], [false, 4.07, -4.45], [false, 13.93, 3.4]]:
		var middle: float = leaf[2] * HALF_KEN
		_strip(self, leaf[0], leaf[1] * HALF_KEN, middle - 0.42, middle + 0.42, 0.02, DOOR_TOP - 0.02, 0.03, _wood, false)
	for window: Array in [[true, -5.95, -0.3, 1.5], [true, -5.95, 8.6, 10.4], [false, -1.95, -2.4, -0.6]]:
		_window(window[0], window[1], window[2], window[3])


func _make_garden() -> void:
	_box(self, Vector3(6.0, GROUND - 0.1, 2.0), Vector3(44.0, 0.2, 44.0), _soil)
	_box(self, Vector3(6.0, 0.45, 12.5), Vector3(30.0, 1.8, 0.08), _boards, false)
	for x: float in [-8.0, 20.0]:
		_box(self, Vector3(x, 0.45, 4.0), Vector3(0.08, 1.8, 17.0), _boards, false)
	_tree = _model("tree", Vector3(7.6, GROUND, 8.2), 0.4, self, false)
	_model("tree", Vector3(1.0, GROUND, 9.6), 2.3, self, false)
	_model("stone_lantern", Vector3(4.2, GROUND, 7.6), 0.0, self, false)
	_box(self, Vector3(5.4, -0.2, 5.0), Vector3(1.1, 0.3, 0.45), _stone, false)
	for i in 6:
		_box(self, Vector3(5.4 + 0.25 * (i % 2), GROUND + 0.02, 5.8 + i * 0.8), Vector3(0.5, 0.06, 0.42), _stone, false)


# --- Móveis -----------------------------------------------------------------

func _furnish() -> void:
	# Entrada.
	_model("front_door", _at(3, -5.95, GENKAN_FLOOR), 0.0)
	_box(self, _at(2.22, -5.35, 0.05), Vector3(0.28, 0.7, 0.95), _wood)
	_model("shoes_man", _at(2.95, -5.35, GENKAN_FLOOR), PI, self, false)
	_model("shoes_woman", _at(3.25, -5.35, GENKAN_FLOOR), PI, self, false)
	_model("shoes_child", _at(3.52, -5.3, GENKAN_FLOOR), 0.12, self, false)
	_cupboard(_at(2.32, -0.5), PI / 2.0)
	_model("telephone", _at(2.32, -0.5, 1.0), PI / 2.0, self, false)
	# Escritório.
	_model("computer", _at(0.5, -5.55), 0.0)
	_model("bookshelf", _at(1.7, -5.0), -PI / 2.0)
	# Pais.
	_cupboard(_at(-1.2, -0.32), PI)
	_model("wardrobe", _at(0.6, -0.52), PI)
	_model("futon_folded", _at(-1.35, -2.3), PI / 2.0, self, false)
	# Sala da família.
	_model("tv", _at(4.6, -0.6), PI * 0.75)
	_model("low_table", _at(5.6, -1.6), 0.0)
	for spot: Array in [[5.6, -2.45, 0.1], [6.45, -1.6, 1.5], [5.7, -0.75, 3.2]]:
		_model("cushion", _at(spot[0], spot[1]), spot[2], self, false)
	# Cozinha.
	_model("counter", _at(5.75, -5.6), 0.0)
	_model("fridge", _at(4.45, -4.6), PI / 2.0)
	_cupboard(_at(7.7, -5.1), -PI / 2.0)
	_model("calendar", _at(7.5, -2.0, 1.5) + Vector3(0.0, 0.0, -0.98), PI, self, false)
	# Costura e depósito.
	_model("sewing", _at(9.5, -5.55), 0.0)
	_model("mannequin", _at(10.5, -5.4), -0.4)
	for spot: Array in [["crate", 12.6, -5.6, 0.0], ["carton", 12.6, -5.6, 0.5], ["carton", 12.0, -5.6, 0.0], ["crate", 12.6, -4.9, 0.0]]:
		_model(spot[0], _at(spot[1], spot[2], spot[3]), 0.06)
	_model("wardrobe", _at(12.2, -3.5), PI)
	# Vestiário e banho.
	_model("washer", _at(10.45, -0.5), -PI / 2.0)
	var tub := _model("ofuro", _at(10.4, -2.24), -PI / 2.0, self, false)
	tub.scale = Vector3(0.72, 1.15, 0.72)
	_solid(self, _at(10.4, -2.24, 0.29), Vector3(0.98, 0.58, 1.27))
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.02, 0.03, 0.035)
	water.roughness = 0.05
	_box(self, _at(10.4, -2.24, 0.385), Vector3(0.89, 0.02, 1.18), water, false)
	_box(self, _at(9.4, -2.6, 0.13), Vector3(0.28, 0.26, 0.2), _wood, false)
	# Visitas: quase vazia. Tokonoma com rolo e vaso, e as prateleiras ao lado.
	_box(self, _at(-0.5, 3, 0.05), Vector3(0.88, 0.1, 1.8), _wood)
	_box(self, _at(0, 2, 1.2), Vector3(0.12, 2.4, 0.12), _wood)
	_strip(self, false, 0.0, 0.0, 4 * HALF_KEN, 1.95, CEILING, 0.08, _plaster, false)
	_strip(self, false, -0.45 * HALF_KEN, 2 * HALF_KEN - 0.02, 2 * HALF_KEN + 0.02, 0.0, CEILING, 0.8, _plaster)
	_box(self, _at(-0.93, 3, 1.15), Vector3(0.012, 1.25, 0.42), _door_paper, false)
	for height: float in [0.52, 1.78]:
		_box(self, _at(-0.93, 3, height), Vector3(0.03, 0.03, 0.5), _wood, false)
	var ink := Label3D.new()
	ink.text = "待"
	ink.font_size = 110
	ink.pixel_size = 0.0026
	ink.outline_size = 0
	ink.modulate = Color(0.03, 0.025, 0.02)
	ink.shaded = true
	ink.position = _at(-0.92, 3, 1.3)
	ink.rotation.y = PI / 2.0
	add_child(ink)
	_box(self, _at(-0.6, 3.5, 0.22), Vector3(0.12, 0.24, 0.12), _ceramic, false)
	_box(self, _at(-0.55, 1, 0.22), Vector3(0.7, 0.44, 1.7), _wood)
	_box(self, _at(-0.65, 0.62, 1.05), Vector3(0.5, 0.03, 1.1), _wood, false)
	_box(self, _at(-0.65, 1.35, 1.3), Vector3(0.5, 0.03, 1.1), _wood, false)
	_model("low_table", _at(2, 2), PI / 2.0)
	for x: float in [1.1, 2.9]:
		_model("cushion", _at(x, 2), PI / 2.0, self, false)
	# Altar, virado para o sul.
	_model("altar", _at(7.1, 0.42), 0.0)
	_model("cushion", _at(7.1, 1.5), 0.0, self, false)
	# Crianças.
	_model("kids_desk", _at(10.3, 0.42), 0.0)
	_model("futon", _at(10.7, 2.7), 0.0, self, false)
	_model("wall_drawings", _at(11.3, 0.07), 0.0, self, false)
	# Roupa.
	_model("washtub", _at(13.5, 0.45), 0.0)
	_model("laundry_basket", _at(12.5, 0.42), 0.0)
	# Os dois sanitários, com os chinelos só deles.
	_toilet(_at(15.0, 2.5), -PI / 2.0)
	_toilet(_at(-1.7, 6.0), PI)
	_box(self, _at(-2.2, 4.3, 0.4), Vector3(0.4, 0.8, 0.4), _wood)
	_box(self, _at(-2.2, 4.3, 0.83), Vector3(0.36, 0.06, 0.36), _ceramic, false)


func _toilet(at: Vector3, yaw: float) -> void:
	var holder := Node3D.new()
	add_child(holder)
	holder.position = at
	holder.rotation.y = yaw
	_box(holder, Vector3(0.0, 0.03, 0.0), Vector3(0.3, 0.06, 0.62), _ceramic, false)
	_box(holder, Vector3(0.0, 0.062, 0.02), Vector3(0.17, 0.004, 0.46), _soil, false)
	_box(holder, Vector3(0.0, 0.12, -0.27), Vector3(0.28, 0.2, 0.07), _ceramic, false)
	for side: float in [-0.08, 0.08]:
		_box(holder, Vector3(side, 0.02, 0.5), Vector3(0.1, 0.04, 0.25), _door_paper, false)


## Armário de louça baixo, só de caixas: serve para o teste.
func _cupboard(at: Vector3, yaw: float) -> void:
	var holder := Node3D.new()
	add_child(holder)
	holder.position = at
	holder.rotation.y = yaw
	_box(holder, Vector3(0.0, 0.5, 0.0), Vector3(0.9, 1.0, 0.4), _wood)
	for x: float in [-0.22, 0.22]:
		_box(holder, Vector3(x, 0.72, 0.205), Vector3(0.4, 0.42, 0.012), _boards, false)
		_box(holder, Vector3(x, 0.26, 0.205), Vector3(0.4, 0.4, 0.012), _boards, false)


# --- Luz, jogador e som -----------------------------------------------------

func _make_night() -> void:
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.5, 0.62, 0.95)
	moon.light_energy = 0.55
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 30.0
	moon.basis = Basis.looking_at(MOON_WAY)
	add_child(moon)
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load("res://shaders/night_sky.gdshader")
	sky_material.set_shader_parameter("moon_direction", -MOON_WAY.normalized())
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	# Os mesmos valores de tools/build_scenes.gd, com a luz das rodadas.
	var night := Environment.new()
	night.background_mode = Environment.BG_SKY
	night.sky = sky
	night.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	night.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	night.ambient_light_color = Color(0.3, 0.4, 0.6)
	night.ambient_light_energy = DARK_AMBIENT
	night.tonemap_mode = Environment.TONE_MAPPER_ACES
	night.tonemap_exposure = Settings.EXPOSURE * float(Settings.values.brightness)
	night.ssao_enabled = true
	night.ssao_intensity = 2.5
	night.glow_enabled = true
	night.glow_intensity = 0.5
	night.glow_bloom = 0.05
	night.volumetric_fog_enabled = true
	night.volumetric_fog_density = 0.022
	night.volumetric_fog_albedo = Color(0.6, 0.65, 0.7)
	night.volumetric_fog_length = 20.0
	night.volumetric_fog_sky_affect = 0.25
	_environment = night
	var world := WorldEnvironment.new()
	world.environment = night
	add_child(world)


func _make_lights() -> void:
	_lamp_paper.albedo_color = Color(0.5, 0.46, 0.36)
	_lamp_paper.emission_enabled = true
	_lamp_paper.emission = Color(1.0, 0.86, 0.62)
	for spot: Array in LAMPS:
		var shade := _box(self, _at(spot[0], spot[1], 2.12), Vector3(0.26, 0.2, 0.26), _lamp_paper, false)
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var frame := _model("lamp_frame", _at(spot[0], spot[1], 2.12), 0.0, self, false)
		for mesh: MeshInstance3D in frame.find_children("*", "MeshInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lamps.append(_lamp(self, _at(spot[0], spot[1], 1.9), Color(1.0, 0.8, 0.55), 0.9, spot[2]))
	var static_material := ShaderMaterial.new()
	static_material.shader = load("res://shaders/tv_static.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2(0.54, 0.4)
	var screen := MeshInstance3D.new()
	screen.mesh = quad
	screen.material_override = static_material
	screen.basis = Basis(Vector3.UP, PI * 0.75)
	screen.position = _at(4.6, -0.6, 0.7) + screen.basis.z * 0.235
	add_child(screen)
	_tv_light = _lamp(self, screen.position + screen.basis.z * 0.45, Color(0.6, 0.75, 1.0), 1.0, 5.0)
	_lamp(self, _at(7.1, 1.05, 1.1), Color(1.0, 0.2, 0.1), 0.25, 3.0)
	_lamp(self, _at(0.5, -4.9, 1.1), Color(0.35, 0.85, 0.7), 0.35, 3.0)


func _make_player() -> void:
	player = Player.new()
	player.collision_mask = 3
	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.fov = Settings.values.fov
	camera.near = 0.03
	camera.position.y = Player.EYE_HEIGHT
	player.add_child(camera)
	_phone = SpotLight3D.new()
	_phone.light_color = Color(0.85, 0.92, 1.0)
	_phone.light_energy = 3.0
	_phone.spot_range = 8.0
	_phone.spot_angle = 34.0
	_phone.spot_attenuation = 1.1
	_phone.shadow_enabled = true
	_phone.visible = false
	_phone.position = Vector3(0.12, -0.16, 0.0)
	camera.add_child(_phone)
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.24
	capsule.height = 1.6
	shape.shape = capsule
	shape.position.y = 0.8
	player.add_child(shape)
	var steps := AudioStreamPlayer.new()
	steps.name = "Steps"
	steps.volume_db = -16.0
	player.add_child(steps)
	player.position = _at(3.0, -5.3, GENKAN_FLOOR + 0.02)
	player.rotation.y = PI
	add_child(player)
	camera.make_current()


func _make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var film := ColorRect.new()
	var film_material := ShaderMaterial.new()
	film_material.shader = load("res://shaders/film.gdshader")
	film.material = film_material
	film.set_anchors_preset(Control.PRESET_FULL_RECT)
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(film)
	_hint = Label.new()
	_hint.text = HINT
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 22)
	_hint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hint.anchor_top = 0.76
	_hint.modulate.a = 0.0
	layer.add_child(_hint)


func _make_sounds() -> void:
	if AudioServer.get_bus_index(BUS) == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
		var reverb := AudioEffectReverb.new()
		reverb.room_size = 0.45
		reverb.damping = 0.6
		reverb.hipass = 0.2
		reverb.wet = 0.1
		AudioServer.add_bus_effect(AudioServer.bus_count - 1, reverb)
	var jobs: Array[Callable] = [Sfx.tv_static, HouseSounds.wind, HouseSounds.clock, HouseSounds.fridge]
	for ground: StepSounds.Floor in [StepSounds.Floor.TATAMI, StepSounds.Floor.WOOD, StepSounds.Floor.TILE]:
		for i in StepSounds.VERSIONS:
			jobs.append(StepSounds.step.bind(ground))
	for i in 4:
		jobs.append_array([HouseSounds.settle, HouseSounds.cricket, RoundSounds.creak, DollEyesSound.drip])
	Sfx.make_together(jobs)
	_loop(Sfx.tv_static(), _at(4.6, -0.6, 0.8), -20.0, 2.0)
	_loop(HouseSounds.clock(), _at(6.9, -0.9, 1.7), -21.0, 2.5)
	_loop(HouseSounds.fridge(), _at(4.45, -4.6, 0.4), -23.0, 2.0)
	_loop(HouseSounds.wind(), _at(6.0, 7.0, 2.0), -28.0, 6.0)
	(player.get_node("Steps") as AudioStreamPlayer).bus = BUS
	player.stepped.connect(_on_step)
	_on_step()


func _on_step() -> void:
	var ground := _floor_under(player.position)
	(player.get_node("Steps") as AudioStreamPlayer).stream = StepSounds.step(ground)
	if ground == StepSounds.Floor.WOOD and randf() < 0.1:
		_play_at(RoundSounds.creak(), player.position, -16.0)


func _floor_under(at: Vector3) -> StepSounds.Floor:
	for zone in _zones:
		if (zone[0] as Rect2).has_point(Vector2(at.x, at.z)):
			return zone[1]
	return StepSounds.Floor.WOOD


func _sing(delta: float) -> void:
	_until_settle -= delta
	_until_drip -= delta
	_until_cricket -= delta
	if _until_settle <= 0.0:
		_until_settle = randf_range(14.0, 40.0)
		_play_at(HouseSounds.settle(), player.position + Vector3(randf_range(-4.0, 4.0), 2.3, randf_range(-4.0, 4.0)), -23.0)
	if _until_drip <= 0.0:
		_until_drip = randf_range(3.0, 8.0)
		_play_at(DollEyesSound.drip(), _at(10.4, -2.2, 0.4), -14.0)
	if _until_cricket <= 0.0:
		_until_cricket = randf_range(7.0, 25.0)
		_play_at(HouseSounds.cricket(), _at(randf_range(0.0, 12.0), 8.0), -28.0)


func _loop(stream: AudioStream, at: Vector3, volume: float, size: float) -> AudioStreamPlayer3D:
	var source := AudioStreamPlayer3D.new()
	source.stream = stream
	source.volume_db = volume
	source.unit_size = size
	source.bus = BUS
	source.position = at
	add_child(source)
	source.play()
	return source


func _play_at(stream: AudioStream, at: Vector3, volume: float) -> void:
	var source := _loop(stream, at, volume, 4.0)
	source.finished.connect(source.queue_free)


# --- Peças ------------------------------------------------------------------

func _surface(color: Color, roughness: float, kind: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/surface.gdshader")
	material.set_shader_parameter("base_color", color)
	material.set_shader_parameter("base_roughness", roughness)
	material.set_shader_parameter("kind", kind)
	return material


## O tatame do jogo sem as faixas do desenho: aqui cada tatame tem a sua fita.
func _make_tatami() -> ShaderMaterial:
	var material := _surface(Color(0.5, 0.48, 0.29), 0.9, 2)
	var shader := Shader.new()
	shader.code = (material.shader as Shader).code.replace("line(mat_uv.y, 0.035)", "0.0")
	material.shader = shader
	return material


## Papel que deixa passar a luz de trás: a sombra da árvore aparece do lado de dentro.
func _make_shoji_paper() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.5, 0.5, 0.47)
	material.roughness = 1.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.backlight_enabled = true
	material.backlight = Color(0.75, 0.75, 0.7)
	return material


func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material, is_solid := true) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = material
	item.position = at
	parent.add_child(item)
	if is_solid:
		_solid(parent, at, size)
	return item


func _solid(parent: Node3D, at: Vector3, size: Vector3) -> StaticBody3D:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	var body := StaticBody3D.new()
	body.add_child(shape)
	body.position = at
	parent.add_child(body)
	return body


## O degrau visto é de pedra; quem pisa sobe por uma rampa invisível.
func _ramp(top: Vector3, bottom: Vector3, width: float) -> void:
	var along := bottom - top
	var body := _solid(self, Vector3.ZERO, Vector3(width, 0.1, along.length()))
	body.basis = Basis.looking_at(-along.normalized())
	body.position = (top + bottom) / 2.0 - body.basis.y * 0.05


func _slab(parent: Node3D, x0: float, x1: float, z0: float, z1: float, material: Material, y: float) -> void:
	_box(parent, Vector3((x0 + x1) / 2.0, y - 0.1, (z0 + z1) / 2.0), Vector3(x1 - x0, 0.2, z1 - z0), material)


## As peças daqui até _window recebem medidas da planta, em meio ken.
func _floor(x0: float, x1: float, y0: float, y1: float, material: Material, sound: StepSounds.Floor, height := 0.0) -> void:
	_slab(self, x0 * HALF_KEN, x1 * HALF_KEN, y0 * HALF_KEN, y1 * HALF_KEN, material, height)
	_zones.append([Rect2(Vector2(x0, y0) * HALF_KEN, Vector2(x1 - x0, y1 - y0) * HALF_KEN), sound])


## Tatames de um cômodo, com o canto noroeste em (x, y). Cada letra é um tatame, de
## dois quadrados; a sozinha é o meio tatame. Quatro cantos nunca se encontram.
func _mats(x: int, y: int, rows: Array) -> void:
	_floor(x, x + rows[0].length(), y, y + rows.size(), _tatami, StepSounds.Floor.TATAMI)
	var areas := {}
	for row in rows.size():
		for column: int in rows[row].length():
			var cell := Rect2(column, row, 1, 1)
			var letter: String = rows[row][column]
			areas[letter] = areas[letter].merge(cell) if letter in areas else cell
	for area: Rect2 in areas.values():
		var is_wide := area.size.x >= area.size.y
		var from := (x + area.position.x if is_wide else y + area.position.y) * HALF_KEN
		var length := (area.size.x if is_wide else area.size.y) * HALF_KEN
		var side := (y + area.position.y if is_wide else x + area.position.x) * HALF_KEN
		# Fita de pano nos lados compridos, e só uma fresta nos curtos.
		for line: float in [side + 0.016, side + HALF_KEN - 0.016]:
			_strip(self, is_wide, line, from, from + length, 0.0, 0.003, 0.03, _mat_edge, false)
		for end: float in [from, from + length]:
			_strip(self, not is_wide, end, side, side + HALF_KEN, 0.0, 0.002, 0.005, _mat_edge, false)


func _cover(x0: float, x1: float, y0: float, y1: float) -> void:
	var middle := _at((x0 + x1) / 2.0, (y0 + y1) / 2.0, CEILING + 0.05)
	_box(roof, middle, Vector3((x1 - x0) * HALF_KEN, 0.1, (y1 - y0) * HALF_KEN), _boards, false)


func _wall_at(along_x: bool, at: float, from: float, to: float, doors := [], y0 := 0.0, material: Material = null) -> void:
	var scaled := doors.map(func(door: Array) -> Array: return [door[0] * HALF_KEN, door[1] * HALF_KEN])
	_wall(self, along_x, at * HALF_KEN, from * HALF_KEN, to * HALF_KEN, scaled, y0, material)


func _beam(along_x: bool, at: float, from: float, to: float) -> void:
	_strip(self, along_x, at * HALF_KEN, from * HALF_KEN, to * HALF_KEN, DOOR_TOP, CEILING, 0.09, _plaster, false)
	_strip(self, along_x, at * HALF_KEN, from * HALF_KEN, to * HALF_KEN, DOOR_TOP, DOOR_TOP + 0.09, 0.13, _wood, false)
	for edge: float in [from, to]:
		_strip(self, along_x, at * HALF_KEN, edge * HALF_KEN - 0.055, edge * HALF_KEN + 0.055, 0.0, CEILING, 0.13, _wood, false)


## Divisória de folhas de papel, uma por tatame. As de [param open] correram para trás
## da vizinha; com [param is_gone], todas foram tiradas. [param has_ranma] troca o
## reboco de cima pela bandeira de ripas, por onde passa luz.
func _fusuma(along_x: bool, at: float, from: float, to: float, open: Array, is_gone := false, has_ranma := false) -> void:
	var line := at * HALF_KEN
	var count := roundi(to - from)
	for i in 0 if is_gone else count:
		var center := (from + i + 0.5) * HALF_KEN
		var track := 0.02 if i % 2 == 0 else -0.02
		if i in open:
			var beside := i + 1 if i + 1 < count and i + 1 not in open else i - 1
			center = (from + beside + 0.5) * HALF_KEN
		_strip(self, along_x, line + track, center - 0.455, center + 0.455, 0.02, DOOR_TOP - 0.01, 0.03, _door_paper)
		for edge: float in [-0.44, 0.44]:
			_strip(self, along_x, line + track, center + edge - 0.015, center + edge + 0.015, 0.02, DOOR_TOP - 0.01, 0.036, _wood, false)
		var pull := center + (0.34 if i % 2 == 0 else -0.34)
		_strip(self, along_x, line + track, pull - 0.03, pull + 0.03, 0.85, 0.93, 0.038, _wood, false)
	if not has_ranma:
		_beam(along_x, at, from, to)
		return
	var start := from * HALF_KEN
	var end := to * HALF_KEN
	_strip(self, along_x, line, start, end, DOOR_TOP, DOOR_TOP + 0.09, 0.13, _wood, false)
	_strip(self, along_x, line, start, end, 2.28, CEILING, 0.1, _wood, false)
	for i in int((end - start) / 0.07):
		var spot := start + 0.035 + i * 0.07
		_strip(self, along_x, line, spot - 0.01, spot + 0.01, DOOR_TOP + 0.09, 2.28, 0.03, _wood, false)
	for edge: float in [start, (start + end) / 2.0, end]:
		var foot := DOOR_TOP if edge == (start + end) / 2.0 else 0.0
		_strip(self, along_x, line, edge - 0.055, edge + 0.055, foot, CEILING, 0.13, _wood, false)


## Painéis de papel para a varanda; as folhas de [param open] estão atrás da vizinha.
func _shoji(along_x: bool, at: float, from: float, to: float, open: Array) -> void:
	for i in roundi(to - from):
		if i not in open:
			_paper_panel(along_x, at * HALF_KEN, (from + i) * HALF_KEN, (from + i + 1) * HALF_KEN, 0.35, DOOR_TOP)
			_strip(self, along_x, at * HALF_KEN, (from + i) * HALF_KEN, (from + i + 1) * HALF_KEN, 0.0, 0.35, 0.03, _wood)
			var middle := (from + i + 0.5) * HALF_KEN
			_solid(self, Vector3(middle, 1.0, at * HALF_KEN), Vector3(HALF_KEN, 1.6, 0.05))
	_beam(along_x, at, from, to)


func _paper_panel(along_x: bool, line: float, start: float, end: float, y0: float, y1: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(end - start, y1 - y0)
	var paper := MeshInstance3D.new()
	paper.mesh = quad
	paper.material_override = _shoji_paper
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var middle := (start + end) / 2.0
	paper.position = Vector3(middle, (y0 + y1) / 2.0, line) if along_x else Vector3(line, (y0 + y1) / 2.0, middle)
	# O papel dá as costas para a sala: a luz de fora o atravessa.
	paper.rotation.y = PI if along_x else PI / 2.0
	add_child(paper)
	for k in 4:
		var spot := start + (end - start) * k / 3.0
		var half := 0.02 if k in [0, 3] else 0.006
		_strip(self, along_x, line, spot - half, spot + half, y0, y1, 0.03, _wood, false)
	var rows := maxi(roundi((y1 - y0) / 0.24), 2)
	for k in rows + 1:
		var y := y0 + (y1 - y0) * k / rows
		var half := 0.018 if k in [0, rows] else 0.006
		_strip(self, along_x, line, start, end, y - half, y + half, 0.024, _wood, false)


func _glass(along_x: bool, at: float, from: float, to: float) -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.6, 0.75, 0.85, 0.07)
	glass.roughness = 0.05
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var line := at * HALF_KEN
	var middle := (from + to) / 2.0 * HALF_KEN
	var length := (to - from) * HALF_KEN
	var center := Vector3(middle, 1.2, line) if along_x else Vector3(line, 1.2, middle)
	var pane := _box(self, center, Vector3(length, 2.4, 0.02) if along_x else Vector3(0.02, 2.4, length), glass)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in roundi(to - from) + 1:
		var spot := (from + i) * HALF_KEN
		_strip(self, along_x, line, spot - 0.03, spot + 0.03, 0.0, CEILING, 0.06, _wood, false)
	for y: float in [0.03, 0.7, 1.85]:
		_strip(self, along_x, line, from * HALF_KEN, to * HALF_KEN, y - 0.03, y + 0.03, 0.05, _wood, false)


## Janela de papel fechada, encostada por dentro na parede.
func _window(along_x: bool, at: float, from: float, to: float) -> void:
	var middle := (from + to) / 2.0
	for half: Array in [[from, middle], [middle, to]]:
		_paper_panel(along_x, at * HALF_KEN + 0.02, half[0] * HALF_KEN, half[1] * HALF_KEN, 0.85, 1.7)


## Caixa ao longo de uma linha: [param along_x] diz a direção, [param at] a outra
## coordenada, e de [param from] a [param to] o trecho.
func _strip(parent: Node3D, along_x: bool, at: float, from: float, to: float, y0: float, y1: float, thick: float, material: Material, is_solid := true) -> void:
	if to - from < 0.01:
		return
	var middle := (from + to) / 2.0
	var y := (y0 + y1) / 2.0
	var center := Vector3(middle, y, at) if along_x else Vector3(at, y, middle)
	var size := Vector3(to - from, y1 - y0, thick) if along_x else Vector3(thick, y1 - y0, to - from)
	_box(parent, center, size, material, is_solid)


## Parede com vãos [de, até], em ordem crescente depois de ordenados aqui.
func _wall(parent: Node3D, along_x: bool, at: float, from: float, to: float, doors: Array, y0 := 0.0, material: Material = null) -> void:
	var skin: Material = material if material != null else _plaster
	doors = doors.duplicate()
	doors.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var start := from
	for door: Array in doors:
		_strip(parent, along_x, at, start, door[0], y0, CEILING, 0.1, skin)
		_strip(parent, along_x, at, door[0], door[1], DOOR_TOP, CEILING, 0.1, skin)
		for edge: float in [door[0], door[1]]:
			_strip(parent, along_x, at, edge - 0.03, edge + 0.03, y0, DOOR_TOP, 0.13, _wood, false)
		start = door[1]
	_strip(parent, along_x, at, start, to, y0, CEILING, 0.1, skin)
	# Trave na altura das portas e rodapé, só no reboco. O chão da porta fica livre.
	if skin == _plaster:
		_strip(parent, along_x, at, from, to, DOOR_TOP, DOOR_TOP + 0.09, 0.13, _wood, false)
	for edge: float in [from, to]:
		_strip(parent, along_x, at, edge - 0.055, edge + 0.055, y0, CEILING, 0.13, _wood, false)


func _lamp(parent: Node3D, at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = true
	light.position = at
	parent.add_child(light)
	return light


## Móvel do jogo, com uma caixa do tamanho dele como colisão.
func _model(file: String, at: Vector3, yaw := 0.0, parent: Node3D = self, is_solid := true) -> Node3D:
	var model: Node3D = (load("res://assets/furniture/%s.glb" % file) as PackedScene).instantiate()
	parent.add_child(model)
	model.position = at
	model.rotation.y = yaw
	if is_solid:
		var bounds := AABB()
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var part := (model.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
			bounds = part if bounds.size == Vector3.ZERO else bounds.merge(part)
		_solid(model, bounds.get_center(), bounds.size)
	return model
