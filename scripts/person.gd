class_name Person
extends Node
## Dá vida a quem joga (you.glb e you_hiding.glb, de tools/blender/people.py): respira,
## pisca, olha e nunca fica reto. Entra como filho do modelo.

const BLINK_CLOSE := 0.07
const BLINK_OPEN := 0.13
## Até onde o olho vai sozinho; o resto do caminho é da cabeça.
const EYE_LIMIT := 0.45

## Respirações por segundo.
var pace := 0.24
## Quanto o peito enche, de 0 a 1. Zero é prender a respiração.
var depth := 1.0
## Tremor da cabeça, de 0 a 1.
var fear := 0.0
## Para onde olha, em radianos: x para a esquerda da pessoa, y para cima.
var gaze := Vector2.ZERO
## Quanto da virada a cabeça acompanha.
var head_share := 0.35
## Como a cabeça descansa: baixa, virada e caída para um lado.
var rest := Vector3(0.09, 0.05, -0.075)
var blinks := true

var _head: Node3D
var _eyes: Array[Node3D] = []
var _face: MeshInstance3D
var _breathing: Array[MeshInstance3D] = []
var _noise := FastNoiseLite.new()
var _time := 0.0
var _breath := 0.0
var _depth := 1.0
var _to_blink := 1.2
var _lid := 0.0
var _look := Vector2.ZERO
var _turn := Vector2.ZERO
var _dart := Vector2.ZERO
var _to_dart := 0.5
var _blink_tween: Tween


func _ready() -> void:
	var body := get_parent()
	_head = body.get_node("Head")
	_face = _head.get_node("Face")
	_eyes = [_head.get_node("EyeR"), _head.get_node("EyeL")]
	_breathing = [body.get_node("Sweater"), body.get_node("Collar")]
	_noise.frequency = 1.0
	_noise.seed = 7
	_depth = depth
	_process(0.0)


func _process(delta: float) -> void:
	_time += delta
	_depth = lerpf(_depth, depth, 1.0 - exp(-delta * 3.0))
	_breath += delta * pace
	# Puxa mais depressa do que solta, e descansa vazio.
	var cycle := fposmod(_breath, 1.0)
	var chest := smoothstep(0.0, 0.38, cycle) * (1.0 - smoothstep(0.45, 0.88, cycle)) * _depth
	for part in _breathing:
		_shape(part, "Breath", chest)
	_move_eyes(delta)
	# A cabeça chega depois dos olhos e nunca para de todo.
	_turn = _turn.lerp(_look * head_share, 1.0 - exp(-delta * 2.6))
	var sway := Vector3(_noise.get_noise_1d(_time * 0.35), _noise.get_noise_1d(_time * 0.3 + 90.0), _noise.get_noise_1d(_time * 0.25 + 180.0)) * 0.07
	var shake := Vector3(_noise.get_noise_1d(_time * 9.0 + 300.0), _noise.get_noise_1d(_time * 11.0 + 400.0), 0.0) * 0.016 * fear
	_head.rotation = rest + sway + shake + Vector3(-_turn.y - chest * 0.022, _turn.x, 0.0)
	_to_blink -= delta
	if blinks and _to_blink <= 0.0:
		blink()


## Fecha e abre os olhos uma vez.
func blink() -> void:
	_to_blink = randf_range(2.2, 5.0)
	if _blink_tween != null:
		_blink_tween.kill()
	_blink_tween = create_tween()
	_blink_tween.tween_method(_set_lid, _lid, 1.0, BLINK_CLOSE)
	_blink_tween.tween_interval(0.03)
	_blink_tween.tween_method(_set_lid, 1.0, 0.0, BLINK_OPEN)


## O globo direito e o esquerdo, para prender um brilho neles.
func eyes() -> Array[Node3D]:
	return _eyes


## Os olhos pulam de um ponto a outro; não deslizam.
func _move_eyes(delta: float) -> void:
	_to_dart -= delta
	if _to_dart <= 0.0:
		_to_dart = randf_range(0.5, 2.2) * (1.0 - 0.6 * fear)
		_dart = Vector2(randf_range(-1.0, 1.0), randf_range(-0.6, 0.6)) * (0.035 + 0.03 * fear)
	_look = _look.lerp(gaze + _dart, 1.0 - exp(-delta * 28.0))
	# O que a cabeça já virou, e o jeito como ela descansa, o olho desconta.
	var turn := (_look - _turn + Vector2(-rest.y, rest.x)).limit_length(EYE_LIMIT)
	for eye in _eyes:
		eye.rotation = Vector3(-turn.y, turn.x, 0.0)


func _set_lid(amount: float) -> void:
	_lid = amount
	_shape(_face, "Blink", amount)


func _shape(item: MeshInstance3D, shape: String, amount: float) -> void:
	item.set_blend_shape_value(item.find_blend_shape_by_name(shape), amount)
