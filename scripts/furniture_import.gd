@tool
extends EditorScenePostImport
## Troca os materiais dos móveis pelos da casa, pelo nome dado em
## tools/blender/furniture.py. O que não está na lista fica como veio.

const SURFACE := preload("res://shaders/surface.gdshader")
# nome: [cor, aspereza, tipo de superfície]
const LOOKS := {
	"Wood": [Color(0.2, 0.115, 0.07), 0.65, 1],
	"PaleWood": [Color(0.36, 0.25, 0.155), 0.6, 1],
	"Lacquer": [Color(0.09, 0.06, 0.055), 0.3, 7],
	"BlackPlastic": [Color(0.12, 0.12, 0.125), 0.5, 7],
	"Beige": [Color(0.5, 0.46, 0.36), 0.6, 7],
	"BeigeDark": [Color(0.36, 0.33, 0.26), 0.65, 7],
	"Iron": [Color(0.1, 0.095, 0.095), 0.45, 7],
	"Cloth": [Color(0.36, 0.32, 0.25), 1.0, 6],
}


func _post_import(scene: Node) -> Object:
	for item: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in item.mesh.get_surface_count():
			var look: Array = LOOKS.get(item.mesh.surface_get_material(i).resource_name, [])
			if look.is_empty():
				continue
			var material := ShaderMaterial.new()
			material.shader = SURFACE
			material.set_shader_parameter("base_color", look[0])
			material.set_shader_parameter("base_roughness", look[1])
			material.set_shader_parameter("kind", look[2])
			item.mesh.surface_set_material(i, material)
	return scene
