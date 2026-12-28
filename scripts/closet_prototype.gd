extends Node3D
## Protótipo da cena do armário: esconder, ouvir, relaxar e só então o susto.
## Regra que o jogador aprende: TV calma quer dizer que está seguro.

enum Phase { COUNTING, HIDDEN, CALM, SCARED, OVER }

const COUNT_WORDS: Array[String] = [
	"ichi", "ni", "san", "shi", "go", "roku", "shichi", "hachi", "kyuu", "juu"
]
const REACH := 1.7
const INSIDE_CLOSET := 0.7
const STEP_TIME := 0.62
const SHADOW_START := 0.4
const SHADOW_STOP := 4.0
const GOAL_TEXT := "Esconda-se no armário do quarto"
const WORLD_BUS := "World"
const OPEN_AIR_HZ := 18000.0
const MUFFLED_HZ := 2600.0
const TV_VOLUME := -13.0
const CALL_TEXT := "mou ii kai?\n[font_size=22]já posso ir?[/font_size]"

var phase := Phase.COUNTING
var unrest := 0.0

var _count_done := false
var _tv_volume := TV_VOLUME
var _low_pass: AudioEffectLowPassFilter

@onready var player: Player = $Player
@onready var doll: Node3D = $Doll
@onready var _shadow: MeshInstance3D = $DollShadow
@onready var _doll_light: OmniLight3D = $Doll/ScareLight
@onready var _closet_door: Node3D = $House/ClosetDoorRight
@onready var _hideout: Marker3D = $House/Hideout
@onready var _tv_light: OmniLight3D = $House/TvLight
@onready var _hall_light: OmniLight3D = $House/HallLight
@onready var _tv_screen: MeshInstance3D = $House/TvScreen
@onready var _paper: MeshInstance3D = $House/ShojiPaper
@onready var _tv_sound: AudioStreamPlayer3D = $House/TvScreen/Static
@onready var _visitor_sound: AudioStreamPlayer3D = $VisitorSound
@onready var _rice_sound: AudioStreamPlayer3D = $Doll/Rice
@onready var _breath: AudioStreamPlayer = $Breath
@onready var _sting: AudioStreamPlayer = $Sting
@onready var _her_text: RichTextLabel = $Ui/HerText
@onready var _hint: Label = $Ui/Hint
@onready var _black: ColorRect = $Ui/Black
@onready var _ending: Label = $Ui/Ending


func _ready() -> void:
	_setup_audio()
	doll.visible = false
	_shadow.visible = false
	(_shadow.material_override as ShaderMaterial).set_shader_parameter("tilt", 0.0)
	_her_text.text = ""
	_ending.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_start_counting()


func _process(_delta: float) -> void:
	_flicker()
	match phase:
		Phase.COUNTING:
			_hint.text = "[E] Esconder-se" if _can_hide() else GOAL_TEXT
		Phase.CALM:
			if _is_looking_at_doll():
				_scare()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		if phase == Phase.COUNTING and _can_hide():
			_hide_player()
		elif phase == Phase.CALM:
			_scare()
	elif event.is_action_pressed("restart") and phase == Phase.OVER:
		get_tree().reload_current_scene()
	elif event.is_action_pressed("ui_cancel"):
		get_tree().quit()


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
	_low_pass.cutoff_hz = OPEN_AIR_HZ
	for source: AudioStreamPlayer3D in [_tv_sound, _visitor_sound, _rice_sound]:
		source.bus = WORLD_BUS
	_tv_sound.stream = Sfx.tv_static()
	_tv_sound.play()
	_rice_sound.stream = Sfx.rice()
	_breath.stream = Sfx.breath()
	_sting.stream = Sfx.sting()


func _start_counting() -> void:
	var tween := create_tween()
	tween.tween_interval(2.0)
	tween.tween_callback(_say.bind("agora é a minha vez"))
	tween.tween_interval(3.0)
	for word in COUNT_WORDS:
		tween.tween_callback(_say.bind(word))
		tween.tween_interval(1.7)
	tween.tween_callback(_say.bind(""))
	tween.tween_callback(func() -> void:
		_count_done = true
		if phase == Phase.HIDDEN:
			_start_visit()
		else:
			_call_until_hidden())


## Sem castigo para quem demora: ela só chama de novo.
func _call_until_hidden() -> void:
	while phase == Phase.COUNTING:
		_say(CALL_TEXT)
		await get_tree().create_timer(3.0).timeout
		if not is_inside_tree() or phase != Phase.COUNTING:
			return
		_say("")
		await get_tree().create_timer(5.0).timeout
		if not is_inside_tree():
			return


func _hide_player() -> void:
	phase = Phase.HIDDEN
	_hint.text = ""
	player.enter_hideout(_hideout)
	_breath.play()
	var tween := create_tween()
	tween.tween_interval(0.9)
	tween.tween_property(_closet_door, "position:x", 4.59, 0.8).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(_low_pass, "cutoff_hz", MUFFLED_HZ, 0.8)
	if _count_done:
		_say("")
		tween.tween_callback(_start_visit)


func _start_visit() -> void:
	var tween := create_tween()
	tween.tween_interval(3.5)
	_add_walk(tween, SHADOW_START, SHADOW_STOP, 0.0, 1.0)
	# Ele para do outro lado do papel, e até a TV se cala.
	tween.tween_property(self, "_tv_volume", -46.0, 0.5)
	tween.tween_interval(2.2)
	for i in 3:
		tween.tween_callback(_play_visitor.bind(Sfx.knock(), -5.0))
		tween.tween_interval(0.55)
	tween.tween_callback(_say.bind(CALL_TEXT))
	tween.tween_property(_shadow.material_override, "shader_parameter/tilt", 0.5, 1.6)
	tween.tween_interval(2.4)
	tween.tween_callback(_say.bind(""))
	tween.tween_property(_shadow.material_override, "shader_parameter/tilt", 0.0, 0.5)
	tween.tween_property(self, "_tv_volume", TV_VOLUME, 0.4)
	_add_walk(tween, SHADOW_STOP, SHADOW_START, 1.0, 0.0)
	tween.tween_callback(_shadow.hide)
	tween.tween_interval(2.8)
	tween.tween_callback(_become_calm)


func _add_walk(tween: Tween, from: float, to: float, unrest_from: float, unrest_to: float) -> void:
	var steps := 11
	tween.tween_callback(func() -> void:
		_shadow.position.x = from
		_shadow.visible = true)
	for i in range(1, steps + 1):
		var progress := float(i) / steps
		var x := lerpf(from, to, progress)
		var target_unrest := lerpf(unrest_from, unrest_to, progress)
		tween.tween_callback(_play_visitor.bind(Sfx.footstep(), -9.0))
		tween.tween_property(_shadow, "position:x", x, STEP_TIME * 0.45)
		tween.parallel().tween_property(self, "unrest", target_unrest, STEP_TIME * 0.45)
		tween.tween_interval(STEP_TIME * 0.55)


func _become_calm() -> void:
	phase = Phase.CALM
	doll.visible = true
	_hint.text = "[E] Sair"
	var tween := create_tween()
	tween.tween_interval(7.0)
	# Para quem fica parado: grãos de arroz caindo bem ao lado.
	tween.tween_callback(func() -> void:
		if phase == Phase.CALM:
			_rice_sound.play())


func _scare() -> void:
	phase = Phase.SCARED
	_hint.text = ""
	_breath.stop()
	_tv_sound.stop()
	var face: Marker3D = $Doll/Face
	player.snap_look_at(face.global_position, 0.13)
	var tween := create_tween()
	tween.tween_interval(0.1)
	tween.tween_callback(func() -> void:
		_doll_light.visible = true
		_sting.play())
	tween.tween_property(doll, "rotation:z", 0.22, 0.12)
	tween.tween_interval(1.25)
	tween.tween_callback(func() -> void: _black.color.a = 1.0)
	tween.tween_interval(1.8)
	tween.tween_callback(_say.bind("achei você"))
	tween.tween_interval(2.6)
	tween.tween_callback(_finish)


func _finish() -> void:
	phase = Phase.OVER
	_say("")
	_ending.visible = true


func _can_hide() -> bool:
	var offset := _hideout.global_position - player.camera.global_position
	var flat := Vector3(offset.x, 0.0, offset.z)
	if flat.length() < INSIDE_CLOSET:
		return true
	var facing := -player.global_basis.z
	return flat.length() < REACH and facing.dot(flat.normalized()) > 0.5


func _is_looking_at_doll() -> bool:
	var face: Marker3D = $Doll/Face
	var direction := (face.global_position - player.camera.global_position).normalized()
	return (-player.camera.global_basis.z).dot(direction) > 0.8


func _say(text: String) -> void:
	_her_text.text = "" if text.is_empty() else "[center][shake rate=6 level=5]%s[/shake][/center]" % text


func _play_visitor(stream: AudioStream, volume: float) -> void:
	_visitor_sound.position = Vector3(_shadow.position.x, 0.4, 0.2)
	_visitor_sound.stream = stream
	_visitor_sound.volume_db = volume
	_visitor_sound.pitch_scale = randf_range(0.92, 1.05)
	_visitor_sound.play()


func _flicker() -> void:
	var noise := randf_range(0.8, 1.0) - unrest * randf_range(0.0, 0.45)
	_tv_light.light_energy = 1.7 * noise
	_hall_light.light_energy = 0.7 * noise
	(_paper.material_override as StandardMaterial3D).emission_energy_multiplier = 0.32 * noise
	(_tv_screen.material_override as ShaderMaterial).set_shader_parameter("unrest", unrest)
	_tv_sound.volume_db = _tv_volume + unrest * 7.0
	_tv_sound.pitch_scale = 1.0 - unrest * 0.45
