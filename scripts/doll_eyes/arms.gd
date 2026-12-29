class_name DollArms
extends Node3D
## Os braços do boneco vistos de dentro. Vai dentro da câmera do jogador. Balançam com
## o passo e mudam de pose com pose(). O modelo sai de tools/blender/doll_eyes.py: a
## origem é o cotovelo, e a mão aponta para baixo.

## Do braço direito: [cotovelo, para dentro (deitado), para dentro (em pé), quanto a mão
## sobe (90 é para a frente), giro da palma], em graus. O esquerdo é o espelho.
const POSES := {
	"walk": [Vector3(0.19, -0.25, -0.03), 8.0, 0.0, 97.0, 12.0],
	"slats": [Vector3(0.235, -0.35, -0.13), 0.0, 13.0, 168.0, 80.0],
	"touch": [Vector3(0.15, -0.27, -0.08), 8.0, 0.0, 116.0, 60.0],
	"hold": [Vector3(0.23, -0.27, 0.0), 22.0, 0.0, 101.0, 25.0],
	"cover": [Vector3(0.17, -0.27, -0.07), 0.0, 24.0, 178.0, -80.0],
	"down": [Vector3(0.24, -0.50, 0.05), 0.0, 0.0, 60.0, 0.0],
}
## Só os braços recebem a luz que os acompanha.
const OWN_LAYER := 4

var player: Player

var _pose := "down"
var _speed := 5.0
var _phase := 0.0
var _swing := 0.0
var _push := 0.0
var _turn := 0.0
var _last_yaw := 0.0
var _arms: Array[Node3D] = []
var _cloth: Array[StandardMaterial3D] = []
var _light := OmniLight3D.new()


func _ready() -> void:
	var model: Node3D = load("res://assets/furniture/doll_eyes_arms.glb").instantiate()
	add_child(model)
	for side: String in ["ArmLeft", "ArmRight"]:
		var arm: MeshInstance3D = model.get_node(side)
		arm.layers = 1 | OWN_LAYER
		arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cloth: StandardMaterial3D = arm.mesh.surface_get_material(0).duplicate()
		# Perto de parede ou de lençol, a mão não entra neles.
		cloth.use_z_clip_scale = true
		cloth.z_clip_scale = 0.3
		arm.set_surface_override_material(0, cloth)
		_cloth.append(cloth)
		_arms.append(arm)
	_light.light_cull_mask = OWN_LAYER
	_light.omni_range = 1.2
	_light.light_energy = 0.16
	_light.light_color = Color(0.75, 0.82, 1.0)
	_light.position = Vector3(0.1, 0.25, 0.1)
	add_child(_light)
	age(0.0)
	_last_yaw = player.rotation.y
	_place(1.0)


func _process(delta: float) -> void:
	var pace := Vector2(player.velocity.x, player.velocity.z).length()
	_phase += pace * delta * 4.2
	_swing = lerpf(_swing, clampf(pace, 0.0, 1.0), minf(delta * 6.0, 1.0))
	# Os braços chegam um pouco depois da cabeça.
	var turned := angle_difference(_last_yaw, player.rotation.y)
	_last_yaw = player.rotation.y
	_turn = lerpf(_turn, clampf(turned / maxf(delta, 0.001) * 0.02, -0.06, 0.06), minf(delta * 7.0, 1.0))
	_push = move_toward(_push, 0.0, delta * 0.4)
	_place(minf(delta * _speed, 1.0))


## Troca de pose; [param speed] maior chega antes.
func pose(name: String, speed := 5.0) -> void:
	_pose = name
	_speed = speed


## A mão direita bate uma vez no que está na frente.
func knock() -> void:
	_push = 0.075


## De 0 (pano claro, de 2007) a 1 (como está hoje).
func age(years: float) -> void:
	for cloth in _cloth:
		var bright := lerpf(1.9, 1.0, years)
		cloth.albedo_color = Color(bright, bright * lerpf(0.98, 1.0, years), bright * lerpf(0.92, 1.0, years))


## A luz própria acompanha a da casa, para eles não brilharem no escuro.
func dim(energy: float) -> void:
	_light.light_energy = energy


func _place(weight: float) -> void:
	var target: Array = POSES[_pose]
	var breathing := sin(Time.get_ticks_msec() / 900.0) * 0.003
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var step := sin(_phase + (PI if i == 0 else 0.0)) * _swing if _pose == "walk" else 0.0
		var spot: Vector3 = target[0]
		spot.x = side * spot.x + _turn
		spot.y += absf(step) * 0.012 + breathing
		spot.z += step * 0.045 - (_push if i == 1 else 0.0)
		var turn := Basis(Vector3.UP, deg_to_rad(side * target[1])) * Basis(Vector3.BACK, deg_to_rad(side * target[2]))
		turn *= Basis(Vector3.RIGHT, deg_to_rad(target[3] + step * 5.0)) * Basis(Vector3.UP, deg_to_rad(side * target[4]))
		var arm := _arms[i]
		arm.position = arm.position.lerp(spot, weight)
		arm.quaternion = arm.quaternion.slerp(turn.get_rotation_quaternion(), weight)
