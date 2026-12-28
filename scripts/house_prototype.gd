extends Node3D
## Protótipo 2: achar 3 páginas na casa enquanto o boneco anda sem ser visto.
## Regras: olhar segura o boneco; quando a contagem acaba, a luz some e olhar
## não adianta mais, só se esconder. Ele lembra do último esconderijo.

enum Phase { INTRO, EXPLORING, COUNTING, DARK, CAUGHT, OVER }

const COUNT_WORDS: Array[String] = [
	"ichi", "ni", "san", "shi", "go", "roku", "shichi", "hachi", "kyuu", "juu"
]
const PAGE_TEXTS: Array[String] = [
	"Ela não anda quando eu olho.\nAcho que é vergonha.",
	"Me escondi duas vezes no mesmo lugar.\nEla já estava lá dentro.",
	"Ela cresceu.\nOu fui eu que diminuí?",
]
const CALL_TEXT := "mou ii kai?\n[font_size=22]já posso ir?[/font_size]"
const REACH := 1.5
const DARK_LIGHT := 0.14
const GRACE := 4.0
const WORLD_BUS := "World"
const TV_VOLUME := -12.0
const SPEEDS: Array[float] = [0.6, 0.75, 0.95, 1.15]
const SCALES: Array[float] = [0.55, 0.8, 1.15, 1.55]

@export var first_count_delay := 24.0
@export var count_delay := 34.0

var phase := Phase.INTRO
var pages_found := 0

var _clock := 0.0
var _next_count := 0.0
var _next_blink := 12.0
var _light := 1.0
var _tv_volume := TV_VOLUME
var _hideout: Marker3D
var _last_hideout: Marker3D
var _visit_done := false
var _was_caught := false
var _low_pass: AudioEffectLowPassFilter
var _base_energy := {}
var _sequence: Tween

@onready var player: Player = $Player
@onready var stalker: Stalker = $Stalker
@onready var _lights: Node3D = $House/Lights
@onready var _hideouts: Node3D = $House/Hideouts
@onready var _pages: Node3D = $Pages
@onready var _paper: MeshInstance3D = $House/ShojiPaper
@onready var _environment: Environment = $WorldEnvironment.environment
@onready var _tv_screen: MeshInstance3D = $House/TvScreen
@onready var _tv_sound: AudioStreamPlayer3D = $House/TvScreen/Static
@onready var _knock: AudioStreamPlayer3D = $Knock
@onready var _breath: AudioStreamPlayer = $Breath
@onready var _drone: AudioStreamPlayer = $Drone
@onready var _sting: AudioStreamPlayer = $Sting
@onready var _her_text: RichTextLabel = $Ui/HerText
@onready var _page_text: Label = $Ui/PageText
@onready var _hint: Label = $Ui/Hint
@onready var _black: ColorRect = $Ui/Black
@onready var _ending: Label = $Ui/Ending


func _ready() -> void:
	randomize()
	_setup_audio()
	for light: Light3D in _lights.get_children():
		_base_energy[light] = light.light_energy
	_scatter_pages()
	stalker.setup(player, $House/Waypoints)
	stalker.reached_player.connect(_on_caught)
	_apply_growth()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_restart_sequence()
	_sequence.tween_interval(1.5)
	_sequence.tween_callback(_say.bind("agora é a minha vez"))
	_sequence.tween_interval(3.0)
	_sequence.tween_callback(_say.bind(""))
	_sequence.tween_callback(_begin_exploring.bind(first_count_delay))


func _process(delta: float) -> void:
	_clock += delta
	_update_light()
	_update_dread(delta)
	_update_hint()
	if phase == Phase.EXPLORING:
		if _clock >= _next_count:
			_start_counting()
		elif _clock >= _next_blink:
			_blink()
	elif phase == Phase.DARK and _hideout != null and not _visit_done:
		var front: Marker3D = _hideout.get_node("Front")
		if stalker.walk_towards(front.global_position, delta):
			_visit_done = true
			_visit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		_interact()
	elif event.is_action_pressed("restart") and phase == Phase.OVER:
		get_tree().reload_current_scene()
	elif event.is_action_pressed("ui_cancel"):
		get_tree().quit()


func _begin_exploring(delay: float) -> void:
	phase = Phase.EXPLORING
	_next_count = _clock + delay
	_next_blink = _clock + randf_range(8.0, 13.0)
	stalker.in_dark = false
	get_tree().create_timer(GRACE).timeout.connect(func() -> void:
		if phase == Phase.EXPLORING:
			stalker.active = true)


## A TV pisca: um instante de escuro em que olhar não segura o boneco.
func _blink() -> void:
	_next_blink = _clock + randf_range(8.0, 14.0)
	_restart_sequence()
	_sequence.tween_callback(func() -> void:
		_light = 0.0
		stalker.in_dark = true)
	_sequence.tween_interval(0.4)
	_sequence.tween_callback(func() -> void:
		_light = 1.0
		stalker.in_dark = false)


func _start_counting() -> void:
	phase = Phase.COUNTING
	_restart_sequence()
	for i in COUNT_WORDS.size():
		_sequence.tween_callback(_say.bind(COUNT_WORDS[i]))
		_sequence.tween_property(self, "_light", 1.0 - 0.07 * i, 0.2)
		_sequence.tween_interval(0.85)
	_sequence.tween_callback(_go_dark)


func _go_dark() -> void:
	_say("")
	phase = Phase.DARK
	_light = DARK_LIGHT
	_tv_volume = -50.0
	_visit_done = false
	if _hideout != null:
		stalker.active = false
		stalker.relocate_away(3.0)
		stalker.speed = 1.25
	else:
		stalker.in_dark = true
		stalker.speed = 1.7
		_restart_sequence()
		_sequence.tween_interval(9.0)
		_sequence.tween_callback(_lights_back)


func _visit() -> void:
	_restart_sequence()
	_sequence.tween_interval(1.6)
	for i in 3:
		_sequence.tween_callback(_play_knock)
		_sequence.tween_interval(0.6)
	_sequence.tween_callback(_say.bind(CALL_TEXT))
	_sequence.tween_interval(randf_range(2.5, 5.0))
	_sequence.tween_callback(_say.bind(""))
	# Sem som de passos indo embora: o jogador não sabe se ele saiu.
	_sequence.tween_callback(stalker.relocate_away.bind(3.5))
	_sequence.tween_interval(2.0)
	_sequence.tween_callback(_lights_back)


func _lights_back() -> void:
	_light = 1.0
	_tv_volume = TV_VOLUME
	_apply_growth()
	stalker.relocate_away(4.0)
	_begin_exploring(count_delay + randf_range(-6.0, 6.0))


func _interact() -> void:
	if phase in [Phase.INTRO, Phase.CAUGHT, Phase.OVER]:
		return
	if player.is_hidden:
		if phase != Phase.DARK:
			_leave_hideout()
		return
	var page := _page_in_reach()
	if page != null:
		_take_page(page)
		return
	if pages_found == PAGE_TEXTS.size() and _is_facing(_tv_screen.global_position, 1.9):
		_finish()
		return
	var spot := _hideout_in_reach()
	if spot != null:
		_hide_in(spot)


func _hide_in(spot: Marker3D) -> void:
	if spot == _last_hideout and phase == Phase.COUNTING:
		stalker.sit_at(spot.get_node("Seat"))
		_sting.play()
		player.snap_look_at(stalker.global_position + Vector3.UP * stalker.scale.y * 0.85, 0.25)
		_on_caught()
		return
	_hideout = spot
	player.enter_hideout(spot)
	_low_pass.cutoff_hz = 2600.0
	_breath.play()


func _leave_hideout() -> void:
	_last_hideout = _hideout
	_hideout = null
	player.leave_hideout()
	_low_pass.cutoff_hz = 18000.0
	_breath.stop()


func _take_page(page: Node3D) -> void:
	_page_text.text = PAGE_TEXTS[pages_found]
	pages_found += 1
	page.queue_free()
	_apply_growth()
	var tween := create_tween()
	tween.tween_property(_page_text, "modulate:a", 1.0, 0.4)
	tween.tween_interval(5.0)
	tween.tween_property(_page_text, "modulate:a", 0.0, 1.0)


func _on_caught() -> void:
	phase = Phase.CAUGHT
	stalker.active = false
	player.can_walk = false
	player.can_look = false
	_tv_volume = -60.0
	_restart_sequence()
	_say("")
	if not _was_caught and not _sting.playing:
		_sting.play()
		player.snap_look_at(stalker.global_position + Vector3.UP * stalker.scale.y * 0.85, 0.12)
	elif not _sting.playing:
		player.snap_look_at(stalker.global_position + Vector3.UP * stalker.scale.y * 0.85, 0.5)
	_was_caught = true
	_sequence.tween_interval(1.1)
	_sequence.tween_callback(func() -> void: _black.color.a = 1.0)
	_sequence.tween_interval(1.0)
	_sequence.tween_callback(_say.bind("achei você"))
	_sequence.tween_interval(2.2)
	_sequence.tween_callback(_say.bind("agora é a minha vez de novo"))
	_sequence.tween_interval(2.4)
	_sequence.tween_callback(_return_to_tv)


## Ser achado não apaga o progresso: volta para a TV com as páginas.
func _return_to_tv() -> void:
	_say("")
	_hideout = null
	_low_pass.cutoff_hz = 18000.0
	_breath.stop()
	player.place_at($Start.global_position, $Start.global_rotation.y)
	player.can_walk = true
	player.can_look = true
	stalker.clear_rice()
	_black.color.a = 0.0
	_lights_back()


func _finish() -> void:
	phase = Phase.OVER
	stalker.active = false
	_restart_sequence()
	_black.color.a = 1.0
	for sound: Node in [_tv_sound, _drone, _breath]:
		sound.stop()
	_sequence.tween_interval(2.0)
	_sequence.tween_callback(_say.bind("mou ii yo\n[font_size=22]pode vir[/font_size]"))
	_sequence.tween_interval(3.0)
	_sequence.tween_callback(func() -> void:
		_say("")
		_ending.visible = true)


func _apply_growth() -> void:
	stalker.speed = SPEEDS[pages_found]
	# Só cresce longe dos olhos do jogador.
	if stalker.player == null or not stalker.is_seen():
		stalker.scale = Vector3.ONE * SCALES[pages_found]


func _scatter_pages() -> void:
	var spots := $House/PageSpots.get_children()
	for page: Node3D in _pages.get_children():
		var group := spots.filter(func(s: Node) -> bool: return s.get_meta("room") == page.get_index())
		page.global_position = (group.pick_random() as Node3D).global_position
		page.rotation.y = randf() * TAU


func _page_in_reach() -> Node3D:
	for page: Node3D in _pages.get_children():
		if not page.is_queued_for_deletion() and _is_facing(page.global_position, REACH):
			return page
	return null


func _hideout_in_reach() -> Marker3D:
	for spot: Marker3D in _hideouts.get_children():
		var flat := Vector2(spot.global_position.x - player.global_position.x, spot.global_position.z - player.global_position.z)
		if flat.length() < 0.6 or (flat.length() < 1.6 and _is_facing(spot.global_position, 2.2)):
			return spot
	return null


func _is_facing(point: Vector3, reach: float) -> bool:
	var offset := point - player.camera.global_position
	return offset.length() < reach + 0.6 and (-player.camera.global_basis.z).dot(offset.normalized()) > 0.6 \
		and Vector2(offset.x, offset.z).length() < reach


func _update_hint() -> void:
	var text := ""
	match phase:
		Phase.EXPLORING, Phase.COUNTING:
			if player.is_hidden:
				text = "[E] Sair"
			elif _page_in_reach() != null:
				text = "[E] Pegar"
			elif pages_found == PAGE_TEXTS.size() and _is_facing(_tv_screen.global_position, 1.9):
				text = "[E] Desligar a TV"
			elif _hideout_in_reach() != null:
				text = "[E] Esconder-se"
			elif phase == Phase.COUNTING:
				text = "Esconda-se"
			elif pages_found == PAGE_TEXTS.size():
				text = "Desligue a TV"
			else:
				text = "Páginas do diário: %d de %d" % [pages_found, PAGE_TEXTS.size()]
	_hint.text = text


func _update_light() -> void:
	var noise := randf_range(0.86, 1.0)
	for light: Light3D in _base_energy:
		light.light_energy = _base_energy[light] * _light * noise
	(_paper.material_override as StandardMaterial3D).emission_energy_multiplier = 0.28 * _light * noise
	_environment.ambient_light_energy = lerpf(0.06, 0.1, _light)
	_tv_screen.visible = _light > DARK_LIGHT
	_tv_sound.volume_db = _tv_volume if _light > DARK_LIGHT else -60.0


## Zumbido grave que cresce com a distância. Avisa sem dizer de onde vem.
func _update_dread(delta: float) -> void:
	var distance := player.global_position.distance_to(stalker.global_position)
	var near := clampf(1.0 - (distance - 1.0) / 4.0, 0.0, 1.0) if phase in [Phase.EXPLORING, Phase.COUNTING, Phase.DARK] else 0.0
	_drone.volume_db = lerpf(_drone.volume_db, lerpf(-50.0, -8.0, near), minf(delta * 3.0, 1.0))


func _play_knock() -> void:
	_knock.global_position = stalker.global_position + Vector3.UP * 0.6
	_knock.play()


func _say(text: String) -> void:
	_her_text.text = "" if text.is_empty() else "[center][shake rate=6 level=5]%s[/shake][/center]" % text


func _restart_sequence() -> void:
	if _sequence != null:
		_sequence.kill()
	_sequence = create_tween()


func _setup_audio() -> void:
	var bus := AudioServer.get_bus_index(WORLD_BUS)
	if bus == -1:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, WORLD_BUS)
		AudioServer.add_bus_effect(bus, AudioEffectLowPassFilter.new())
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -3.0
		AudioServer.add_bus_effect(0, limiter)
	_low_pass = AudioServer.get_bus_effect(bus, 0)
	_low_pass.cutoff_hz = 18000.0
	for source: AudioStreamPlayer3D in [_tv_sound, _knock, $Stalker/Steps]:
		source.bus = WORLD_BUS
	_tv_sound.stream = Sfx.tv_static()
	_knock.stream = Sfx.knock()
	_breath.stream = Sfx.breath()
	_drone.stream = Sfx.drone()
	_sting.stream = Sfx.sting()
	_tv_sound.play()
	_drone.play()
