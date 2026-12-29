extends Chapter
## Cinco horas, e ninguém encerrou. Amanhece como em qualquer dia, até as TVs da rua
## saírem do ar, uma por uma. Termina no preto.

const Outside := preload("res://scripts/endings/outside.gd")
const WallClock := preload("res://scripts/endings/wall_clock.gd")
const Sounds := preload("res://scripts/sound/endings.gd")

var clock: WallClock
## Quem já tinha saído pela porta vê amanhecer do lado de fora.
var already_out := false

var _outside: Outside


func play() -> void:
	game.step = "amanheceu"
	game.set_notes("")
	game.doll.vanish()
	_outside = Outside.new()
	_outside.game = game
	if already_out:
		await _wait_outside()
	else:
		await _five_in_the_house()
	await _street()


func _five_in_the_house() -> void:
	add_child(_outside)
	_outside.stage()
	_outside.dawn(9.0)
	game.phone.visible = false
	game.has_phone = false
	create_tween().tween_property(game.drone, "volume_db", -80.0, 4.0)
	await clock.strike()
	clock.stop_ticking()
	game.house.get_node("TvScreen").visible = false
	game.house.get_node("Lights/Tv").visible = false
	game.tv_sound.stop()
	await game.wait(1.2)
	game.think("Cinco horas.\nNão aconteceu nada.", 4.5)
	_birds(game.house.at("garden", Vector3(0.0, 2.5, 0.0)))
	_birds(game.house.at("front_door", Vector3(-0.4, 2.0, -0.93)))
	var door := game.house.at("front_door", Vector3(-0.4, 1.0, 0.07))
	game.call_from(door, Callable(), "Já é dia lá fora.\nDá para sair pela frente.")
	game.show_goal("sair pela porta da frente")
	await game.wait_for_spot("sair", door, "Abrir a porta")
	game.set_notes("")
	game.begin_scene()
	await _outside.open_door()
	game.player.set_physics_process(false)
	await _walk(game.house.at("front_door", Vector3(-0.4, 0.02, 0.57)))
	await _walk(_outside.gate)


func _wait_outside() -> void:
	game.begin_scene()
	await _dark(1.4)
	game.play_at(Outside.Sounds.sliding_door(1.4, true), game.house.at("front_door", Vector3(-0.385, 1.0, 0.0)), -4.0)
	await game.wait(2.6)
	game.phone.visible = false
	game.has_phone = false
	game.tv_sound.stop()
	game.drone.stop()
	add_child(_outside)
	_outside.stage()
	_outside.dawn(0.0)
	game.player.set_physics_process(false)
	game.player.place_at(_outside.gate, game.house.facing("front_door"))
	# Lá dentro, o relógio bate sozinho.
	await clock.strike()
	clock.stop_ticking()
	game.open_eyes(3.0)


func _street() -> void:
	game.step = "rua"
	var player := game.player
	player.snap_look_at(game.house.at("front_door", Vector3(-3.35, 1.92, -13.63)), 1.6)
	var birds := _birds(game.house.at("front_door", Vector3(-0.35, 4.02, -11.63)))
	await game.wait(1.8)
	player.can_look = true
	game.think("Uma rua como outra qualquer.\nLogo passa o jornal.", 4.5)
	await game.wait(5.5)
	game.step = "chuvisco"
	_outside.set_screens(0.12)
	await game.wait(2.8)
	birds.stop()
	_outside.set_screens(0.4)
	await game.wait(2.4)
	_outside.set_screens(1.0)
	await game.wait(5.0)
	game.say("mou ii kai?\n[font_size=22]já posso ir?[/font_size]")
	await game.wait(4.5)
	game.say("")
	game.close_eyes()
	_outside.hush_street()
	await game.wait(2.0)


func _birds(at: Vector3) -> AudioStreamPlayer3D:
	return _outside._hum(Sounds.birds(), at, -8.0, 9.0)


func _walk(to: Vector3) -> void:
	var player := game.player
	var seconds := player.global_position.distance_to(to) / 1.6
	# Olha quatro metros adiante, para fora.
	var ahead := to + game.house.at("front_door", Vector3(0.0, 0.0, -4.0)) - game.house.at("front_door")
	ahead.y = player.camera.global_position.y - 0.05
	player.snap_look_at(ahead, minf(seconds, 1.0))
	create_tween().tween_property(player, "global_position", to, seconds)
	var steps := maxi(int(seconds / 0.5), 1)
	for i in steps:
		game.play_at(Sfx.footstep(), player.global_position, -12.0)
		await game.wait(seconds / steps)


func _dark(seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(game.black, "color:a", 1.0, seconds)
	await tween.finished
