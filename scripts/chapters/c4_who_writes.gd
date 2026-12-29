extends Chapter
## 4. Quem está escrevendo: última conversa, reflexo e a noite de 2007.


func play() -> void:
	game.advance_clock_to(75.0)
	game.step = "volta"
	await game.call_to_computer()
	await _last_talk()
	await show_reflection()
	await run_part("res://scripts/chapters/c4_night_2007.gd")


func fake_flags() -> Dictionary:
	return {"hideouts": ["GuestWardrobeSpot"], "outcome": 0}


## O reflexo termina na tela preta, e a noite de 2007 acaba com a porta fechando.
func settle() -> void:
	game.set_notes("")
	game.drone.stop()
	game.tv_sound.stop()
	game.set_mood(Game.Mood.RITUAL)


func _last_talk() -> void:
	var terminal := game.terminal
	var flags := game.flags
	game.step = "conversa"
	game.set_notes("")
	game.sit_down()
	game.drone.stop()
	await terminal.pause(2.0)
	if flags.swapped:
		await terminal.her("dessa vez você me procurou.", 2.2)
		await terminal.her("eu esperei.", 2.4)
	else:
		await terminal.her("você se escondeu %s." % Game.HIDEOUT_NAMES[flags.hideouts[-1]], 1.5)
		await terminal.her("eu sempre soube onde você estava.", 2.0)
	var looked: int = flags.looked_back
	if looked > 0:
		await terminal.her("você olhou para trás %s." % ("uma vez" if looked == 1 else "%s vezes" % game.number_word(looked)), 1.8)
	await terminal.her("você está na cadeira do papai.", 1.4)
	await terminal.her("suas mãos pararam.", 2.4)
	await terminal.her("posso perguntar uma coisa?")
	await terminal.ask_choice(["Pode", "Não"])
	await terminal.hesitate(3.5)
	if flags.used_own_nail:
		await terminal.her("hoje você usou a sua.", 2.2)
		await terminal.her("naquela noite,", 1.6)
	else:
		await terminal.her("eu esperei.", 2.4)
	await terminal.her("por que você usou a minha unha?", 2.5)
	# As mãos já não são de quem joga.
	await terminal.force_text("mou ii kai? já posso ir?" if flags.swapped else "mou ii yo. pode vir.")
	await terminal.pause(2.5)


## No vidro, quem está na cadeira respira, olha de lado para o que está atrás e volta
## depressa para a frente. A cabeça quase não vai: ninguém quer ter visto.
func _notice_her(you: Node3D) -> void:
	var person := Person.new()
	you.add_child(person)
	await game.wait(6.4)
	person.head_share = 0.25
	person.gaze = Vector2(0.5, 0.04)
	person.depth = 0.15
	await game.wait(1.9)
	person.gaze = Vector2.ZERO
	person.blink()
	person.depth = 1.3
	person.pace = 0.42
	await game.wait(6.0)
	person.queue_free()


## A tela apaga, e o vidro mostra quem está na cadeira. E atrás dela.
## Pública por causa de tools/photo.gd.
func show_reflection() -> void:
	var viewport := game.reflection
	var swapped: bool = game.flags.swapped
	game.step = "reflexo"
	game.set_mood(Game.Mood.RITUAL)
	if swapped:
		# O esconderijo dela era a sua cadeira.
		viewport.get_node("You").visible = false
		game.doll.appear(game.house.at("computer", Vector3(0.1, 0.12, 1.1)), 1.2, 0.75)
	else:
		game.doll.appear(game.house.at("computer", Vector3(-0.5, 0.0, 1.6)), 1.5)
		_notice_her(viewport.get_node("You"))
	# O vidro a mostra, mesmo que a câmera de quem joga não.
	game.doll.still = true
	viewport.get_node("FaceLight").visible = true
	# A luz da tela bate de frente e alisa o rosto: quem joga (camada 2) só pega a de lado.
	var frontal: Array[Light3D] = []
	for light: Light3D in game.house.find_children("*", "Light3D", true, false):
		if light.light_cull_mask & 2:
			frontal.append(light)
			light.light_cull_mask &= ~2
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var glass := TextureRect.new()
	glass.texture = viewport.get_texture()
	glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glass.flip_h = true
	glass.modulate = Color(0.75, 0.85, 1.0, 0.0)
	game.ui.add_child(glass)
	game.close_eyes()
	game.ui.move_child(glass, game.black.get_index() + 1)
	game.terminal.visible = false
	game.tv_sound.stop()
	var tween := create_tween()
	tween.tween_interval(2.0)
	tween.tween_property(glass, "modulate:a", 0.85, 6.0)
	tween.tween_interval(2.5)
	await tween.finished
	glass.queue_free()
	viewport.get_node("FaceLight").visible = false
	for light in frontal:
		light.light_cull_mask |= 2
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	await game.wait(2.0)
	game.say("mou ii yo\n[font_size=22]pode vir[/font_size]" if swapped else "achei você")
	await game.wait(3.5)
	game.say("")
