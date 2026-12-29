extends Node3D
## A irmã em 2007. Não tem rosto nem voz: fica parada fazendo alguma coisa, de
## costas, e só muda de lugar quando ninguém olha. Os sapatos dizem para onde foi.

const Sounds := preload("res://scripts/sound/night_2007.gd")
const SIGHT_MASK := 1

var game: Game

var _pose: Node3D
var _facing := 0.0
var _give := 0.0
var _errand := 0
var _body := StaticBody3D.new()


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.22
	capsule.height = 1.2
	shape.shape = capsule
	shape.position.y = 0.6
	_body.add_child(shape)
	add_child(_body)
	leave()


func _process(_delta: float) -> void:
	# Longe dos olhos, ela se vira o quanto pode para continuar de costas.
	if visible and _give > 0.0 and not is_seen_at(global_position):
		var away := global_position - game.player.global_position
		rotation.y = _facing + clampf(angle_difference(_facing, atan2(away.x, away.z)), -_give, _give)


## Põe a irmã em [param spot] na hora. [param pose] é um modelo sister_*;
## [param toward], para onde ela olha; [param give], quanto pode se virar, em radianos.
func put(pose: String, spot: Vector3, toward: Vector3, give := 0.0) -> void:
	_errand += 1
	if _pose != null:
		_pose.queue_free()
	_pose = load("res://assets/furniture/sister_%s.glb" % pose).instantiate()
	add_child(_pose)
	global_position = spot
	_facing = atan2(toward.x - spot.x, toward.z - spot.z)
	_give = give
	rotation.y = _facing
	visible = true
	# Camada do vidro: segura o jogador e não esconde nada de Doll.is_seen().
	_body.collision_layer = 2


## Tira a irmã da casa. Só com a tela preta ou com ela fora da vista.
func leave() -> void:
	_errand += 1
	visible = false
	_body.collision_layer = 0


## Como put(), mas espera ninguém ver nem de onde ela sai nem aonde chega, e corre.
func run_to(pose: String, spot: Vector3, toward: Vector3, give := 0.0) -> void:
	_errand += 1
	var errand := _errand
	while is_seen_at(global_position) or is_seen_at(spot) or game.player.global_position.distance_to(spot) < 1.0:
		await game.next_frame()
		if errand != _errand:
			return
	var from := global_position
	put(pose, spot, toward, give)
	await steps(from, spot, 9)


## Os sapatinhos correndo de um ponto a outro, pelas portas (await até o último passo).
func steps(from: Vector3, to: Vector3, count: int, volume := -7.0) -> void:
	for spot in game.house.steps_between(from, to, count):
		game.play_at(Sounds.small_shoe(), spot + Vector3.UP * 0.05, volume)
		await game.wait(randf_range(0.17, 0.21))


func is_seen_at(spot: Vector3) -> bool:
	if not visible or game.black.color.a >= 1.0:
		return false
	var camera := game.player.camera
	var across := camera.global_basis.x * 0.25
	var space := get_world_3d().direct_space_state
	for height: float in [0.1, 0.6, 1.2]:
		for side: float in [-1.0, 0.0, 1.0]:
			var point := spot + Vector3.UP * height + across * side
			if not camera.is_position_in_frustum(point):
				continue
			var query := PhysicsRayQueryParameters3D.create(camera.global_position, point, SIGHT_MASK, [game.player.get_rid()])
			if space.intersect_ray(query).is_empty():
				return true
	return false
