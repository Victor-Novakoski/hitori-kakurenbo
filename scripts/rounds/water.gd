class_name SaltWater
extends Node
## O copo de água com sal. Segurar [Q] põe um gole na boca, e enquanto ele estiver
## lá ela passa direto. Soltar engole: o gole se foi, mesmo que tenha sido cedo.
## Com ela bem perto, [E] cospe a água nela, e game.flags.salt_used_on_her guarda.

const GULPS := 3
## Quanto dá para aguentar sem respirar pela boca, em segundos.
const HOLD := 15.0
const KEY := KEY_Q
const SPIT_REACH := 2.2
const IN_HAND := Vector3(0.2, -0.21, -0.42)
const AT_MOUTH := Vector3(0.02, -0.1, -0.2)

var game: Game
## Cuspiu nela. Quem conta a cena decide o que ela faz e volta para false.
var spat := false
var in_mouth := false
## Goles que restam no copo. Passa de uma rodada para a outra em game.flags.
var gulps: int:
	get:
		return int(game.flags.get("gulps", GULPS))
	set(value):
		game.flags.gulps = value
		_show_level()

var _held := 0.0
var _next_beat := 0.0
var _was_down := false
var _cup: Node3D
var _level: MeshInstance3D
var _label: Label
var _heart := AudioStreamPlayer.new()


func _ready() -> void:
	_heart.stream = RoundSounds.heart()
	add_child(_heart)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 19)
	_label.modulate.a = 0.6
	_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_label.offset_right = -40.0
	_label.offset_bottom = -34.0
	game.ui.add_child(_label)


func _exit_tree() -> void:
	game.breath.stream_paused = false
	if is_instance_valid(_label):
		_label.queue_free()
	if is_instance_valid(_cup):
		_cup.queue_free()


## O copo parado na mesa, em [param spot]. Devolve o objeto: quem pegar chama take().
func put_down(spot: Vector3) -> void:
	_make_cup()
	game.house.add_child(_cup)
	_cup.global_position = spot


## O copo vai para a mão. Vazio, não há o que levar.
func take() -> void:
	if gulps == 0:
		return
	if _cup == null:
		_make_cup()
	if _cup.get_parent() != null:
		_cup.get_parent().remove_child(_cup)
	game.player.camera.add_child(_cup)
	# A um palmo da lanterna, a louça estouraria de branco e taparia a parede de sombra.
	var dim := StandardMaterial3D.new()
	dim.albedo_color = Color(0.07, 0.075, 0.08)
	dim.roughness = 0.4
	for part: MeshInstance3D in _cup.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part != _level:
			part.material_override = dim
	_cup.position = IN_HAND
	_cup.rotation = Vector3(0.12, 0.0, -0.06)


func is_carried() -> bool:
	return is_instance_valid(_cup) and _cup.get_parent() == game.player.camera


## A água acabou de um jeito que não foi você quem escolheu.
func spill() -> void:
	in_mouth = false
	gulps = 0
	game.play_at(RoundSounds.splash(), game.player.global_position, -4.0)


## Se dá para cuspir nela agora.
func can_spit() -> bool:
	return in_mouth and game.doll.is_seen() and game.doll.global_position.distance_to(game.player.global_position) < SPIT_REACH


func _process(delta: float) -> void:
	var down := Input.is_physical_key_pressed(KEY)
	if is_carried():
		if down and not _was_down and gulps > 0 and not in_mouth and not game.seated:
			_sip()
		elif in_mouth and (not down or _held > HOLD):
			in_mouth = false
			game.play(RoundSounds.gulp(), -9.0)
		_cup.position = _cup.position.lerp(AT_MOUTH if in_mouth and _held < 0.7 else IN_HAND, 1.0 - exp(-9.0 * delta))
		_cup.rotation.x = lerpf(_cup.rotation.x, 0.9 if in_mouth and _held < 0.7 else 0.12, 1.0 - exp(-9.0 * delta))
		# Dentro do armário e na fresta, o copo atravessaria as ripas.
		var cramped := game.player.is_hidden or game.busy
		_cup.visible = (gulps > 0 and not cramped) or (in_mouth and _held < 0.9)
	_was_down = down
	game.breath.stream_paused = in_mouth
	if in_mouth:
		_held += delta
		_next_beat -= delta
		if _next_beat <= 0.0:
			# O coração diz quanto ainda dá para segurar.
			_next_beat = lerpf(1.05, 0.34, _held / HOLD)
			_heart.volume_db = lerpf(-14.0, -3.0, _held / HOLD)
			_heart.play()
	_label.visible = is_carried() and not game.terminal.visible
	if can_spit():
		_label.text = "[E] Cuspir a água nela"
	elif in_mouth:
		_label.text = "Água na boca"
	elif gulps > 0:
		_label.text = "[Q] Segurar a água na boca   (%s)" % ("último gole" if gulps == 1 else "%d goles" % gulps)
	else:
		_label.text = ""


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and can_spit():
		get_viewport().set_input_as_handled()
		in_mouth = false
		spat = true
		game.flags.salt_used_on_her = true
		game.play(RoundSounds.splash(), -3.0)


func _sip() -> void:
	in_mouth = true
	_held = 0.0
	_next_beat = 0.8
	gulps -= 1
	game.play(RoundSounds.gulp(), -12.0)


func _make_cup() -> void:
	_cup = (load("res://assets/furniture/salt_cup.glb") as PackedScene).instantiate()
	var surface := CylinderMesh.new()
	surface.top_radius = 0.0315
	surface.bottom_radius = 0.0315
	surface.height = 0.001
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.1, 0.13, 0.14)
	material.roughness = 0.05
	surface.material = material
	_level = MeshInstance3D.new()
	_level.mesh = surface
	_level.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cup.add_child(_level)
	_show_level()


func _show_level() -> void:
	if is_instance_valid(_level):
		_level.visible = gulps > 0
		_level.position.y = 0.022 + 0.055 * gulps / GULPS
		_level.scale = Vector3.ONE * lerpf(0.86, 1.0, float(gulps) / GULPS)
