## O diário e as seis folhas, do capítulo 1 ao 3, reabrindo o jogo no meio. Reabre
## direto nos respiros (round 2 e 3): não depende do que acontece nas rodadas.
extends "res://tools/play/bot.gd"

const BRANCHES := {"acha_as_seis": {}, "nao_procura": {"skip": true}}
## [lugar, desvio] de onde olhar a estante.
const SHELF_VIEW := ["bookshelf", Vector3(-0.12, 0.0, 1.4)]

var _first: Game


func play() -> void:
	_first = game
	if plan.get("skip", false):
		await _ignore_all()
	else:
		await _chapter_one()
		await _first_rest()
		await _second_rest()
		await _later_chapters()
	tree.create_timer(0.2).timeout.connect(_first.queue_free)


func _chapter_one() -> void:
	await secs(3.0)
	check(_spots() == ["diario", "pagina_luz", "pagina_ultima"], "folhas do capítulo 1: %s" % [_spots()])
	await _look_from(game.house.at("kids_room", Vector3(-0.1, 0.0, 0.5)), "diario")
	await use("diario")
	await _leaf_through("diario", 1)
	await _find("luz", game.house.at("cushion", Vector3(-0.7, 0.0, -1.3) if game.house.rooms.is_empty() else Vector3(-0.7, 0.0, 0.4)))
	await _find("ultima", game.house.at(SHELF_VIEW[0], SHELF_VIEW[1]))
	# Fechar agora e continuar: as duas continuam achadas.
	check(Memory.load_all().saves["1"].flags.pages == ["luz", "ultima"], "folha achada é salva na hora")
	await _open({"resume": 0})
	check(game.chapter == 1 and game.flags.pages == ["luz", "ultima"], "continuar guarda as folhas: %s" % [game.flags.pages])
	check(_spots() == ["diario"], "folha achada não volta para a casa: %s" % [_spots()])


func _first_rest() -> void:
	await _open({"chapter": 3, "flags": {"round": 2, "pages": game.flags.pages}})
	check(game.step == "respiro", "o respiro veio antes da rodada 2")
	check(_spots() == ["diario", "pagina_achou", "pagina_cabana", "pagina_lenco"], "folhas do capítulo 3: %s" % [_spots()])
	await route(game.house.at("tv_room", Vector3(0.0, 0.0, 1.4)))
	await aim(game.house.at(Diary.LAMP_AT[0], Diary.LAMP_AT[1]))
	await secs(4.5)
	await shot("respiro1")
	check(game.tv_sound.playing, "a TV chia baixo no respiro")
	await _find("achou", game.house.at("low_table", Vector3(0.8, 0.0, 0.5)))
	await _find("lenco", game.house.at("guest_futon", Vector3(1.1, 0.0, -0.5) if game.house.rooms.is_empty() else Vector3(0.0, 0.0, 0.6)))
	await _find("cabana", game.house.at("counter", Vector3(-0.5, 0.0, 1.38)))
	await secs(30.0)
	check(game.step == "respiro", "a rodada espera o jogador")
	var before := game.clock
	await secs(2.0)
	check(game.clock == before, "o relógio para no respiro")
	await use("respiro")
	await secs(0.3)
	check(game.find_spot("respiro").is_empty(), "a luminária encerra o respiro")


func _second_rest() -> void:
	var pages: Array = game.flags.pages.duplicate()
	await _open({"chapter": 3, "flags": {"round": 3, "pages": pages}})
	check(_spots() == ["diario", "pagina_convite"], "folhas do segundo respiro: %s" % [_spots()])
	await _find("convite", game.house.at("tv_room", Vector3(0.0, 0.0, 1.4)))
	await use("respiro")
	await until(func() -> bool: return game.step != "respiro" or game.chapter > 3, 6.0, "acabar o respiro")


func _later_chapters() -> void:
	await _open({"resume": 3})
	check(game.flags.pages.size() == Diary.TOTAL and game.diary.found() == Diary.TOTAL, "as seis na flag pages: %s" % [game.flags.pages])
	await use("diario")
	await _leaf_through("diario_cheio", 7)
	# Esc fecha no meio, sem contar como pedido de sair do jogo.
	await use("diario")
	await secs(0.6)
	await tap(KEY_ESCAPE)
	await secs(0.2)
	check(not tree.paused and not game.pause_menu.visible, "Esc só fecha o diário")
	game.diary.prepare(5)
	check(_spots().is_empty(), "nada do diário no capítulo 5")
	game.diary.prepare(6)
	check(_spots() == ["diario"], "o diário volta no capítulo 6")


## Quem não acha nada segue igual e, mais tarde, ainda encontra tudo na casa.
func _ignore_all() -> void:
	await _open({"chapter": 3, "flags": {"round": 3}})
	await use("respiro")
	await until(func() -> bool: return game.step != "respiro" or game.chapter > 3, 6.0, "seguir sem achar nada")
	await _open({"chapter": 4})
	check(game.flags.pages.is_empty() and _spots().size() == Diary.TOTAL + 1, "as seis ainda na casa: %s" % [_spots()])
	await use("pc")
	await secs(0.3)
	check(_spots().is_empty(), "a casa de 2007 não tem as folhas")


## Fotografa a folha onde está, como quem chega, e a lê.
func _find(id: String, view: Vector3) -> void:
	await _look_from(view, "pagina_" + id)
	await use("pagina_" + id)
	check(id in game.flags.pages, "achou " + id)
	await _leaf_through(id, 1)


func _look_from(view: Vector3, spot: String) -> void:
	await route(view)
	await aim(game.find_spot(spot).at)
	await shot("na_casa_" + spot)


## Lê todas as folhas abertas e confere quantas são e que o jogo espera.
func _leaf_through(name: String, count: int) -> void:
	await secs(0.2)
	check(tree.paused, "o jogo para enquanto se lê " + name)
	var turned := 0
	while tree.paused and turned < 10:
		await secs(0.6)
		await shot("%s_%d" % [name, turned + 1])
		await tap(KEY_E)
		await secs(0.1)
		turned += 1
	check(turned == count, "%s tinha %d folhas, não %d" % [name, turned, count])


## Fecha o jogo e abre de novo, com a mesma memória. O primeiro fica parado e
## escondido até o fim, porque run.gd ainda o consulta.
func _open(start: Dictionary) -> void:
	if game == _first:
		game.process_mode = Node.PROCESS_MODE_DISABLED
		game.visible = false
		game.ui.visible = false
	else:
		game.queue_free()
	await tree.process_frame
	Game.start = start
	game = load("res://scenes/game.tscn").instantiate()
	tree.root.add_child(game)
	tree.current_scene = game
	await secs(2.2)
	game.terminal.haste = 0.35


## Os pontos do diário que estão na casa agora, em ordem alfabética.
func _spots() -> Array:
	var ids: Array = game._spots.map(func(s: Dictionary) -> String: return s.id).filter(func(id: String) -> bool: return id == "diario" or id.begins_with("pagina_"))
	ids.sort()
	return ids
