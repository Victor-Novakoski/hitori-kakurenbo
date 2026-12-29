class_name Doll
extends Node3D
## O boneco. À vista e de perto, fica parado; muda de pose quando ninguém olha. Só é
## visto se mexendo como vulto (cross) ou pelas frestas do armário (awake, walk_to).

const SIGHT_MASK := 1
## Até onde a cabeça vira. Mais que isso, o cabelo atravessa os ombros.
const HEAD_YAW := 0.9
const HEAD_PITCH := 0.55
## Quanto o corpo anda num ciclo de dois passos, no tamanho 1.
const STRIDE := 0.66
## Fora da vista por este tempo, em segundos, ele já pode ter mudado.
const UNSEEN := 0.5
## Para onde Lean e Slump levam os encaixes; ver lean() e slump() em doll.py.
const LEAN_HEAD := Vector3(0.050, -0.006, 0.0)
const LEAN_ARM := Vector3(0.037, -0.0045, 0.0)
const SLUMP_HEAD := Vector3(0.0, -0.010, 0.055)
const SLUMP_ARM := Vector3(0.0, -0.0075, 0.041)

var player: Player
## Respira e vira a cabeça à vista. Só atrás das ripas, ou encostado em quem joga.
var awake := false
## Para onde a cabeça vai, aos poucos, quando awake: para quem joga, ou para a frente.
var watching := true
## Não muda nem fora da vista: outra câmera está olhando (o reflexo).
var still := false
## Um fio de luz fria no rosto, para o olho aparecer pelas ripas. Acende aos poucos.
var lit := false
## Quantas vezes já mudou de pose desde que apareceu.
var changes := 0

var _lean := 0.0
var _slump := 0.0
var _tilt := 0.2
var _aim := Vector2.ZERO
var _unseen := 0.0
var _was_seen := false
var _time := 0.0
var _phase := 0.0
var _gait := 0.0
var _walk := 0
var _glow := OmniLight3D.new()

@onready var _body: MeshInstance3D = $Body
@onready var _head: MeshInstance3D = $Head
@onready var _arm_left: MeshInstance3D = $ArmLeft
@onready var _arm_right: MeshInstance3D = $ArmRight
@onready var _head_rest := _head.position
@onready var _left_rest := _arm_left.position
@onready var _right_rest := _arm_right.position


func _ready() -> void:
	_glow.light_color = Color(0.62, 0.74, 1.0)
	_glow.light_energy = 0.0
	_glow.omni_range = 0.9
	_glow.position = Vector3(0.12, 1.02, 0.42)
	add_child(_glow)


func appear(spot: Vector3, size: float, reaching := 0.0) -> void:
	_walk += 1
	global_position = spot
	scale = Vector3.ONE * size
	visible = true
	awake = false
	watching = true
	still = false
	lit = false
	_glow.light_energy = 0.0
	changes = 0
	_gait = 0.0
	_unseen = 0.0
	_was_seen = false
	var offset := player.camera.global_position - spot
	rotation = Vector3(0.0, atan2(offset.x, offset.z), 0.0)
	_aim = _toward_player()
	_pose(0.2 if randf() < 0.5 else -0.2)
	_arm_left.rotation.x = -1.4 * reaching
	_arm_right.rotation.x = -1.2 * reaching
	_show_pose()


## Perde o braço esquerdo até o fim da partida e devolve uma cópia dele.
func lose_arm() -> Node3D:
	var torn := _arm_left.duplicate() as MeshInstance3D
	_shape(torn, "Grip", 0.0)
	_arm_left.visible = false
	return torn


func vanish() -> void:
	_walk += 1
	visible = false
	awake = false


func is_seen() -> bool:
	if not visible:
		return false
	var camera := player.camera
	var space := get_world_3d().direct_space_state
	for height: float in [0.1, 0.55, 0.95]:
		var point := global_position + Vector3.UP * height * scale.y
		if not camera.is_position_in_frustum(point):
			continue
		var query := PhysicsRayQueryParameters3D.create(camera.global_position, point, SIGHT_MASK, [player.get_rid()])
		if space.intersect_ray(query).is_empty():
			return true
	return false


## Anda até [param target] (await), arrastando os pés. Devolve false se sumiu ou
## apareceu noutro lugar no meio do caminho. [param on_step] é chamado a cada passo.
func walk_to(target: Vector3, speed: float, on_step := Callable()) -> bool:
	_walk += 1
	var ticket := _walk
	var steps := floori(_phase * 2.0)
	while global_position.distance_to(target) > 0.01:
		var delta := get_process_delta_time()
		var way := target - global_position
		if Vector2(way.x, way.z).length() > 0.02:
			rotation.y = lerp_angle(rotation.y, atan2(way.x, way.z), 1.0 - exp(-delta * 9.0))
		# Manca: um passo puxa, o outro arrasta.
		var pull := speed * (1.0 + 0.45 * sin(_phase * TAU + 0.6))
		var moved := global_position.move_toward(target, pull * delta)
		_phase += moved.distance_to(global_position) / (STRIDE * scale.x)
		global_position = moved
		_gait = minf(_gait + delta * 5.0, 1.0)
		if floori(_phase * 2.0) != steps:
			steps = floori(_phase * 2.0)
			if on_step.is_valid():
				on_step.call()
		_show_pose()
		await _next_frame()
		if ticket != _walk:
			return false
	while _gait > 0.0:
		_gait = maxf(_gait - get_process_delta_time() * 3.0, 0.0)
		_show_pose()
		await _next_frame()
		if ticket != _walk:
			return false
	return true


## Vira o corpo para quem joga, devagar (await).
func turn_to_player(seconds: float) -> void:
	var ticket := _walk
	var from := rotation.y
	var time := 0.0
	while time < seconds and ticket == _walk:
		time += get_process_delta_time()
		var offset := player.camera.global_position - global_position
		rotation.y = lerp_angle(from, atan2(offset.x, offset.z), smoothstep(0.0, seconds, time))
		await _next_frame()


## Atravessa a vista, de onde não se vê a onde não se vê, e some (await).
func cross(from: Vector3, to: Vector3, size: float, speed: float) -> void:
	appear(from, size)
	rotation.y = atan2(to.x - from.x, to.z - from.z)
	_gait = 1.0
	_slump = 0.9
	_aim = Vector2(0.0, -0.3)
	still = true
	if await walk_to(to, speed):
		vanish()


func _process(delta: float) -> void:
	if not visible or player == null or get_tree().paused:
		return
	_glow.light_energy = move_toward(_glow.light_energy, 0.45 if lit else 0.0, delta * 0.2)
	if awake:
		_time += delta
		var wanted := _toward_player() if watching else Vector2(0.0, -0.25)
		# Vira aos poucos, com paradas, como quem escuta.
		var pull := smoothstep(-0.2, 0.7, sin(_time * 1.9)) * 1.5
		_aim = _aim.lerp(wanted, 1.0 - exp(-delta * pull))
		_shape(_body, "Breath", 0.5 - 0.5 * cos(_time * TAU * 0.21))
		_show_pose()
		return
	if still:
		return
	if _might_be_seen():
		_was_seen = true
		_unseen = 0.0
		return
	_unseen += delta
	if _was_seen and _unseen > UNSEEN:
		_was_seen = false
		changes += 1
		_aim = _toward_player()
		_pose(-signf(_tilt) * minf(0.2 + 0.09 * changes, 0.55))
		_show_pose()


## Mais cautelosa que is_seen(): basta uma ponta do corpo poder estar na tela.
func _might_be_seen() -> bool:
	var camera := player.camera
	for x: float in [-0.35, 0.0, 0.35]:
		for y: float in [0.0, 0.5, 1.0]:
			if camera.is_position_in_frustum(global_transform * Vector3(x, y, 0.0)):
				return true
	return false


## Onde está quem joga, visto da cabeça: virar e levantar, em radianos.
func _toward_player() -> Vector2:
	var neck := global_transform * (_head_rest + Vector3.UP * 0.1)
	var offset := global_basis.inverse() * (player.camera.global_position - neck)
	var yaw := atan2(offset.x, offset.z)
	var pitch := atan2(offset.y, Vector2(offset.x, offset.z).length())
	return Vector2(clampf(yaw, -HEAD_YAW, HEAD_YAW), clampf(pitch, -HEAD_PITCH, HEAD_PITCH))


## Uma pose nova: nunca reto, nunca a mesma.
func _pose(tilt: float) -> void:
	_tilt = tilt
	_lean = -signf(tilt) * randf_range(0.45, 1.0)
	_slump = randf_range(0.15, 0.8)
	_shape(_body, "Breath", randf())
	_shape(_arm_left, "Grip", randf())
	_shape(_arm_right, "Grip", randf())
	_arm_left.rotation = Vector3(randf_range(-0.16, 0.08), 0.0, randf_range(-0.10, 0.0))
	_arm_right.rotation = Vector3(randf_range(-0.16, 0.08), 0.0, randf_range(0.0, 0.10))


func _show_pose() -> void:
	var swing := sin(_phase * TAU) * _gait
	var lean := _lean * (1.0 - _gait) + 0.75 * cos(_phase * TAU) * _gait
	_shape(_body, "Lean", lean)
	_shape(_body, "Slump", _slump)
	_shape(_body, "StepLeft", swing)
	_shape(_body, "StepRight", -swing)
	_head.position = _head_rest + LEAN_HEAD * lean + SLUMP_HEAD * _slump
	_arm_left.position = _left_rest + LEAN_ARM * lean + SLUMP_ARM * _slump
	_arm_right.position = _right_rest + LEAN_ARM * lean + SLUMP_ARM * _slump
	if _gait > 0.0:
		# Os braços não ajudam: vão pendurados, atrasados.
		_arm_left.rotation.x = -0.28 * sin(_phase * TAU - 0.9) * _gait
		_arm_right.rotation.x = 0.28 * sin(_phase * TAU - 0.9) * _gait
	_head.rotation = Vector3(-_aim.y, _aim.x, _tilt + 0.10 * cos(_phase * TAU - 0.5) * _gait)
	# O cabelo pende para o chão, seja qual for o jeito da cabeça. Deitado, espalha.
	var down := (basis * _head.basis).orthonormalized().inverse() * Vector3.DOWN
	var hangs := 1.0 if down.y < -0.6 else 0.0
	_shape(_head, "FallX", clampf(down.x / maxf(-down.y, 0.1), -0.8, 0.8) * 0.9 * hangs)
	_shape(_head, "FallFront", clampf(down.z / maxf(-down.y, 0.1), -0.8, 0.8) * 0.7 * hangs)


func _shape(item: MeshInstance3D, shape: String, amount: float) -> void:
	item.set_blend_shape_value(item.find_blend_shape_by_name(shape), amount)


## O próximo quadro fora da pausa.
func _next_frame() -> void:
	await get_tree().process_frame
	while get_tree().paused:
		await get_tree().process_frame
