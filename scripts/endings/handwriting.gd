extends MeshInstance3D
## Escrita a dedo, traço por traço, no plano XY deste nó. A letra tem altura 1; a
## escala do nó dá o tamanho. São desenhos nossos: nenhuma fonte precisa ter japonês.

const Sounds := preload("res://scripts/sound/endings.gd")
const WIDTH := 0.15
const STEP := 0.05
## letra: [traços, avanço]
const LETTERS := {
	"e": [[[Vector2(0.1, 0.5), Vector2(0.8, 0.58), Vector2(0.6, 1), Vector2(0.2, 0.9), Vector2(0.07, 0.4), Vector2(0.4, 0), Vector2(0.85, 0.15)]], 1.15],
	"u": [[[Vector2(0.1, 1), Vector2(0.12, 0.3), Vector2(0.4, 0), Vector2(0.75, 0.3), Vector2(0.78, 1)], [Vector2(0.78, 1), Vector2(0.8, 0)]], 1.15],
	"v": [[[Vector2(0.05, 1), Vector2(0.4, 0)], [Vector2(0.4, 0), Vector2(0.78, 1)]], 1.0],
	"n": [[[Vector2(0.1, 1), Vector2(0.1, 0)], [Vector2(0.1, 0.6), Vector2(0.5, 1), Vector2(0.78, 0.7), Vector2(0.8, 0)]], 1.15],
	"c": [[[Vector2(0.8, 0.8), Vector2(0.45, 1), Vector2(0.08, 0.5), Vector2(0.4, 0), Vector2(0.85, 0.2)]], 1.05],
	"i": [[[Vector2(0.16, 1), Vector2(0.17, 0)], [Vector2(0.16, 1.4), Vector2(0.19, 1.5)]], 0.5],
	" ": [[], 0.75],
}
## 私の勝ち, "eu venci", na ordem certa dos traços e na letra dela.
const HERS := [
	[[[Vector2(0.42, 0.95), Vector2(0.12, 0.8)], [Vector2(0.05, 0.64), Vector2(0.5, 0.69)], [Vector2(0.28, 0.86), Vector2(0.27, 0.02)], [Vector2(0.27, 0.62), Vector2(0.18, 0.4), Vector2(0.03, 0.24)], [Vector2(0.3, 0.58), Vector2(0.46, 0.4)], [Vector2(0.72, 0.9), Vector2(0.62, 0.5), Vector2(0.52, 0.14), Vector2(0.9, 0.2)], [Vector2(0.8, 0.4), Vector2(0.96, 0.06)]], 1.2],
	[[[Vector2(0.55, 0.8), Vector2(0.45, 0.35), Vector2(0.25, 0.12), Vector2(0.1, 0.35), Vector2(0.22, 0.7), Vector2(0.55, 0.85), Vector2(0.88, 0.65), Vector2(0.88, 0.3), Vector2(0.6, 0.06)]], 1.15],
	[[[Vector2(0.1, 0.92), Vector2(0.1, 0.35), Vector2(0.02, 0.05)], [Vector2(0.1, 0.92), Vector2(0.33, 0.93)], [Vector2(0.33, 0.93), Vector2(0.34, 0.08), Vector2(0.26, 0.12)], [Vector2(0.11, 0.66), Vector2(0.33, 0.67)], [Vector2(0.11, 0.42), Vector2(0.33, 0.43)], [Vector2(0.52, 0.97), Vector2(0.58, 0.84)], [Vector2(0.88, 0.98), Vector2(0.79, 0.84)], [Vector2(0.46, 0.78), Vector2(0.96, 0.81)], [Vector2(0.42, 0.6), Vector2(1.0, 0.63)], [Vector2(0.7, 0.95), Vector2(0.64, 0.62), Vector2(0.42, 0.38)], [Vector2(0.74, 0.6), Vector2(0.99, 0.4)], [Vector2(0.5, 0.34), Vector2(0.88, 0.37)], [Vector2(0.88, 0.37), Vector2(0.84, 0.06), Vector2(0.74, 0.1)], [Vector2(0.7, 0.48), Vector2(0.66, 0.22), Vector2(0.48, 0.0)]], 1.25],
	[[[Vector2(0.12, 0.72), Vector2(0.88, 0.77)], [Vector2(0.5, 0.98), Vector2(0.4, 0.58), Vector2(0.27, 0.32), Vector2(0.52, 0.48), Vector2(0.82, 0.38), Vector2(0.78, 0.12), Vector2(0.4, 0.02)]], 1.0],
]

## Onde está o dedo, no espaço deste nó.
var tip := Vector3.ZERO

var _glyphs: Array[Array] = []
var _shown := 0.0
var _heard := -1
var _voice := AudioStreamPlayer3D.new()


func _ready() -> void:
	mesh = ImmediateMesh.new()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_voice.volume_db = -8.0
	_voice.unit_size = 2.0
	add_child(_voice)


## Prepara uma frase com letras de LETTERS, ou a dela quando [param text] é vazio.
func compose(text: String, color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.12
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = material
	var at := 0.0
	var source: Array = HERS if text.is_empty() else Array(text.split("")).map(func(letter: String) -> Array: return LETTERS[letter])
	_glyphs.clear()
	for glyph: Array in source:
		var strokes: Array[PackedVector2Array] = []
		for stroke: Array in glyph[0]:
			strokes.append(_smooth(stroke, Vector2(at, 0.0)))
		_glyphs.append(strokes)
		at += glyph[1]
	show_letters(0.0)


func count() -> int:
	return _glyphs.size()


## Quanto da frase aparece, em letras: 2.5 é até a metade da terceira.
func show_letters(amount: float) -> void:
	_shown = amount
	var drawing := mesh as ImmediateMesh
	drawing.clear_surfaces()
	var strips: Array[PackedVector2Array] = []
	for i in _glyphs.size():
		var part := clampf(amount - i, 0.0, 1.0)
		if part > 0.0:
			_cut(_glyphs[i], part, strips)
	if strips.is_empty():
		return
	drawing.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for strip in strips:
		_ribbon(drawing, strip)
	drawing.surface_end()


## Escreve até a letra [param last] (await), com o som do dedo.
func write_to(last: float, seconds_per_letter: float) -> void:
	while _shown < last:
		var stroke := int(_shown * 2.0)
		if stroke != _heard:
			_heard = stroke
			_voice.stream = Sounds.finger()
			_voice.pitch_scale = randf_range(0.85, 1.2)
			_voice.play()
		await get_tree().process_frame
		if not get_tree().paused:
			show_letters(minf(_shown + get_process_delta_time() / seconds_per_letter, last))


## Os traços de uma letra até a fração [param part] do comprimento dela.
func _cut(strokes: Array, part: float, strips: Array[PackedVector2Array]) -> void:
	var total := 0
	for stroke: PackedVector2Array in strokes:
		total += stroke.size()
	var left := ceili(total * part)
	for stroke: PackedVector2Array in strokes:
		if left >= 2:
			strips.append(stroke.slice(0, mini(left, stroke.size())))
			var end := strips[-1][-1]
			tip = Vector3(end.x, end.y, 0.0)
		left -= stroke.size()


func _ribbon(drawing: ImmediateMesh, points: PackedVector2Array) -> void:
	var left: Array[Vector3] = []
	var right: Array[Vector3] = []
	for i in points.size():
		var along := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		# A água escorre um pouco: a largura nunca é a mesma, e as pontas são redondas.
		var wide := WIDTH * (0.42 + 0.1 * sin(i * 1.7 + points[0].x * 9.0)) * (0.55 if i == 0 or i == points.size() - 1 else 1.0)
		var across := Vector2(-along.y, along.x) * wide
		var push := along * WIDTH * 0.3 * (-1.0 if i == 0 else 1.0 if i == points.size() - 1 else 0.0)
		left.append(Vector3(points[i].x + across.x + push.x, points[i].y + across.y + push.y, 0.0))
		right.append(Vector3(points[i].x - across.x + push.x, points[i].y - across.y + push.y, 0.0))
	for i in points.size() - 1:
		for corner: Vector3 in [left[i], left[i + 1], right[i], right[i], left[i + 1], right[i + 1]]:
			drawing.surface_set_normal(Vector3.BACK)
			drawing.surface_add_vertex(corner)


func _smooth(stroke: Array, offset: Vector2) -> PackedVector2Array:
	var path := PackedVector2Array()
	var last := stroke.size() - 1
	for i in last:
		var a: Vector2 = stroke[i]
		var b: Vector2 = stroke[i + 1]
		var steps := maxi(ceili(a.distance_to(b) / STEP), 2)
		for k in steps:
			path.append(a.cubic_interpolate(b, stroke[maxi(i - 1, 0)], stroke[mini(i + 2, last)], float(k) / steps) + offset)
	path.append(stroke[last] + offset)
	return path
