extends Node3D
## O boneco em 2007: o da costura do ritual, já cheio de arroz, com o rasgo aberto.
## Fecha com nove pontos, três por gesto. A linha é parte dele: some junto.

const STITCHES := 9
const PER_GESTURE := 3
const GAP := 0.2

var _model: Node3D = load("res://assets/furniture/ritual_doll.glb").instantiate()
var _shapes: Array[MeshInstance3D] = []
var _sewn := 0


func _init() -> void:
	add_child(_model)
	var cloth := ShaderMaterial.new()
	cloth.shader = load("res://shaders/ritual_cloth.gdshader")
	for item: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if item.mesh.get_blend_shape_count() > 0:
			_shapes.append(item)
		for i in item.mesh.get_surface_count():
			if item.mesh.surface_get_material(i).resource_name == "RawCloth":
				item.set_surface_override_material(i, cloth)
	for n in range(1, STITCHES + 1):
		_stitch(n).visible = false
	_shape(1.0, "Limbs")
	_shape(1.0, "Belly")


## Dentro do rasgo, onde a unha fica (posição global).
func nail_rest() -> Vector3:
	return (_model.get_node("NailRest") as Node3D).global_position


## Os três pontos seguintes, puxados um atrás do outro (await).
func sew() -> void:
	for i in PER_GESTURE:
		_sewn += 1
		_stitch(_sewn).visible = true
		var pull := create_tween().set_trans(Tween.TRANS_SINE)
		pull.tween_method(_shape.bind("Close%d" % _sewn), 0.0, 1.0, GAP)
		await pull.finished


func _stitch(n: int) -> Node3D:
	return _model.get_node("Stitch%d" % n)


func _shape(amount: float, shape: String) -> void:
	for item in _shapes:
		var index := item.find_blend_shape_by_name(shape)
		if index >= 0:
			item.set_blend_shape_value(index, amount)
