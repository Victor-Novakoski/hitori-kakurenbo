extends Chapter
## O boneco de pano na lanterna do jardim. Fogo pequeno, arroz estourando, e depois
## silêncio. Enquanto ele queima, chega a última mensagem dela.
##
## Começa com o jogador livre diante da lanterna, com o boneco nos braços.

const Sounds := preload("res://scripts/sound/endings.gd")
const BURN_SECONDS := 15.0

var _light := OmniLight3D.new()
var _fire := AudioStreamPlayer3D.new()

@onready var _lantern := game.house.at("lantern")
@onready var _hearth := game.house.at("lantern", Vector3(0.0, 0.757, 0.0))
@onready var _computer := game.house.at("computer", Vector3(0.0, 0.95, 0.35))


func play() -> void:
	game.step = "queimar"
	game.set_notes("")
	await _lay_down_and_burn()
	await _last_message()


func _lay_down_and_burn() -> void:
	var player := game.player
	var fov := player.camera.fov
	game.begin_scene()
	var away := (player.global_position - _lantern) * Vector3(1.0, 0.0, 1.0)
	create_tween().tween_property(player, "global_position", _lantern + away.normalized() * 1.05 + Vector3.UP * player.global_position.y, 0.8)
	await game.wait(0.85)
	player.snap_look_at(_hearth + Vector3.UP * 0.1, 0.6)
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(player.camera, "fov", 46.0, 1.4)
	# De costas para quem olha: do boneco só se vê o pano.
	var doll: Node3D = load("res://assets/doll/doll.glb").instantiate()
	(doll.get_node("ArmLeft") as Node3D).visible = game.doll.get_node("ArmLeft").visible
	add_child(doll)
	doll.scale = Vector3.ONE * 0.25
	doll.rotation.y = atan2(-away.x, -away.z)
	doll.global_position = _hearth + away.normalized() * 0.35 + Vector3.UP * 0.12
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(doll, "global_position", _hearth, 1.8)
	await tween.finished
	game.play_at(RitualSfx.rustle(0.7), _hearth, -8.0)
	game.think("Você o deixa de costas.", 3.0)
	await game.wait(2.4)
	var flames := _light_fire()
	await game.wait(1.2)
	player.can_look = true
	var burned := 0.0
	var next_pop := 2.0
	while burned < BURN_SECONDS:
		await game.next_frame()
		burned += get_process_delta_time()
		var level := smoothstep(0.0, 4.0, burned) * (1.0 - smoothstep(BURN_SECONDS - 5.0, BURN_SECONDS, burned))
		_light.light_energy = (0.4 + 2.2 * level) * randf_range(0.82, 1.0)
		_fire.volume_db = lerpf(-34.0, -5.0, level)
		flames.scale_amount_min = 0.25 + 0.6 * level
		flames.scale_amount_max = 0.35 + 0.95 * level
		if burned > 7.0 and doll.visible:
			# As chamas cobrem o vão inteiro: ninguém vê o pano sumir.
			doll.visible = false
			_leave_ash()
		if burned > next_pop:
			next_pop = burned + randf_range(0.12, 0.9)
			game.play_at(Sounds.rice_pop(), _hearth, lerpf(-22.0, -8.0, level), 3.0)
	flames.emitting = false
	_fire.stop()
	create_tween().tween_property(_light, "light_energy", 0.12, 3.0)
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(player.camera, "fov", fov, 2.0)
	_silence()
	await game.wait(4.0)
	game.end_scene()


## Nada mais faz barulho na casa. Só os seus passos.
func _silence() -> void:
	for source: Node in [game.tv_sound, game.drone, game.breath]:
		create_tween().tween_property(source, "volume_db", -80.0, 1.5)
	(game.house.get_node("Lights/Lantern") as Light3D).visible = false


func _last_message() -> void:
	game.step = "ultima_mensagem"
	await game.wait(3.0)
	game.add_spot("pc", _computer, "Usar o computador", func() -> void: game.computer_answered.emit())
	await game.call_to_computer()
	var terminal := game.terminal
	game.sit_down()
	terminal.note("(sem respostas desde 2007)\n")
	terminal.note("ainda estou brincando", Terminal.HER_COLOR)
	await terminal.pause(2.2)
	terminal.note("ainda estou", Terminal.HER_COLOR)
	await terminal.pause(3.0)
	await terminal.hesitate(7.0)
	await terminal.pause(3.0)
	await terminal.ask_text("escrever")
	await terminal.pause(5.0)
	terminal.note("\n(sem respostas)")
	await terminal.pause(4.0)
	terminal.close()
	game.close_eyes()
	await game.wait(1.6)


func _leave_ash() -> void:
	var ash: Node3D = load("res://assets/furniture/ending_ash.glb").instantiate()
	add_child(ash)
	ash.global_position = _hearth
	ash.rotation.y = game.house.facing("lantern", 0.8)


func _light_fire() -> CPUParticles3D:
	add_child(_light)
	_light.light_color = Color(1.0, 0.52, 0.18)
	_light.omni_range = 5.0
	_light.shadow_enabled = true
	_light.global_position = _hearth + Vector3.UP * 0.12
	_fire.stream = Sounds.fire()
	_fire.volume_db = -34.0
	_fire.unit_size = 3.0
	add_child(_fire)
	_fire.global_position = _hearth
	_fire.play()
	var flames := CPUParticles3D.new()
	var card := QuadMesh.new()
	card.size = Vector2(0.10, 0.15)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.albedo_texture = _soft_spot()
	card.material = look
	flames.mesh = card
	flames.amount = 70
	flames.lifetime = 0.55
	flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flames.emission_box_extents = Vector3(0.075, 0.01, 0.075)
	flames.direction = Vector3.UP
	flames.spread = 7.0
	flames.gravity = Vector3(0.0, 0.25, 0.0)
	flames.initial_velocity_min = 0.16
	flames.initial_velocity_max = 0.4
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 0.5))
	shrink.add_point(Vector2(0.25, 1.0))
	shrink.add_point(Vector2(1.0, 0.1))
	flames.scale_amount_curve = shrink
	var fade := Gradient.new()
	fade.offsets = [0.0, 0.3, 0.7, 1.0]
	fade.colors = [Color(1.0, 0.62, 0.2, 0.0), Color(1.0, 0.48, 0.12, 0.42), Color(0.8, 0.16, 0.03, 0.28), Color(0.2, 0.02, 0.0, 0.0)]
	flames.color_ramp = fade
	add_child(flames)
	flames.global_position = _hearth + Vector3.UP * 0.03
	return flames


func _soft_spot() -> GradientTexture2D:
	var fade := Gradient.new()
	fade.offsets = [0.0, 0.45, 1.0]
	fade.colors = [Color.WHITE, Color(1.0, 1.0, 1.0, 0.45), Color(1.0, 1.0, 1.0, 0.0)]
	var spot := GradientTexture2D.new()
	spot.gradient = fade
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(0.5, 0.0)
	spot.width = 64
	spot.height = 64
	return spot
