class_name Doll
extends Node3D
## O boneco. Nunca é visto se mexendo: só muda de lugar fora da vista.

const SIGHT_MASK := 1

var player: Player

@onready var _head: Node3D = $Head
@onready var _arm_left: Node3D = $ArmLeft
@onready var _arm_right: Node3D = $ArmRight


func appear(spot: Vector3, size: float, reaching := 0.0) -> void:
	global_position = spot
	scale = Vector3.ONE * size
	visible = true
	var offset := player.camera.global_position - spot
	rotation = Vector3(0.0, atan2(offset.x, offset.z), 0.0)
	_head.rotation.z = 0.2
	_arm_left.rotation.x = -1.4 * reaching
	_arm_right.rotation.x = -1.2 * reaching


## Perde o braço esquerdo até o fim da partida e devolve uma cópia dele.
func lose_arm() -> Node3D:
	var torn := _arm_left.duplicate() as Node3D
	_arm_left.visible = false
	return torn


func vanish() -> void:
	visible = false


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
