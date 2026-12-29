extends Node3D
## Casa de teste: só para andar e sentir a planta. Sem boneco, sem susto e sem
## história; nada do jogo depende dela. Ver docs/casa-japonesa.md.
## Uso: godot --path . res://scenes/trial_house.tscn
##
## A casa vem pronta de scenes/new_house.tscn, feita por tools/house_plan.gd.

const HALF_KEN := 0.91
const GENKAN_FLOOR := -0.3
const MOON_WAY := Vector3(-0.35, -0.42, -1.0)
## Luz ambiente com as lâmpadas acesas e apagadas.
const LIT_AMBIENT := 0.55
const DARK_AMBIENT := 0.24
const BUS := "Trial"
const HINT := "Ande pela casa.\n\n[L] acender e apagar as luzes     [F] lanterna     [R] recomeçar     [Esc] sair"

var player: Player
var is_lit := true
var house: ChangingHouse

var _phone: SpotLight3D
var _environment: Environment
var _tv_light: OmniLight3D
var _tree: Node3D
var _hint: Label
var _lamps: Array[Light3D] = []
var _lamp_paper: StandardMaterial3D
var _time := 0.0
var _until_settle := 14.0
var _until_drip := 3.0
var _until_cricket := 5.0


func _ready() -> void:
	Settings.load_all()
	Settings.apply(get_tree().root)
	house = (load("res://scenes/new_house.tscn") as PackedScene).instantiate()
	add_child(house)
	_make_night()
	_find_lights()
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


# --- Luz, jogador e som -----------------------------------------------------

func _make_night() -> void:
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


## As lâmpadas da casa, com a força que o jogo daria. A TV fica ligada.
func _find_lights() -> void:
	for light: Light3D in house.get_node("Lights").get_children():
		light.light_energy *= 3.8 if light is OmniLight3D else 1.8
		if light.name not in ["Tv", "Altar", "Lantern", "Moon"]:
			_lamps.append(light)
	_tv_light = house.get_node("Lights/Tv")
	_tree = house.get_node("TreeModel")
	_lamp_paper = (house.get_node("PaperLamp") as MeshInstance3D).material_override
	(house.get_node("ComputerLight") as Light3D).light_energy = 0.8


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
	var ground := house.floor_at(player.position)
	(player.get_node("Steps") as AudioStreamPlayer).stream = StepSounds.step(ground)
	if ground == StepSounds.Floor.WOOD and randf() < 0.1:
		_play_at(RoundSounds.creak(), player.position, -16.0)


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


## Da planta, em meio ken, para o mundo.
func _at(x: float, y: float, height := 0.0) -> Vector3:
	return Vector3(x * HALF_KEN, height, y * HALF_KEN)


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
