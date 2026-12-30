extends Chapter
## 1. A volta: a última noite na casa dos pais e a primeira conversa no fórum.


## O que trouxe você até aqui, na tela preta, antes de acordar: [texto, segundos].
const BEFORE: Array[Array] = [
	["A casa dos seus pais foi vendida.\nDe manhã você entrega as chaves.", 5.0],
	["Você quis dormir a última noite no quarto\nque dividia com a sua irmã. De luz acesa.", 5.5],
	["Ela sumiu nesta casa, em 2007,\nna noite em que vocês brincaram.", 5.5],
	["2h58", 2.2],
	["O celular acendeu.\nResposta nova no tópico onde vocês acharam a brincadeira.\nEstava parado desde 2007.", 6.5],
	["\"acorda\"", 3.0],
]
## Os olhos de quem está deitado, e quanto a cabeça fica virada para o teto.
const LYING_HEIGHT := 0.3
const LYING_PITCH := 1.15


func play() -> void:
	game.close_eyes()
	# Quem já esteve aqui conhece o motivo.
	var is_new := not game.memory.has("name")
	if is_new:
		await _before()
	await _wake_up()
	game.step = "quarto"
	game.add_spot("armario", game.house.at("kids_wardrobe", Vector3(0.0, 1.0, 0.25)), "Olhar no armário", _look_in_wardrobe)
	game.think("No celular, o tópico não abre inteiro.\nTalvez abra no computador do papai, no escritório." if is_new else "Três da manhã.\nO celular acendeu de novo.", 6.5)
	await game.call_to_computer(9.0)
	game.remove_spot("armario")
	await _first_talk()


## Deitado no futon de criança, de frente para o teto; depois, de pé ao lado do travesseiro.
func _wake_up() -> void:
	var player := game.player
	game.step = "deitado"
	game.begin_scene()
	player.place_at(game.house.at("kids_futon", Vector3(-0.05, 0.02, -0.5)), game.house.facing("kids_futon", PI))
	player.eye_height = LYING_HEIGHT
	player.camera.rotation.x = LYING_PITCH
	game.open_eyes(2.5, 0.6)
	await game.wait(4.2)
	game.play(DollEyesSound.cloth_step(), -8.0)
	var rise := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	rise.tween_property(player, "eye_height", Player.EYE_HEIGHT, 2.4)
	rise.tween_property(player.camera, "rotation:x", 0.0, 2.0)
	await game.wait(2.5)
	player.eye_height = Player.EYE_HEIGHT
	game.end_scene()


func _look_in_wardrobe() -> void:
	game.flags.saw_wardrobe = true
	game.play(DollEyesSound.wood_creak(), -8.0)
	game.add_note("armario", game.house.at("kids_wardrobe", Vector3(0.0, 1.0, 0.25)), "Olhar", "Você já olhou.")
	game.think("Vazio. Aqui ficavam as roupas dela e as suas.\nSó sobrou o cheiro.", 4.5)


## [E] passa para a próxima frase.
func _before() -> void:
	game.step = "antes"
	game.begin_scene()
	await game.wait(0.8)
	for card in BEFORE:
		game.show_center(card[0])
		var left: float = card[1]
		var was_down := true
		while left > 0.0:
			await game.next_frame()
			left -= get_process_delta_time()
			var is_down := Input.is_physical_key_pressed(KEY_E)
			if is_down and not was_down:
				break
			was_down = is_down
		game.show_center("")
		await game.wait(0.5)
	game.end_scene()


func settle() -> void:
	game.stand_by_computer()


func _first_talk() -> void:
	var terminal := game.terminal
	var flags := game.flags
	var memory := game.memory
	game.step = "conversa"
	game.sit_down()
	terminal.note("tópico aberto em 21/04/2007")
	terminal.note("nanashi_07: é esconde-esconde com um boneco. você acha ele, depois ele procura você.")
	terminal.note("nanashi_07: quem acha o outro vence.")
	terminal.note("nanashi_07: alguém já fez até o fim?")
	terminal.note("yuki_m: apaguei a tv na metade. não façam isso.")
	terminal.note("nanashi_07: yuki? ainda está aí?")
	terminal.note("(sem respostas desde 2007)\n")
	await terminal.pause(7.0)
	if memory.get("unfinished", false):
		await terminal.her("por que você saiu?", 2.0)
		await terminal.her(_time_away(), 1.5)
	elif memory.has("name"):
		await terminal.her("de novo?", 1.5)
	else:
		await terminal.her("você acordou.", 2.0)
		await terminal.her("ainda estou brincando", 2.5)
	if memory.has("name"):
		flags.your_name = memory.name
		await terminal.her("eu lembro de você, %s." % flags.your_name.to_lower(), 1.5)
	else:
		await terminal.her("quem está aí?")
		flags.your_name = await terminal.ask_text("seu nome")
		await terminal.hesitate(2.5)
		await terminal.her("%s." % flags.your_name.to_lower(), 1.0)
		await terminal.her("você demorou.", 1.5)
	memory.name = flags.your_name
	memory.unfinished = true
	game.remember()
	await terminal.her("você olhou no armário do nosso quarto?")
	var said_looked := await terminal.ask_choice(["Olhei", "Não"]) == 0
	if said_looked != flags.saw_wardrobe:
		flags.lies.append("wardrobe")
	if said_looked and not flags.saw_wardrobe:
		await terminal.hesitate(1.8)
		await terminal.her("não olhou.", 1.4)
		await terminal.her("eu teria ouvido a porta.", 1.6)
	elif said_looked:
		await terminal.her("eu sei. eu ouvi a porta.", 1.6)
	elif flags.saw_wardrobe:
		await terminal.her("olhou sim. por que mentiu?", 1.8)
	else:
		await terminal.her("tudo bem.", 1.2)
		await terminal.her("eu nunca saí da casa.", 1.8)
	await terminal.her("você ainda lembra como brinca?")
	await terminal.ask_choice(["Lembro", "Não quero lembrar"])
	await terminal.her("o boneco está onde ele foi costurado.", 0.8)
	await terminal.her("o arroz está na cozinha.", 0.8)
	await terminal.her("a linha vermelha está no nosso quarto.", 1.4)
	await terminal.her("me encontra.", 1.5)
	# A conversa continua na tela até o jogador levantar.
	terminal.can_leave = true


func _time_away() -> String:
	var now := Time.get_unix_time_from_system()
	var minutes := int((now - float(game.memory.get("left_at", now))) / 60.0)
	if minutes < 2:
		return "foi só um minuto. eu contei."
	if minutes < 120:
		return "fiquei %d minutos aqui." % minutes
	return "fiquei %d horas no escuro." % (minutes / 60)
