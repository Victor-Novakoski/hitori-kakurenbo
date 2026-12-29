## Menu inicial, pausa, opções salvas e relidas, continuar e voltar ao encerramento.
## Troca de cena várias vezes: game é o jogo aberto agora, ou inválido no menu.
extends "res://tools/play/bot.gd"

const BRANCHES := {
	"primeira_vez": {"part": "_first_time"},
	"pausa": {"part": "_pauses"},
	"opcoes": {"part": "_options"},
	"encerramento": {"part": "_ending"},
	"jogo_novo": {"part": "_new_game"},
	"rodadas": {"part": "_rounds"},
	"servicos": {"part": "_services"},
}

var menu: MainMenu


func play() -> void:
	await call(plan.part)


## Aviso, começar, sair no meio, continuar e começar de novo.
func _first_time() -> void:
	await _go_to_menu({}, false)
	check(_items() == ["Entendi"], "a primeira abertura mostra o aviso: %s" % [_items()])
	_check_house()
	await secs(1.5)
	await shot("aviso")
	await _press("Entendi")
	check(_items() == ["Começar", "Opções", "Sair"], "menu sem partida: %s" % [_items()])
	await secs(1.5)
	await shot("menu")
	await _press("Começar")
	await _wait_game()
	check(game.chapter == 1 and Memory.load_all().chapter == 1, "Começar abre o capítulo 1")
	game.memory.name = "Bia"
	game.memory.unfinished = true
	await _leave()
	var memory := Memory.load_all()
	check(memory.unfinished and memory.has("left_at"), "sair para o menu conta como sair: %s" % memory)
	check(_items() == ["Continuar", "Começar", "Opções", "Sair"], "menu com partida: %s" % [_items()])

	memory.chapter = 3
	memory.saves["3"] = {"flags": {"stabs": 4.0, "your_name": "Bia"}, "clock": 30.0}
	await _go_to_menu(memory)
	await _press("Começar")
	check(_items() == ["Não, voltar", "Sim"], "Começar com partida pergunta antes")
	await shot("confirmar")
	await tap(KEY_ESCAPE)
	await secs(0.1)
	check(_items().size() == 4, "Esc volta da pergunta")
	await _press("Continuar")
	await _wait_game()
	check(game.chapter == 3 and game.flags.stabs == 4 and game.clock >= 30.0, "Continuar volta ao capítulo 3 com as escolhas")
	await _leave()
	await _press("Começar")
	await _press("Sim")
	await _wait_game()
	check(game.chapter == 1 and game.flags.stabs == 0, "Sim começa do início")


## Começar com uma partida no meio: ela não conhece ninguém. Continuar ainda conhece.
func _new_game() -> void:
	var saved := {"flags": {"your_name": "Bia"}, "clock": 0.0}
	var memory := {
		"name": "Bia", "unfinished": true, "left_at": 1.0, "chapter": 1, "runs": 2, "finished": true,
		"endings": ["won"], "outcome": 1, "round_2": 2, "saves": {"1": saved, "6": saved},
	}
	await _go_to_menu(memory.duplicate(true))
	await _press("Continuar")
	await _wait_game()
	await _hear_her(func() -> bool: return was_told("eu lembro de você, bia"))
	check(was_told("por que você saiu?"), "Continuar: ela lembra que você saiu")
	await _leave()

	await _go_to_menu(memory.duplicate(true))
	await _press("Começar")
	await _press("Sim")
	await _wait_game()
	await _hear_her(func() -> bool: return game.terminal._input_line.visible)
	check(was_told("quem está aí?"), "Começar pergunta o nome")
	for words: String in ["lembro de você", "por que você saiu", "de novo?", "bia"]:
		check(not was_told(words), "Começar não mostra: " + words)
	await shot("pergunta_o_nome")
	# Fechar antes de responder não traz o nome antigo de volta.
	check(not Memory.load_all().has("name"), "o nome antigo saiu da memória")
	game.terminal._input_line.text_submitted.emit("Caio")
	await until(func() -> bool: return was_told("caio."), 15.0, "ela diz o nome novo")
	await until(func() -> bool: return Memory.load_all().get("name", "") == "Caio", 5.0, "o nome novo fica salvo")
	var after := Memory.load_all()
	for key: String in ["runs", "endings", "finished", "outcome", "round_2"]:
		check(str(after.get(key)) == str(JSON.parse_string(JSON.stringify(memory[key]))), "%s fica: %s" % [key, after.get(key)])
	check(after.saves.has("6"), "o começo do encerramento fica")
	await _leave()
	check("Voltar ao encerramento" in _items(), "ainda dá para voltar ao encerramento: %s" % [_items()])


## Quem saiu no meio do capítulo 3 volta à rodada em que estava, com o papel que tinha.
func _rounds() -> void:
	for number: int in [2, 3]:
		for swapped: bool in [false, true]:
			var where := "rodada %d, %s" % [number, "trocado" if swapped else "escondido"]
			var hideouts := [] if swapped else ["GuestWardrobeSpot"]
			var flags := {"round": float(number), "swapped": swapped, "gulps": 2.0, "hideouts": hideouts, "your_name": "Bia", "doll_name": "Momo"}
			await _go_to_menu({"name": "Bia", "unfinished": true, "chapter": 3, "saves": {"3": {"flags": flags, "clock": 50.0}}})
			await _press("Continuar")
			await _wait_game()
			check(game.chapter == 3 and game.flags.round == number, "%s: voltou à rodada %d" % [where, game.flags.round])
			check(game.flags.swapped == swapped and game.flags.gulps == 2 and game.flags.hideouts == hideouts, "%s: papel, água e esconderijo voltam: %s" % [where, game.flags])
			check(game.doll._arm_left.visible == swapped, where + ": o braço só falta a quem se escondeu")
			# O respiro vem antes de cada rodada.
			await secs(1.5)
			await use("respiro")
			var script := "round_%d.gd" % number
			await until(func() -> bool: return _part(script) != null, 20.0, where + " começar")
			if number == 2:
				await use("copo")
			elif not swapped:
				await until(func() -> bool: return game.can_hide, 20.0, where + ": poder se esconder")
			if swapped:
				await until(func() -> bool: return game.step == "contar", 20.0, where + ": contar e procurar")
			check(game.player.can_walk and not game.busy, where + ": o jogador fica livre")
			await shot("rodada_%d_%s" % [number, "trocado" if swapped else "escondido"])


## A parte de capítulo em jogo que vem do arquivo [param file], ou null.
func _part(file: String) -> Chapter:
	for child in game.get_children():
		if child is Chapter and (child.get_script() as Script).resource_path.ends_with(file):
			return child
	return null


## Vai ao computador e espera a conversa chegar em [param done].
func _hear_her(done: Callable) -> void:
	await use("pc")
	await until(done, 40.0, "a conversa começar")


func _pauses() -> void:
	# De pé: relógio e esperas param.
	game.run_clock(60.0)
	await secs(0.5)
	var done := [false]
	_wait_a_little(done)
	await tap(KEY_ESCAPE)
	check(tree.paused and game.pause_menu.visible, "Esc pausa")
	var clock := game.clock
	await secs(2.0)
	await shot("pausa")
	check(game.clock == clock and not done[0], "a pausa para o relógio e as esperas")
	await _press("Opções")
	await shot("pausa_opcoes")
	await tap(KEY_ESCAPE)
	await secs(0.1)
	check(tree.paused and "Sair para o menu" in _items(), "Esc nas opções volta à pausa")
	await tap(KEY_ESCAPE)
	check(not tree.paused and not game.pause_menu.visible, "Esc fecha a pausa")
	await secs(1.0)
	check(done[0] and game.clock > clock, "tudo volta depois da pausa")
	game.stop_clock()

	# Folha do diário: Esc só a fecha, e o seguinte pausa.
	await use("diario")
	await secs(0.6)
	check(tree.paused, "o diário pausa")
	await tap(KEY_ESCAPE)
	await secs(0.2)
	check(not tree.paused and not game.pause_menu.visible, "Esc só fecha o diário")
	await tap(KEY_ESCAPE)
	check(tree.paused and game.pause_menu.visible, "o Esc seguinte pausa")
	await _press("Continuar")
	check(not tree.paused, "Continuar fecha a pausa")

	# No computador, digitando: a pausa devolve o cursor ao texto.
	game.sit_down()
	game.terminal.ask_text("seu nome")
	await secs(0.2)
	await tap(KEY_ESCAPE)
	check(tree.paused, "Esc pausa no computador")
	await shot("pausa_computador")
	await _press("Continuar")
	check(not tree.paused and game.terminal._input_line.has_focus(), "o cursor volta para o texto")
	check(game.terminal.visible, "a pausa não fecha o computador")
	game.terminal.can_leave = true
	await tap(KEY_ESCAPE)
	await secs(0.1)
	check(not tree.paused and not game.seated, "podendo levantar, Esc levanta")


func _options() -> void:
	await _go_to_menu({})
	await secs(1.5)
	await _press("Opções")
	await shot("opcoes")
	var page := menu.screen.page as OptionsPage
	# Setas nos números e nas escolhas.
	page.controls.volume.grab_focus()
	for i in 4:
		await tap(KEY_LEFT)
	await tap(KEY_DOWN)
	await tap(KEY_RIGHT)
	await tap(KEY_DOWN)
	await tap(KEY_RIGHT)
	await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	await tap(KEY_DOWN)
	for i in 5:
		await tap(KEY_RIGHT)
	check(absf(db_to_linear(AudioServer.get_bus_volume_db(0)) - 0.8) < 0.01, "o volume vale na hora")
	check(Settings._limiter().ceiling_db == -9.0, "o teto dos sons fortes vale na hora")
	# O mouse: clique numa escolha e no meio de um número.
	await _click(page.controls.less_bob)
	await _click(page.controls.quality)
	# Fora do meio exato (1,25), que arredonda para um lado ou outro conforme a janela.
	await _click(page.controls.brightness, 0.6)
	check(is_equal_approx(tree.root.scaling_3d_scale, Settings.QUALITY[0][0]), "a qualidade vale na hora")
	var wanted := {"volume": 0.8, "loud": 1, "sensitivity": 1.1, "invert_y": true, "fov": 75.0, "brightness": 1.4, "fullscreen": false, "quality": 0, "text_size": 0, "less_bob": true, "notice_seen": true}
	_check_settings(wanted, "mudadas")
	check(not Memory.load_all().has("options") and not Memory.load_all().has("volume"), "opções fora da memória")
	Settings.values = Settings.DEFAULTS.duplicate()
	Settings.load_all()
	_check_settings(wanted, "relidas")
	await tap(KEY_ESCAPE)
	await secs(0.1)
	check("Começar" in _items(), "Esc volta das opções")

	await _press("Começar")
	await _wait_game()
	_check_settings(wanted, "no jogo")
	check(game.player.camera.fov == 75.0, "o campo de visão chega ao jogador")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	game.player.can_look = true
	for size: int in [0, 1, 2]:
		Settings.put("text_size", size)
		game.apply_settings()
		game.set_notes("- arroz, na cozinha\n- linha vermelha, no quarto das crianças\n- boneco, na mesa de costura")
		game.think("Os avós. O papai.\nEla não está aqui. Ninguém teve coragem de pôr a foto.", 3.0)
		await secs(1.0)
		await shot("texto_%d" % size)
		await tap(KEY_ESCAPE)
		await _press("Opções")
		await shot("opcoes_texto_%d" % size)
		await tap(KEY_ESCAPE)
		await tap(KEY_ESCAPE)

	# O maior texto também cabe na conversa.
	game.sit_down()
	game.terminal.note("nanashi_07: alguém já fez até o fim? yuki_m: apaguei a tv na metade. não façam isso.")
	game.terminal.ask_choice(["Mada da yo (ainda não)", "Mou ii yo (pode vir)"] as Array[String])
	await secs(0.3)
	await shot("computador_texto_2")
	game.stand_up()

	var file := FileAccess.open(Settings.path, FileAccess.WRITE)
	file.store_string("[options]\nvolume=\"alto\"\nquality=99\nfov=-5\ninvert_y=3\n")
	file.close()
	Settings.load_all()
	check(Settings.values.volume == 1.0 and Settings.values.quality == 2 and Settings.values.fov == 55.0 and Settings.values.invert_y == false, "arquivo estragado não quebra: %s" % Settings.values)
	Settings.values = Settings.DEFAULTS.duplicate()
	game.apply_settings()


func _ending() -> void:
	var saved := {"flags": {"swapped": true, "stabs": 2.0, "your_name": "Bia", "pages": ["luz"]}, "clock": 100.0}
	await _go_to_menu({"name": "Bia", "saves": {"6": saved}, "runs": 1})
	check("Voltar ao encerramento" not in _items(), "sem final, sem encerramento")
	await _go_to_menu({"name": "Bia", "saves": {"6": saved}, "runs": 1, "finished": true})
	check(_items() == ["Começar", "Voltar ao encerramento", "Opções", "Sair"], "menu depois do final: %s" % [_items()])
	await secs(1.5)
	await shot("depois_do_final")
	await _go_to_menu({"name": "Bia", "saves": {"6": saved}, "runs": 1, "finished": true, "endings": ["swapped_place"]})
	await _press("Finais")
	check(_items() == ["Voltar ao encerramento", "Voltar"], "a página dos finais: %s" % [_items()])
	await secs(1.5)
	await shot("finais")
	await tap(KEY_ESCAPE)
	check("Finais" in _items(), "Esc volta da página dos finais")
	await _press("Finais")
	await _press("Voltar ao encerramento")
	await _wait_game()
	check(game.chapter == 6 and game.flags.swapped and game.flags.stabs == 2 and game.flags.pages == ["luz"], "recomeça do capítulo 6 com as escolhas: %d %s" % [game.chapter, game.flags])
	# Termina na marra: o caminho dos finais é do teste do capítulo 6.
	if not game.ended:
		game._finish()
	await secs(0.2)
	check(Memory.load_all().get("finished", false), "o final fica marcado em finished")
	await shot("fim")
	await tap(KEY_ESCAPE)
	await _wait_menu()
	check("Voltar ao encerramento" in _items() and "Continuar" not in _items(), "depois do fim, Esc volta ao menu: %s" % [_items()])


## O que o núcleo oferece aos capítulos: dica, tela preta e pontos suspensos.
func _services() -> void:
	await _check_calls()
	game.set_hint("[E] Segurar")
	game.begin_scene()
	await secs(0.1)
	check(game._hint.text == "[E] Segurar" and game._hint.is_visible_in_tree(), "a dica aparece numa cena")
	game.end_scene()
	game.set_hint("")
	await game.fade(1.0, 0.3)
	check(game.black.color.a == 1.0, "fade espera ficar preto")
	game.fade(0.0, 5.0)
	game.close_eyes()
	await secs(0.3)
	check(game.black.color.a == 1.0, "close_eyes toma o lugar de fade")
	await game.fade(0.0, 0.0)
	check(game.black.color.a == 0.0, "fade na hora")
	# O pensamento e o texto dela não se cobrem, venha qual vier primeiro.
	game.think("Não é este.\nMas a TV está pulsando.", 3.0)
	await secs(0.5)
	var alone := game._thought.position.y
	game.say(Search.READY)
	await secs(0.1)
	_check_apart("ela falou por cima do pensamento")
	await shot("dois_textos")
	game.think("Vazio.\nEstá quente.", 3.0)
	await secs(0.5)
	_check_apart("o pensamento veio com ela falando")
	game.say("")
	game.think("Sozinho.", 1.0)
	check(is_equal_approx(game._thought.position.y, alone), "sem ela, o pensamento volta ao lugar")
	var before := game._spots.duplicate()
	game.suspend_spots()
	game.suspend_spots()
	check(game.find_spot("altar").is_empty(), "suspender guarda os pontos")
	game.add_note("altar", Vector3.ZERO, "Olhar", "outro")
	check(not game.find_spot("altar").is_empty(), "ponto novo vale durante a suspensão")
	game.resume_spots()
	check(game._spots == before, "os pontos voltam como eram")
	game.resume_spots()
	check(game._spots == before, "devolver duas vezes não apaga nada")


## O menu mostra a casa em que se vai jogar, e a câmera está no jardim dela.
func _check_house() -> void:
	var house := menu.get_node("House") as ChangingHouse
	var japanese := "--house=new" in OS.get_cmdline_user_args()
	check(japanese != house.rooms.is_empty(), "o menu mostra a casa certa")
	if japanese:
		var at := (menu.get_node("Camera") as Camera3D).global_position
		check(house.room_at(at).is_empty() and house.bounds.has_point(Vector2(at.x, at.z)), "a câmera do menu está no jardim: %s" % at)


func _check_apart(when: String) -> void:
	var end := game._thought.position.y + game._thought.get_line_count() * game._thought.get_line_height()
	check(end <= game._her_text.position.y, "%s: o pensamento acaba em %d e ela começa em %d" % [when, end, game._her_text.position.y])


# --- Ajudas -------------------------------------------------------------------

func _go_to_menu(memory: Dictionary, seen_notice := true) -> void:
	Memory.save_all(memory)
	Settings.put("notice_seen", seen_notice)
	tree.change_scene_to_file("res://scenes/menu.tscn")
	await _wait_menu()


func _leave() -> void:
	await tap(KEY_ESCAPE)
	await _press("Sair para o menu")
	await _wait_menu()
	check(not tree.paused, "o menu não fica pausado")


func _wait_menu() -> void:
	await until(func() -> bool: return tree.current_scene is MainMenu and tree.current_scene.screen.page != null, 5.0, "abrir o menu")
	menu = tree.current_scene as MainMenu
	await secs(0.2)


func _wait_game() -> void:
	await until(func() -> bool: return tree.current_scene is Game, 5.0, "abrir o jogo")
	game = tree.current_scene as Game
	game.terminal.haste = 0.35
	await secs(0.3)


func _page() -> MenuPage:
	return (tree.current_scene as MainMenu).screen.page if tree.current_scene is MainMenu else game.pause_menu._screen.page


func _items() -> Array:
	return _page().get_children().filter(func(n: Node) -> bool: return n is Button).map(func(b: Button) -> String: return b.text)


## Desce com a seta até o item e aperta Enter.
func _press(text: String) -> void:
	for i in 14:
		var chosen := tree.root.gui_get_focus_owner() as Button
		if chosen != null and chosen.text == text:
			await tap(KEY_ENTER)
			await secs(0.1)
			return
		await tap(KEY_DOWN)
	check(false, "não chegou com as setas em " + text)


## Clica em [param control], em [param along] da largura dele.
func _click(control: Control, along := 0.5) -> void:
	_page().get_parent().ensure_control_visible(control)
	await secs(0.1)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		var area := control.get_global_rect()
		event.position = tree.root.get_final_transform() * (area.position + area.size * Vector2(along, 0.5))
		event.global_position = event.position
		Input.parse_input_event(event)
		await secs(0.05)


func _wait_a_little(done: Array) -> void:
	await game.wait(1.0)
	done[0] = true


func _check_settings(wanted: Dictionary, when: String) -> void:
	for key: String in wanted:
		var value: Variant = Settings.values[key]
		check(typeof(value) == typeof(wanted[key]) and (absf(value - wanted[key]) < 0.001 if value is float else value == wanted[key]), "opção %s %s: %s, não %s" % [key, when, value, wanted[key]])


## O chamado toca de longe, cresce para quem não vai e se cala para quem chega.
func _check_calls() -> void:
	var at := game.player.global_position + Vector3(6.0, 1.0, 0.0)
	var heard := func() -> Array:
		return game.get_children().filter(func(n: Node) -> bool: return n is AudioStreamPlayer3D and (n as Node3D).global_position.is_equal_approx(at))
	game.call_from(at, Sfx.knock, "", 1.0, -20.0)
	await until(func() -> bool: return not heard.call().is_empty(), 4.0, "o chamado tocar")
	await until(func() -> bool: return heard.call().any(func(n: AudioStreamPlayer3D) -> bool: return n.volume_db > -18.5), 6.0, "o chamado crescer")
	game.player.global_position.x = at.x - 1.0
	# O teste anda mais depressa que o som: só contam os que nascerem daqui em diante.
	for old: Node in heard.call():
		old.free()
	await secs(2.0)
	check(heard.call().is_empty(), "de perto, o chamado se cala")
	game.set_notes("")
