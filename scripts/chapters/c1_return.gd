extends Chapter
## 1. A volta: a casa dos pais e a primeira conversa no fórum.


func play() -> void:
	game.step = "chegada"
	game.close_eyes()
	game.open_eyes(2.5, 0.6)
	game.think("A casa dos seus pais. Amanhã ela é de outra pessoa.", 6.0)
	await game.call_to_computer(9.0)
	await _first_talk()


func settle() -> void:
	game.player.place_at(Vector3(-6.6, 0.02, 6.7), 0.6)


func _first_talk() -> void:
	var terminal := game.terminal
	var flags := game.flags
	var memory := game.memory
	game.step = "conversa"
	game.sit_down()
	terminal.note("tópico aberto em 21/04/2007")
	terminal.note("nanashi_07: alguém já fez até o fim?")
	terminal.note("yuki_m: apaguei a tv na metade. não façam isso.")
	terminal.note("nanashi_07: yuki? ainda está aí?")
	terminal.note("(sem respostas desde 2007)\n")
	await terminal.pause(4.0)
	if memory.get("unfinished", false):
		await terminal.her("por que você saiu?", 2.0)
		await terminal.her(_time_away(), 1.5)
	elif memory.has("name"):
		await terminal.her("de novo?", 1.5)
	else:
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
	await terminal.her("você trancou a porta da frente?")
	var said_locked := await terminal.ask_choice(["Tranquei", "Não"]) == 0
	if said_locked != flags.door_locked:
		flags.lies.append("door")
	if said_locked and not flags.door_locked:
		await terminal.hesitate(1.8)
		await terminal.her("não trancou.", 1.4)
		await terminal.her("eu teria ouvido.", 1.6)
	elif said_locked:
		await terminal.her("eu sei. eu ouvi.", 1.6)
	elif flags.door_locked:
		await terminal.her("trancou sim. por que mentiu?", 1.8)
	else:
		await terminal.her("tudo bem. ninguém entra.", 1.2)
		await terminal.her("eu nunca saí.", 1.8)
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
