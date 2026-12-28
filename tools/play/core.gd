## O núcleo sozinho: relógio, pausa, opções da linha de comando e memória.
extends "res://tools/play/bot.gd"

const BRANCHES := {"servicos": {}}


func play() -> void:
	game.open_eyes(0.5)
	game.close_eyes()
	await secs(1.0)
	check(game.black.color.a == 1.0, "fechar os olhos cancela a abertura")
	await _clock_and_pause()
	_options()
	check(Memory.path != Memory.PATH, "a memória é a de teste")
	var save: Dictionary = Memory.load_all()
	check(Game.has_save(save) and save.saves.has("1"), "o capítulo 1 foi salvo no começo")
	check(not save.has("left_at"), "salvar o capítulo não conta como visita")


func _clock_and_pause() -> void:
	var rang := [0]
	game.clock_ran_out.connect(func() -> void: rang[0] += 1)
	game.advance_clock_to(25.0)
	game.advance_clock_to(10.0)
	check(game.clock_text() == "03:25", "o relógio nunca volta: " + game.clock_text())
	game.run_clock(60.0)
	await secs(2.0)
	check(absf(game.clock - 27.0) < 0.2, "o relógio anda com o tempo: %.1f" % game.clock)
	var before := game.clock
	var done := [false]
	_wait_one_second(done)
	tree.paused = true
	await secs(3.0)
	check(game.clock == before and not done[0], "a pausa para o relógio e as esperas")
	tree.paused = false
	await secs(1.2)
	check(done[0] and game.clock > before, "tudo volta depois da pausa")
	game.advance_clock(500.0)
	game.advance_clock(1.0)
	await secs(0.2)
	check(game.clock_text() == "05:00" and rang[0] == 1, "às 5h avisa uma vez só")


func _wait_one_second(done: Array) -> void:
	await game.wait(1.0)
	done[0] = true


func _options() -> void:
	var options := Game.read_options(["--chapter=3", "--flag=swapped:true", "--flag=stabs:5", "--flag=your_name:Bia", "--flag=pages:[\"a\"]"])
	check(options == {"chapter": 3, "flags": {"swapped": true, "stabs": 5.0, "your_name": "Bia", "pages": ["a"]}}, "opções: %s" % options)
	check(Game.read_options([]).is_empty() and Game.read_options(["--continue"]) == {"resume": 0}, "opções sem capítulo")
