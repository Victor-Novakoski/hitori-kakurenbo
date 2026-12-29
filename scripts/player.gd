class_name Player
extends CharacterBody3D
## Jogador em primeira pessoa: anda, olha e se esconde.

signal stepped

const SPEED := 2.0
const GRAVITY := 9.8
const MOUSE_SENSITIVITY := 0.0022
const EYE_HEIGHT := 1.45
const HIDDEN_YAW_LIMIT := deg_to_rad(110.0)

## Altura dos olhos e passo: mudam quando o jogador é outra pessoa.
var eye_height := EYE_HEIGHT
var speed := SPEED
## Quanto o tom do passo varia, do mais grave ao mais agudo.
var step_pitch := Vector2(0.95, 1.05)
var can_walk := true
var can_look := true
var is_hidden := false

var _bob := 0.0
var _hidden_yaw := 0.0
var _exit_position := Vector3.ZERO

@onready var camera: Camera3D = $Camera
@onready var _shape: CollisionShape3D = $Shape
@onready var _steps: AudioStreamPlayer = $Steps


func _ready() -> void:
	_steps.stream = Sfx.footstep()


func _unhandled_input(event: InputEvent) -> void:
	if can_look and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var amount: Vector2 = event.relative * MOUSE_SENSITIVITY * Settings.values.sensitivity
		look(Vector2(amount.x, -amount.y) if Settings.values.invert_y else amount)


func look(amount: Vector2) -> void:
	rotation.y = wrapf(rotation.y - amount.x, -PI, PI)
	if is_hidden:
		var turn := clampf(angle_difference(_hidden_yaw, rotation.y), -HIDDEN_YAW_LIMIT, HIDDEN_YAW_LIMIT)
		rotation.y = _hidden_yaw + turn
	camera.rotation.x = clampf(camera.rotation.x - amount.y, -1.3, 1.3)


func _physics_process(delta: float) -> void:
	if is_hidden:
		return
	var input := Vector2.ZERO
	if can_walk:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := basis * Vector3(input.x, 0.0, input.y)
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()
	_update_bob(delta)


func enter_hideout(spot: Marker3D) -> void:
	is_hidden = true
	velocity = Vector3.ZERO
	_shape.disabled = true
	_exit_position = global_position
	_hidden_yaw = spot.global_rotation.y
	global_position = Vector3(spot.global_position.x, 0.0, spot.global_position.z)
	camera.position.y = spot.global_position.y
	camera.rotation.x = 0.0
	rotation.y = _hidden_yaw


func leave_hideout() -> void:
	is_hidden = false
	global_position = _exit_position
	camera.position.y = eye_height
	_shape.disabled = false


func place_at(spot: Vector3, yaw: float) -> void:
	if is_hidden:
		leave_hideout()
	global_position = spot
	velocity = Vector3.ZERO
	rotation.y = yaw
	camera.rotation.x = 0.0


func snap_look_at(target: Vector3, seconds: float) -> void:
	can_look = false
	var offset := target - camera.global_position
	var yaw := atan2(-offset.x, -offset.z)
	var pitch := atan2(offset.y, Vector2(offset.x, offset.z).length())
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "rotation:y", yaw, seconds)
	tween.tween_property(camera, "rotation:x", pitch, seconds)


func _update_bob(delta: float) -> void:
	var pace := Vector2(velocity.x, velocity.z).length()
	if pace > 0.2:
		var before := _bob
		_bob += pace * delta * 4.2
		if floorf(before / PI) != floorf(_bob / PI):
			_steps.pitch_scale = randf_range(step_pitch.x, step_pitch.y)
			_steps.play()
			stepped.emit()
	camera.position.y = eye_height + (0.0 if Settings.values.less_bob else sin(_bob * 2.0) * 0.012)
