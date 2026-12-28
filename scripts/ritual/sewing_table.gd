class_name SewingTable
extends Node3D
## O que se vê na cena da costura: boneco, lenço, tesoura, mãos, linha, luz e câmera.
## Não lê teclas nem conta história; quem conta é sewing.gd. A origem é o meio do
## tampo da mesa, com quem costura em +Z. Modelos: tools/blender/ritual.py.

const FOLDER := "res://assets/furniture/ritual_%s.glb"
const STITCHES := 9
const DOLL := Vector3(-0.47, 0.0, 0.02)
const KERCHIEF := Vector3(0.4, 0.0, 0.0)
const NAIL := KERCHIEF + Vector3(0.0, 0.0035, 0.0)
const SCISSORS := Vector3(0.53, 0.0, 0.02)
## Onde fica a ponta do indicador na hora do corte.
const FINGER := Vector3(0.4, 0.001, 0.13)
const LAMP_ENERGY := 2.1
const THREAD_COLOR := Color(0.5, 0.02, 0.02)
## Do meio dos dedos que seguram até a ponta da agulha.
const PINCH := Vector3(0.0, 0.036, 0.0)
## Quanto os dedos ficam acima da unha que carregam, para ela aparecer.
const NAIL_GRIP := Vector3(0.004, 0.013, -0.002)

var camera := Camera3D.new()
var doll := _load("doll")
var kerchief := _load("kerchief")
var scissors := _load("scissors")
var nail := _load("nail")
## Mão esquerda, pousada. A ponta do indicador é a origem.
var resting_hand := _load("hand_flat")
## Mão direita. A ponta da agulha é a origem.
var needle_hand := _load("hand_needle")
## A mesma, espelhada: recebe a agulha nos pontos que se puxam para a esquerda.
var other_hand := _load("hand_needle")
## A agulha sem a mão, para o ponto que se dá sozinho.
var lone_needle := Node3D.new()

var _sack := _load("sack")
var _sack_pivot := Node3D.new()
var _grains := CPUParticles3D.new()
var _spilled := MultiMeshInstance3D.new()
var _thread := MeshInstance3D.new()
var _shapes: Array[MeshInstance3D] = []
var _pouring := 0.0
var _camera_tween: Tween
## Uma de cada lado da máquina; só a do lado que se vê fica acesa.
var _lamps: Array[SpotLight3D] = []
var _aim := Vector3.ZERO


static func _load(model: String) -> Node3D:
	return load(FOLDER % model).instantiate()


func _init() -> void:
	for item: Node3D in [doll, kerchief, scissors, nail, resting_hand, needle_hand, other_hand, lone_needle, _thread, _spilled, camera]:
		add_child(item)
	doll.position = DOLL
	kerchief.position = KERCHIEF
	kerchief.rotation.y = 0.12
	scissors.position = SCISSORS
	scissors.rotation.y = -0.2
	nail.position = NAIL
	nail.rotation.y = 0.5
	var box := _load("box")
	add_child(box)
	box.position = Vector3(0.42, 0.0, -0.21)
	box.rotation.y = -0.15
	resting_hand.visible = false
	needle_hand.visible = false
	other_hand.visible = false
	other_hand.scale.x = -1.0
	lone_needle.visible = false
	lone_needle.add_child(needle_hand.get_node("Needle").duplicate())
	_dress()
	_build_sack()
	_build_grains()
	_lamps = [_make_lamp(Vector3(-0.1, 0.85, -0.2)), _make_lamp(Vector3(0.62, 0.8, -0.12))]
	camera.near = 0.01
	camera.cull_mask = 1
	set_fill(0.0)
	for n in range(1, STITCHES + 1):
		stitch(n).visible = false


## Leva a câmera a [param from], virada para [param at] (await até chegar).
func look(from: Vector3, at: Vector3, fov: float, seconds: float) -> void:
	if _camera_tween != null:
		_camera_tween.kill()
	if seconds <= 0.0:
		_place_camera(1.0, from, from, at, at, fov, fov)
		return
	_camera_tween = create_tween()
	_camera_tween.tween_method(_place_camera.bind(camera.position, from, _aim, at, camera.fov, fov), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _camera_tween.finished


func _place_camera(t: float, from: Vector3, to: Vector3, aim_from: Vector3, aim_to: Vector3, fov_from: float, fov_to: float) -> void:
	_aim = aim_from.lerp(aim_to, t)
	camera.position = from.lerp(to, t)
	camera.fov = lerpf(fov_from, fov_to, t)
	camera.basis = Basis.looking_at(_aim - camera.position)
	var right := smoothstep(-0.25, 0.2, _aim.x)
	for i in 2:
		_lamps[i].light_energy = LAMP_ENERGY * (right * 0.75 if i == 1 else 1.0 - right)
		_lamps[i].visible = _lamps[i].light_energy > 0.0


# --- Boneco -------------------------------------------------------------------

## Quanto arroz há no boneco, de 0 a 1: pernas e braços enchem antes da barriga.
func set_fill(amount: float) -> void:
	_shape("Limbs", smoothstep(0.0, 0.5, amount))
	_shape("Belly", smoothstep(0.1, 1.0, amount))
	_shape("Sunk", 1.0 - smoothstep(0.45, 0.95, amount))
	doll.get_node("Bed").visible = amount > 0.45
	_spilled.multimesh.visible_instance_count = int(amount * _spilled.multimesh.instance_count)


## Um volume que se ajeita por dentro da barriga, de 0 a 1.
func set_settle(amount: float) -> void:
	_shape("Settle", amount)


## O saco se inclina e o arroz cai, ou para. Chamar a cada quadro.
func pour(on: bool, delta: float) -> void:
	_pouring = move_toward(_pouring, 1.0 if on else 0.0, delta * 3.2)
	_sack_pivot.rotation.z = lerpf(0.75, 1.95, smoothstep(0.0, 1.0, _pouring))
	_grains.emitting = _pouring > 0.8


func is_pouring() -> bool:
	return _pouring > 0.0


## Traz o saco de arroz para cima do boneco, ou o leva embora.
func move_sack(present: bool, seconds: float) -> void:
	_sack_pivot.visible = true
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_sack_pivot, "position", DOLL + (Vector3(0.008, 0.2, 0.018) if present else Vector3(0.35, 0.5, -0.02)), seconds)
	await tween.finished
	_sack_pivot.visible = present


## O nó do ponto [param n], de 1 a STITCHES.
func stitch(n: int) -> Node3D:
	return doll.get_node("Stitch%d" % n)


## Onde a linha do ponto [param n] começa e onde a agulha fura.
func stitch_start(n: int) -> Vector3:
	return DOLL + (doll.get_node("In%d" % n) as Node3D).position


func stitch_end(n: int) -> Vector3:
	return DOLL + (doll.get_node("Out%d" % n) as Node3D).position


## Para que lado se puxa o ponto [param n]: 1 direita, -1 esquerda.
func stitch_side(n: int) -> float:
	return signf(stitch_end(n).x - stitch_start(n).x)


## Aperta o ponto [param n], de 0 (linha frouxa, rasgo aberto) a 1 (fechado). A
## linha segue até [param to]. Serve também de trás para a frente, para descosturar.
func set_stitch(n: int, tightness: float, to: Vector3) -> void:
	_shape("Close%d" % n, smoothstep(0.35, 1.0, tightness))
	stitch(n).visible = tightness >= 1.0
	var points: Array[Vector3] = []
	var start := stitch_start(n)
	var end := stitch_end(n)
	if tightness < 1.0:
		var slack := 1.0 - tightness
		for i in 14:
			var t := i / 14.0
			var lift := sin(PI * t) * (0.004 + 0.03 * slack)
			points.append(start.lerp(end, t) + Vector3(sin(TAU * t) * 0.012 * slack, lift, sin(PI * t) * 0.022 * slack))
	draw_thread(points + _hanging(end, to, 0.02 * (1.0 - tightness)))


## A linha solta entre dois lugares, pendendo [param sag] no meio.
func hang_thread(from: Vector3, to: Vector3, sag: float) -> void:
	draw_thread(_hanging(from, to, sag))


func _hanging(from: Vector3, to: Vector3, sag: float) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for i in 13:
		var t := i / 12.0
		points.append(from.lerp(to, t) + Vector3.DOWN * sin(PI * t) * sag)
	return points


func draw_thread(points: Array[Vector3]) -> void:
	const SIDES := 5
	const RADIUS := 0.00085
	var mesh := _thread.mesh as ImmediateMesh
	mesh.clear_surfaces()
	if points.size() < 2:
		return
	var rings: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	for i in points.size():
		var along := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := along.cross(Vector3.FORWARD if absf(along.z) < 0.9 else Vector3.UP).normalized()
		var up := side.cross(along)
		var ring := PackedVector3Array()
		var normal := PackedVector3Array()
		for k in SIDES + 1:
			normal.append(side * cos(k * TAU / SIDES) + up * sin(k * TAU / SIDES))
			ring.append(points[i] + normal[k] * RADIUS)
		rings.append(ring)
		normals.append(normal)
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size() - 1:
		for k in SIDES:
			for corner: Array in [[i, k], [i, k + 1], [i + 1, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
				mesh.surface_set_normal(normals[corner[0]][corner[1]])
				mesh.surface_add_vertex(rings[corner[0]][corner[1]])
	mesh.surface_end()


# --- Lenço, unha e tesoura ------------------------------------------------------

## Abre o lenço, de 0 (dobrado) a 1: uma ponta depois da outra.
func set_kerchief(amount: float) -> void:
	for n in range(1, 5):
		# A última dobrada é a primeira a abrir.
		var t := smoothstep(0.0, 1.0, clampf(amount * 2.2 - (4 - n) * 0.4, 0.0, 1.0))
		var flap := kerchief.get_node("Flap%d" % n) as MeshInstance3D
		flap.basis = Basis(Vector3.UP, (n - 1) * PI / 2.0) * Basis(Vector3.RIGHT, (1.0 - t) * (PI - 0.03 * n))
		flap.set_blend_shape_value(flap.find_blend_shape_by_name("Curl"), sin(PI * t))


## Abertura da tesoura, em radianos por lâmina.
func open_scissors(angle: float) -> void:
	(scissors.get_node("Left") as Node3D).rotation.y = angle
	(scissors.get_node("Right") as Node3D).rotation.y = -angle


## A pinça da mão direita com a unha entre os dedos, em vez da agulha.
func carry_nail(at: Vector3) -> void:
	needle_hand.position = at - PINCH + NAIL_GRIP
	nail.position = at


# --- Montagem -------------------------------------------------------------------

func _shape(shape: String, amount: float) -> void:
	for item in _shapes:
		var index := item.find_blend_shape_by_name(shape)
		if index >= 0:
			item.set_blend_shape_value(index, amount)


func _dress() -> void:
	var cloth := ShaderMaterial.new()
	cloth.shader = load("res://shaders/ritual_cloth.gdshader")
	for item: MeshInstance3D in doll.find_children("*", "MeshInstance3D", true, false):
		if item.mesh.get_blend_shape_count() > 0:
			_shapes.append(item)
		for i in item.mesh.get_surface_count():
			if item.mesh.surface_get_material(i).resource_name == "RawCloth":
				item.set_surface_override_material(i, cloth)
	for hand: Node3D in [resting_hand, needle_hand, other_hand]:
		var item := hand.get_node("Hand") as MeshInstance3D
		var skin := item.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
		skin.roughness = 0.55
		skin.subsurf_scatter_enabled = true
		skin.subsurf_scatter_strength = 0.12
		item.set_surface_override_material(0, skin)
	var red := StandardMaterial3D.new()
	red.albedo_color = THREAD_COLOR
	red.roughness = 0.8
	_thread.mesh = ImmediateMesh.new()
	_thread.material_override = red


func _make_lamp(at: Vector3) -> SpotLight3D:
	var lamp := SpotLight3D.new()
	lamp.light_color = Color(1.0, 0.8, 0.56)
	lamp.light_size = 0.02
	lamp.spot_range = 1.8
	lamp.spot_angle = 48.0
	lamp.shadow_enabled = true
	lamp.shadow_bias = 0.01
	lamp.shadow_normal_bias = 0.4
	add_child(lamp)
	lamp.position = at
	lamp.rotation = Vector3(-PI / 2.0 + 0.25, 0.0, 0.0)
	return lamp


func _build_sack() -> void:
	add_child(_sack_pivot)
	(_sack.get_node("Sack") as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Gira perto da boca, para o arroz cair sempre do mesmo lugar.
	_sack_pivot.add_child(_sack)
	_sack.position = Vector3(0.0, -0.15, 0.0)
	_sack_pivot.position = DOLL + Vector3(0.35, 0.5, -0.02)
	_sack_pivot.rotation.z = 0.75
	_sack_pivot.visible = false


func _grain_mesh() -> Mesh:
	var grain := SphereMesh.new()
	grain.radius = 0.0011
	grain.height = 0.0058
	grain.radial_segments = 6
	grain.rings = 3
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.6, 0.57, 0.48)
	white.roughness = 0.6
	grain.material = white
	return grain


func _build_grains() -> void:
	add_child(_grains)
	# Em cima do meio do rasgo.
	_grains.position = DOLL + Vector3(0.002, 0.19, 0.018)
	_grains.mesh = _grain_mesh()
	_grains.emitting = false
	_grains.amount = 150
	_grains.lifetime = 0.17
	_grains.local_coords = false
	_grains.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_grains.emission_sphere_radius = 0.006
	_grains.direction = Vector3(-0.05, -1.0, 0.05)
	_grains.spread = 4.0
	_grains.initial_velocity_min = 0.1
	_grains.initial_velocity_max = 0.3
	_grains.angle_max = 360.0
	_grains.gravity = Vector3(0.0, -9.8, 0.0)
	var random := RandomNumberGenerator.new()
	random.seed = 12
	var spots := MultiMesh.new()
	spots.transform_format = MultiMesh.TRANSFORM_3D
	spots.mesh = _grain_mesh()
	spots.instance_count = 46
	for i in spots.instance_count:
		var side := -1.0 if random.randf() < 0.5 else 1.0
		var spot := DOLL + Vector3(side * (0.058 + absf(random.randfn(0.0, 0.03))), 0.0012, random.randfn(0.03, 0.05))
		spots.set_instance_transform(i, Transform3D(Basis(Vector3.UP, random.randf() * TAU) * Basis(Vector3.RIGHT, PI / 2.0), spot))
	_spilled.multimesh = spots
