extends Chapter
## O fim pela regra: o sal na boca, o copo no boneco e "eu venci" três vezes, com o
## dedo molhado na borda da banheira. Na terceira, a mão dela segura o pulso (susto
## grande 3), e a frase se escreve na letra dela. Ela conta até nove.
##
## Começa com o jogador livre no banheiro e termina com ele livre de novo.

const Handwriting := preload("res://scripts/endings/handwriting.gd")
const Sounds := preload("res://scripts/sound/endings.gd")
const PHRASE := "eu venci"
const STAND := Vector3(6.62, 0.02, -7.35)
## A borda da banheira, por onde passa a linha do que se escreve.
const RIM := Vector3(6.988, 0.4312, 0.0)
## Onde cada frase começa ao longo da borda.
const STARTS: Array[float] = [-8.0, -7.53, -7.06]
const SIZE := 0.047
## De que altura se olha a borda enquanto se escreve.
const EYES := 1.14
const SECONDS_PER_LETTER := 0.32
const YOURS := Color(0.035, 0.018, 0.01, 0.82)
const HERS := Color(0.13, 0.008, 0.006, 0.9)
const LAMP := Color(0.92, 0.95, 1.0)

var _arm: Node3D
var _grip: Node3D
var _hint: Label
var _typed := ""
var _listening := false
## O dedo está encostado na madeira.
var _writing := false
var _drip := true
var _lamp := SpotLight3D.new()


func play() -> void:
	game.step = "eu_venci"
	var player := game.player
	var had_phone := game.phone.visible
	var fov := player.camera.fov
	game.begin_scene()
	game.phone.visible = false
	_light_the_rim()
	_hint = game.get_node("Ui/Hint").duplicate()
	game.ui.add_child(_hint)
	create_tween().tween_property(player, "global_position", STAND, 0.7)
	await game.wait(0.75)
	await _throw_the_cup()
	_look_at_line(0)
	var closer := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	closer.tween_property(player, "eye_height", EYES, 1.0)
	closer.tween_property(player.camera, "fov", 40.0, 1.0)
	_drip_on()
	game.think("Com sal na boca não dá para falar.\nO dedo está molhado.", 4.5)
	await game.wait(1.4)
	_make_arm()
	for turn in 2:
		await _write(turn)
	await _third()
	await _she_counts()
	_arm.queue_free()
	_lamp.queue_free()
	_hint.queue_free()
	player.eye_height = Player.EYE_HEIGHT
	player.camera.fov = fov
	game.phone.visible = had_phone
	game.end_scene()


func _exit_tree() -> void:
	if is_instance_valid(_hint):
		_hint.queue_free()


func _input(event: InputEvent) -> void:
	if not _listening or not event is InputEventKey or not event.pressed or event.echo:
		return
	var wanted := PHRASE[_typed.length()]
	if event.unicode == 0 or String.chr(event.unicode).to_lower() != wanted:
		return
	get_viewport().set_input_as_handled()
	_typed += wanted
	# O espaço não precisa ser batido.
	if _typed.length() < PHRASE.length() and PHRASE[_typed.length()] == " ":
		_typed += " "
	_listening = _typed != PHRASE


## Uma luz só para a borda: a do celular viria de cima e apagaria a água.
func _light_the_rim() -> void:
	_lamp.light_color = LAMP
	_lamp.light_energy = 1.5
	_lamp.spot_range = 3.5
	_lamp.spot_angle = 42.0
	_lamp.shadow_enabled = true
	add_child(_lamp)
	_lamp.global_position = Vector3(6.35, 1.55, -6.9)
	_lamp.look_at(Vector3(7.25, 0.4, -7.4))


func _throw_the_cup() -> void:
	var cup: Node3D = load("res://assets/furniture/salt_cup.glb").instantiate()
	add_child(cup)
	var above := game.doll.global_position + Vector3(-0.28, 0.42, 0.0)
	cup.global_position = above + Vector3(-0.35, 0.05, 0.12)
	game.player.snap_look_at(above + Vector3(0.15, -0.3, 0.0), 0.6)
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(cup, "global_position", above, 0.7)
	tween.tween_property(cup, "rotation", Vector3(0.0, 0.0, -2.1), 0.5)
	await tween.finished
	var water := CPUParticles3D.new()
	var drop := SphereMesh.new()
	drop.radius = 0.005
	drop.height = 0.014
	drop.radial_segments = 8
	drop.rings = 4
	var clear := StandardMaterial3D.new()
	clear.albedo_color = Color(0.5, 0.56, 0.6, 0.55)
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.roughness = 0.05
	drop.material = clear
	water.mesh = drop
	water.amount = 90
	water.one_shot = true
	water.lifetime = 0.5
	water.explosiveness = 0.25
	water.direction = Vector3(0.6, -1.0, 0.0)
	water.spread = 9.0
	water.initial_velocity_min = 0.3
	water.initial_velocity_max = 0.7
	add_child(water)
	water.global_position = above + Vector3(0.06, 0.0, 0.0)
	water.emitting = true
	await game.wait(0.25)
	game.play_at(RoundSounds.splash(), game.doll.global_position, 0.0)
	await game.wait(1.3)
	cup.queue_free()
	water.queue_free()


func _write(turn: int) -> void:
	var line := _new_line(turn, PHRASE)
	_look_at_line(turn)
	await _bring_arm(line)
	_typed = ""
	_listening = true
	var written := 0
	while written < PHRASE.length():
		_hint.text = "escreva:   " + PHRASE.substr(_typed.length()) if _listening else ""
		if written < _typed.length():
			written = _typed.length()
			await line.write_to(written, SECONDS_PER_LETTER)
		else:
			await game.next_frame()
	_hint.text = ""
	await _lift_arm()
	# A cada vez, alguma coisa da casa para de fazer barulho.
	if turn == 0:
		create_tween().tween_property(game.tv_sound, "volume_db", -60.0, 1.5)
		await game.wait(1.8)
		game.think("A TV parou de chiar.", 2.8)
	else:
		_drip = false
		create_tween().tween_property(game.drone, "volume_db", -80.0, 1.0)
		await game.wait(2.6)


## A primeira letra é sua. O resto, não.
func _third() -> void:
	var line := _new_line(2, PHRASE)
	_look_at_line(2)
	await _bring_arm(line)
	_typed = ""
	_listening = true
	_hint.text = "escreva:   " + PHRASE
	while _typed.is_empty():
		await game.next_frame()
	_listening = false
	_hint.text = ""
	line.write_to(0.7, SECONDS_PER_LETTER * 1.5)
	await game.wait(0.55)
	game.step = "pulso"
	_writing = false
	await _grab()
	await game.wait(3.6)
	game.step = "letra_dela"
	var hers := _new_line(2, "")
	# Ao lado da sua mão, que ficou onde estava.
	hers.position.z += 0.165
	hers.scale = Vector3.ONE * SIZE * 1.15
	await hers.write_to(hers.count(), 1.45)
	await game.wait(1.0)
	game.say("[font_size=24]eu venci[/font_size]")
	await game.wait(3.6)
	game.say("")


## A mão sai da água de uma vez, e segura. Não puxa, não machuca: só não deixa.
func _grab() -> void:
	_grip = load("res://assets/furniture/ending_grip.glb").instantiate()
	_tone(_grip, Color(0.54, 0.53, 0.54), 0.36)
	_arm.add_child(_grip)
	# O pulso do braço de ritual_hand_flat, já espelhado.
	var wrist := Vector3(-0.045, 0.030, 0.205)
	_grip.position = wrist + Vector3(0.05, -0.12, -0.26)
	_grip.rotation = Vector3(0.10, 0.0, 0.0)
	game.play(Sounds.grab(), -1.0)
	var player := game.player
	var pitch := player.camera.rotation.x
	var tween := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_grip, "position", wrist, 0.10)
	tween.parallel().tween_property(player.camera, "rotation:x", pitch - 0.055, 0.10)
	tween.tween_property(_arm, "position", _arm.position + Vector3(0.012, 0.012, 0.0), 0.12)
	tween.parallel().tween_property(player.camera, "rotation:x", pitch, 0.5)
	await tween.finished
	_ripple()


## Anéis na água, onde o braço entra.
func _ripple() -> void:
	var at := _grip.to_global(Vector3(0.075, -0.13, -0.49)) + Vector3(0.01, 0.0, -0.065)
	for i in 4:
		var ring := MeshInstance3D.new()
		var shape := TorusMesh.new()
		shape.inner_radius = 0.97
		shape.outer_radius = 1.0
		shape.rings = 48
		shape.ring_segments = 6
		ring.mesh = shape
		var shine := StandardMaterial3D.new()
		shine.albedo_color = Color(0.45, 0.55, 0.6, 0.35)
		shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shine.roughness = 0.1
		ring.material_override = shine
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		ring.global_position = Vector3(at.x, 0.347, at.z)
		ring.scale = Vector3(0.05, 0.05, 0.05)
		var tween := create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		tween.tween_property(ring, "scale", Vector3(0.30, 0.05, 0.30), 3.4)
		tween.tween_property(shine, "albedo_color:a", 0.0, 3.4)
		tween.finished.connect(ring.queue_free)
		await game.wait(0.55)


## No escuro, quem conta é ela. Falta um número, e ela não diz por quê.
func _she_counts() -> void:
	game.step = "ela_conta"
	game.close_eyes()
	await game.wait(2.4)
	for i in 9:
		game.say(Game.COUNT_WORDS[i])
		await game.wait(1.05)
	game.say("")
	await game.wait(3.0)
	game.open_eyes(2.4)


## Escurece a pele, que a um palmo da luz ficaria branca. A dela está molhada.
func _tone(limb: Node3D, tint: Color, roughness: float) -> void:
	for part: MeshInstance3D in limb.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var skin := part.mesh.surface_get_material(i).duplicate() as StandardMaterial3D
			if skin == null:
				continue
			skin.albedo_color = skin.albedo_color * tint
			skin.roughness = roughness
			part.set_surface_override_material(i, skin)


# --- A borda e o braço --------------------------------------------------------------

func _new_line(turn: int, text: String) -> Handwriting:
	var line := Handwriting.new()
	add_child(line)
	line.compose(text, HERS if text.is_empty() else YOURS)
	line.basis = Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP) * Basis.from_scale(Vector3.ONE * SIZE)
	line.global_position = RIM + Vector3(0.0, 0.0, STARTS[turn])
	return line


func _middle(turn: int) -> Vector3:
	return Vector3(RIM.x + 0.09, RIM.y, STARTS[turn] + 0.2)


## O corpo anda e a cabeça já aponta para onde ele vai parar.
func _look_at_line(turn: int) -> void:
	var player := game.player
	var stand := Vector3(STAND.x, player.global_position.y, _middle(turn).z)
	var offset := _middle(turn) - Vector3(stand.x, stand.y + EYES, stand.z)
	player.can_look = false
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tween.tween_property(player, "global_position", stand, 1.0)
	tween.tween_property(player, "rotation:y", -PI / 2.0, 1.0)
	tween.tween_property(player.camera, "rotation:x", atan2(offset.y, offset.x), 1.0)


## O braço direito, com a ponta do indicador na origem: é o da costura, espelhado.
func _make_arm() -> void:
	_arm = load("res://assets/furniture/ritual_hand_flat.glb").instantiate()
	add_child(_arm)
	_arm.visible = false
	_tone(_arm, Color(0.62, 0.58, 0.56), 0.5)
	_arm.basis = Basis(Vector3.UP, -PI / 2.0 + 0.42) * Basis.from_scale(Vector3(-1.0, 1.0, 1.0))


func _bring_arm(line: Handwriting) -> void:
	var start := line.global_position + Vector3(0.045, 0.004, 0.0)
	_arm.global_position = start + Vector3(-0.30, 0.10, 0.16)
	_arm.visible = true
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(_arm, "global_position", start, 0.9)
	await tween.finished
	_writing = true
	_follow(line)


## O dedo acompanha a escrita até a frase acabar ou alguém o segurar.
func _follow(line: Handwriting) -> void:
	while _writing:
		if line.tip != Vector3.ZERO:
			var spot := line.to_global(line.tip) + Vector3(-0.004, 0.003, 0.0)
			_arm.global_position = _arm.global_position.lerp(spot, 1.0 - exp(-22.0 * get_process_delta_time()))
		await game.next_frame()


func _lift_arm() -> void:
	_writing = false
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(_arm, "global_position", _arm.global_position + Vector3(-0.32, 0.10, 0.18), 0.8)
	await tween.finished
	_arm.visible = false


func _drip_on() -> void:
	while _drip:
		game.play_at(Sounds.drip(), Vector3(8.0, 0.4, -7.4), -6.0)
		await game.wait(1.9)
