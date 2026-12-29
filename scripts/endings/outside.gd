extends "res://scripts/night_2007/past.gd"
## A porta da frente aberta e a rua, no presente: a mesma parede e o mesmo quintal
## da noite de 2007, com as casas do outro lado. Tudo volta com restore().


var _windows: ShaderMaterial
var _screens: Array[AudioStreamPlayer3D] = []

## No portão, onde quem sai para.
@onready var gate := game.house.at("front_door", Vector3(-0.35, 0.02, -6.63))


func stage() -> void:
	change(_house.get_node("FrontDoorModel"), "visible", false)
	change(_house.get_node("OutS"), "visible", false)
	_open_front_wall()
	var street := put("ending_street", game.house.at("front_door", Vector3(-0.35, 0.0, -6.03)), game.house.facing("front_door"))
	_windows = ShaderMaterial.new()
	_windows.shader = load("res://scripts/endings/window.gdshader")
	for part: MeshInstance3D in street.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			if part.mesh.surface_get_material(i).resource_name == "Window":
				part.set_surface_override_material(i, _windows)


## O céu e a casa clareiam em [param seconds]. Não é preciso esperar.
func dawn(seconds: float) -> void:
	var sky: ShaderMaterial = _environment().sky.sky_material
	change(sky, "shader_parameter/low_color", sky.get_shader_parameter("low_color"))
	change(sky, "shader_parameter/high_color", sky.get_shader_parameter("high_color"))
	keep(_environment(), "ambient_light_color")
	keep(_environment(), "volumetric_fog_density")
	keep(_light("Moon"), "light_color")
	game.set_light(maxf(game.room_light, 0.2), game.ambient_light)
	var from := [Color(0.09, 0.12, 0.2), Color(0.02, 0.03, 0.07), _environment().ambient_light_color, game.ambient_light, game.room_light]
	var turn := func(t: float) -> void:
		sky.set_shader_parameter("low_color", from[0].lerp(Color(0.62, 0.5, 0.44), t))
		sky.set_shader_parameter("high_color", from[1].lerp(Color(0.2, 0.27, 0.4), t))
		_ambient(from[2].lerp(Color(0.5, 0.52, 0.6), t))
		_light("Moon").light_color = Color(0.5, 0.62, 0.95).lerp(Color(1.0, 0.78, 0.62), t)
		game.set_light(lerpf(from[4], 1.6, t), lerpf(from[3], 0.75, t))
	if seconds <= 0.0:
		turn.call(1.0)
		return
	var tween := create_tween()
	tween.tween_method(turn, 0.0, 1.0, seconds)
	_fades.append(tween)


## Quantas janelas da rua têm uma TV acesa, de 0 a 1.
func set_screens(amount: float) -> void:
	_windows.set_shader_parameter("lit", amount)
	while _screens.size() < int(amount * 4.0):
		var side := [-3.0, 5.0, -10.0, 12.0][_screens.size()] as float
		var window := game.house.at("front_door", Vector3(-0.35 - side, 2.0, -13.53))
		_screens.append(_hum(Sfx.tv_static(), window, -20.0, 4.0))


func hush_street() -> void:
	set_screens(0.0)
	for screen in _screens:
		screen.stop()
