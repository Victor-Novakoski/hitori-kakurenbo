extends Chapter
## 1. A volta: a casa dos pais e a primeira conversa no fórum.


## O que trouxe você até aqui, na tela preta, antes de abrir a porta: [texto, segundos].
const BEFORE: Array[Array] = [
	["2h10", 2.2],
	["O celular acendeu.\nResposta nova num tópico que estava parado desde 2007.", 5.5],
	["Foi ali que você e a sua irmã acharam a brincadeira.\nEla sumiu naquela mesma noite, dentro de casa.", 6.0],
	["No celular, a resposta não abre.\nTalvez abra no computador do papai.", 5.0],
	["A casa foi vendida. Às nove da manhã você entrega as chaves.\nTem de ser agora.", 5.5],
]


func play() -> void:
	game.close_eyes()
	# Quem já esteve aqui conhece o motivo.
	if not game.memory.has("name"):
		await _before()
	game.step = "chegada"
	game.open_eyes(2.5, 0.6)
	game.think("Três da manhã. A casa dos seus pais, pela última vez.", 6.0)
	await game.call_to_computer(9.0)
	await _first_talk()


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
