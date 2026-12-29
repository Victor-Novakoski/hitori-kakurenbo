@tool
extends EditorScenePostImport
## Troca os materiais dos móveis pelos da casa, pelo nome dado em
## tools/blender/furniture.py e props.py. O que não está na lista fica como veio.

## Rasteiros demais para a sombra aparecer; sem ela, o quadro fica mais leve. A do telhado
## é a do forro do beiral, em tools/house_plan.gd.
const NO_SHADOW: Array[String] = ["garden", "wall_drawings", "calendar", "house_roof", "yard_base", "yard_plants", "yard_beyond"]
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
	"Linen": [Color(0.52, 0.49, 0.42), 1.0, 6],
	"FadedRed": [Color(0.27, 0.115, 0.1), 1.0, 6],
	"Indigo": [Color(0.13, 0.17, 0.28), 1.0, 6],
	"Wool": [Color(0.075, 0.085, 0.115), 1.0, 6],
	"Wine": [Color(0.24, 0.05, 0.07), 1.0, 6],
	"Enamel": [Color(0.55, 0.53, 0.46), 0.4, 7],
	"Zinc": [Color(0.33, 0.35, 0.36), 0.5, 7],
	"RedLeather": [Color(0.42, 0.04, 0.035), 0.45, 7],
	"Leather": [Color(0.11, 0.075, 0.055), 0.5, 7],
	"Cardboard": [Color(0.4, 0.29, 0.18), 0.95, 7],
	"Wicker": [Color(0.4, 0.28, 0.15), 0.8, 1],
	"Foliage": [Color(0.075, 0.11, 0.06), 1.0, 5],
	"DeadLeaf": [Color(0.24, 0.13, 0.065), 1.0, 6],
	"OldWall": [Color(0.3, 0.275, 0.235), 1.0, 7],
	"Tile": [Color(0.4, 0.48, 0.48), 0.3, 4],
	"Ceramic": [Color(0.5, 0.52, 0.52), 0.3, 7],
	"BookBlue": [Color(0.09, 0.13, 0.2), 0.8, 7],
	"BookGreen": [Color(0.09, 0.15, 0.1), 0.8, 7],
	"BookBrown": [Color(0.24, 0.15, 0.09), 0.8, 7],
	"RoofTile": [Color(0.15, 0.16, 0.175), 0.55, 7],
	"Stone": [Color(0.34, 0.35, 0.35), 0.95, 5],
	"Silhouette": [Color(0.02, 0.02, 0.023), 1.0, 6],
	"Bark": [Color(0.15, 0.115, 0.09), 1.0, 5],
}


func _post_import(scene: Node) -> Object:
	for item: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if get_source_file().get_file().get_basename() in NO_SHADOW:
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
