extends Chapter
## 2. A sua vez: itens, costura, banheira, contagem, facadas e segunda conversa.

## id: [nó na casa, lugar, desvio, rótulo, pensamento, o que falta]
const ITEMS := {
	"boneco": ["ItemDoll", "sewing", Vector3(-0.45, 0.8, 0.1), "Pegar o boneco", "Um boneco sem enchimento.\nVocê achava que tinham jogado fora.", "o boneco, onde foi costurado"],
	"arroz": ["ItemRice", "counter", Vector3(-0.7, 0.95, 0.08), "Pegar o arroz", "Um saco de arroz. Pela data, comprado este mês.", "arroz, na cozinha"],
	"linha": ["ItemThread", "kids_desk", Vector3(0.0, 0.75, 0.0), "Pegar a linha", "Linha vermelha. A agulha já está com o fio passado.", "linha vermelha, no quarto das crianças"],
}

var _missing: Array = ITEMS.keys()

@onready var _tub := game.house.at("tub", Vector3(0.08, 0.5, 0.13))
@onready var _doll_in_tub := game.house.at("tub", Vector3(0.03, 0.55, 0.23))
@onready var _futon := game.house.at("kids_futon", Vector3(0.0, 0.1, 0.0))


func play() -> void:
	game.advance_clock_to(10.0)
	game.step = "itens"
	for item: String in ITEMS:
		game.add_spot(item, game.house.at(ITEMS[item][1], ITEMS[item][2]), ITEMS[item][3], _take.bind(item))
	_note_missing()
	_say_why()
	while not _missing.is_empty():
		await game.spot_used
	await game.wait_for_spot("costura", game.house.at("sewing", Vector3(-0.1, 0.8, 0.1)), "Costurar")
	await run_part("res://scripts/ritual/sewing.gd")
	await _drown()
	await _count_to_ten()
	await _stab_and_leave()
	await game.call_to_computer(3.0)
	await _second_talk()


## Por que fazer o que ela diz, assim que você levanta do computador.
func _say_why() -> void:
	if game.seated:
		await game.terminal.left_chair
	await game.wait(0.8)
	game.think("Ela sumiu no meio da brincadeira.\nSe você brincar de novo, ela tem de aparecer.", 6.5)


func fake_flags() -> Dictionary:
	return {"your_name": "Haru"}


func settle() -> void:
	for item: String in ITEMS:
		_hide_item(item)
	_fold_futon()
	game.turn_tv_on()
	game.remove_spot("tv")
	game.set_mood(Game.Mood.RITUAL)
	game.give_phone()
	_empty_tub()
	game.stand_by_computer()


func _take(item: String) -> void:
	_missing.erase(item)
	game.remove_spot(item)
	_hide_item(item)
	game.think(ITEMS[item][4], 5.0)
	_note_missing()
	if _missing.is_empty():
		_fold_futon()


func _hide_item(item: String) -> void:
	(game.house.get_node(ITEMS[item][0]) as Node3D).visible = false


func _note_missing() -> void:
	var lines: Array[String] = []
	for item: String in _missing:
		lines.append("- " + ITEMS[item][5])
	game.set_notes("\n".join(lines) if not lines.is_empty() else "- costurar o boneco")


func _fold_futon() -> void:
	game.add_note("futon", _futon, "Olhar", "Está dobrado.\nVocê não dobrou.")
	game.house.get_node("KidsFuton").visible = false
	game.house.get_node("KidsFutonFolded").visible = true


func _drown() -> void:
	var doll_name: String = game.flags.doll_name
	game.step = "banheira"
	game.set_notes("- pôr %s na banheira" % doll_name)
	await game.wait_for_spot("banheira", _tub, "Pôr %s na água" % doll_name)
	game.play(Sfx.stab(), -14.0)
	# Para o fundo do ofurô: no meio, a cabeça entraria na borda.
	game.doll.appear(game.house.at("tub_water", Vector3(0.03, 0.025, -0.28)), 0.6)
	game.doll.rotation = Vector3(-PI / 2.0, game.house.facing("tub", PI), 0.0)
	game.add_note("banheira", _tub, "Olhar", "%s não afunda." % doll_name)
	game.think("%s fica olhando para o teto." % doll_name, 4.0)


## O jogador conta. Em um dos números, ele não é o único.
func _count_to_ten() -> void:
	game.step = "tv"
	game.set_notes("- ligar a TV e apagar as luzes")
	await game.wait_for_spot("tv", game.house.at("tv", Vector3(0.0, 0.7, 0.2)), "Ligar a TV e apagar as luzes")
	game.step = "contando"
	game.begin_scene(true)
	game.set_notes("")
	game.turn_tv_on()
	game.set_mood(Game.Mood.RITUAL)
	await game.wait(2.5)
	game.close_eyes()
	game.player.can_look = false
	game.clear_thought()
	for i in Game.COUNT_WORDS.size():
		if i == 7:
			# Esse quem conta é ela.
			await game.wait(1.6)
			game.say(Game.COUNT_WORDS[i])
			await game.wait(2.2)
			continue
		game.show_center("[E] contar" if i < 2 else "")
		await game.interacted
		game.say("")
		game.show_center(Game.COUNT_WORDS[i])
		await game.wait(0.45)
	await game.wait(1.2)
	game.show_center("")
	game.say("mou ii kai?\n[font_size=22]já posso ir?[/font_size]")
	await game.wait(3.0)
	game.say("")
	game.open_eyes()
	game.end_scene()


func _stab_and_leave() -> void:
	var doll_name: String = game.flags.doll_name
	game.step = "procurar"
	game.give_phone()
	game.think("Só a luz do celular.  [F] liga e desliga", 6.0)
	game.house.get_node("Knife").visible = true
	game.remove_spot("banheira")
	game.call_from(_doll_in_tub, RoundSounds.splash, "Alguma coisa se mexeu na água do banheiro.", 8.0, -8.0)
	game.show_goal("procurar %s na banheira" % doll_name)
	await game.wait_for_spot("furar", _doll_in_tub, "Achei você, %s" % doll_name)
	game.step = "furando"
	game.call_from(_doll_in_tub, Callable(), "A faca está na borda da banheira.")
	game.show_goal("furar %s com a faca" % doll_name)
	game.think("A faca já estava na borda. Você não a trouxe.", 5.0)
	game.add_spot("furar", _doll_in_tub, "Furar", _stab)
	while game.flags.stabs == 0:
		await game.next_frame()
	# O chão range fora do banheiro: quem vai ver dá as costas a ele.
	var outside := game.house.at("washtub", Vector3(1.9, 0.1, 0.0))
	game.call_from(outside, RoundSounds.creak, "Já chega.\nMelhor não ficar aqui.")
	game.show_goal("sair do banheiro")
	# Basta virar as costas. Quem volta para conferir não o encontra mais.
	while game.player.global_position.distance_to(game.doll.global_position) < 3.4 or game.doll.is_seen():
		await game.next_frame()
	game.step = "furou"
	game.set_notes("")
	_empty_tub()


func _stab() -> void:
	game.flags.stabs += 1
	game.play(Sfx.stab(), -3.0)
	game.player.camera.rotation.x -= 0.03
	if game.flags.stabs == 1:
		game.think("Agora é a vez de %s." % game.flags.doll_name, 5.0)


func _empty_tub() -> void:
	game.doll.vanish()
	game.house.get_node("Knife").visible = false
	game.remove_spot("furar")
	game.add_note("banheira", _tub, "Olhar", "Só água.")


func _second_talk() -> void:
	var terminal := game.terminal
	var stabs: int = game.flags.stabs
	game.step = "conversa"
	game.set_notes("")
	game.sit_down()
	await terminal.pause(1.5)
	if stabs == 1:
		await terminal.her("uma vez só.", 1.4)
		await terminal.her("da outra vez foram mais.", 2.0)
	else:
		await terminal.her("%s vezes." % game.number_word(stabs), 1.4)
		await terminal.her("eu contei.", 1.6)
	# A unha liga o boneco a alguém: a escolha da costura responde aqui.
	if game.flags.used_own_nail:
		await terminal.her("dessa vez não doeu em mim.", 2.4)
	else:
		await terminal.her("eu senti." if stabs == 1 else "eu senti todas.", 2.8)
	await terminal.her("%s é um nome bonito." % game.flags.doll_name.to_lower(), 1.2)
	await terminal.her("eu já tinha um nome.", 2.2)
	var before: int = game.flags.looked_back
	await terminal.her("não olha para trás agora.", 0.2)
	var waited := 0.0
	while waited < 11.0 * terminal.haste and game.flags.looked_back == before:
		await game.next_frame()
		waited += get_process_delta_time()
	if game.flags.looked_back != before:
		terminal.rewrite_last("eu pedi para não olhar.")
		while not terminal.visible:
			await game.next_frame()
		await terminal.pause(3.5)
	else:
		await terminal.her("obrigada. já passou.", 2.5)
	await terminal.her("agora é a minha vez.", 1.2)
	await terminal.her("mou ii kai? já posso ir?")
	game.flags.said_come = await terminal.ask_choice(["Mada da yo (ainda não)", "Mou ii yo (pode vir)"]) == 1
	await terminal.her("então corre." if game.flags.said_come else "está bem. vou contar.", 1.0)
	game.stand_up()
