## Plano: ending (id do final; sem ele, won) e os casos de borda: way ("porta",
## "relogio" ou "costura", como as 5h chegam), wrong_first (erra o nome antes),
## refused (o nome não é oferecido), gathers (acha as folhas aqui), dry (gasta os goles e enche de novo).
extends "res://tools/play/bot.gd"

const PAGES := ["ultima", "luz", "cabana", "lenco", "achou", "convite"]
const BRANCHES := {
	"venceu": {"ending": "won", "dry": true, "flags": {"gulps": 1}, "memory": {"name": "Bia", "endings": ["burned"]}},
	"queimou": {"ending": "burned", "flags": {"gulps": 0}},
	"trocou": {"ending": "swapped_place"},
	"amanheceu": {"ending": "too_late", "way": "relogio"},
	"saiu": {"ending": "too_late", "way": "porta"},
	"hora_na_cena": {"ending": "too_late", "way": "costura"},
	"nome": {"ending": "unplayed", "wrong_first": true, "flags": {"pages": PAGES, "used_own_nail": true}},
	"sem_paginas": {"ending": "swapped_place", "refused": true, "flags": {"pages": ["ultima", "luz", "cabana", "lenco", "achou"]}},
	"com_sal": {"ending": "too_late", "way": "porta", "refused": true, "flags": {"pages": PAGES, "salt_used_on_her": true}},
	"tarde_demais_antes": {"ending": "too_late", "way": "tempo", "flags": {"hideouts": ["TubSpot", "KidsWardrobeSpot"]}},
}
const Unsewing := preload("res://scripts/endings/unsewing.gd")


func play() -> void:
	var ending: String = plan.get("ending", "won")
	await _open()
	if plan.get("gathers", false):
		await _gather()
	match ending:
		"won", "burned":
			await _win()
			if ending == "won":
				await use("porta")
			else:
				await _burn()
		"swapped_place":
			await _swap()
		"unplayed":
			await _unplay()
		"too_late":
			await _be_late()
	await until(func() -> bool: return game.ended, 60.0, "acabar o final " + ending)
	check(game.black.color.a == 1.0 and not game.terminal.visible, "o final acaba na tela preta")
	var saved := Memory.load_all()
	check(saved.get("finished", false), "a memória diz que o jogo terminou")
	var expected: Array = plan.get("memory", {}).get("endings", []) + [ending]
	check(saved.get("endings", []) == expected, "finais vistos: %s" % [saved.get("endings")])
	check(Game.has_save({"chapter": 6, "saves": saved.get("saves", {})}), "dá para recomeçar do capítulo 6")
	check(game.flags.ending == ending, "o final foi %s, e não %s" % [game.flags.ending, ending])


## Do armário ao tópico, e as escolhas na casa.
func _open() -> void:
	await until(func() -> bool: return game.step == "acordar" and game.black.color.a < 0.2, 12.0, "abrir os olhos")
	check(game.player.is_hidden and game.must_stay_hidden, "começa dentro do armário")
	await secs(1.5)
	await shot("armario")
	await until(func() -> bool: return not game.must_stay_hidden, 8.0, "poder sair")
	await tap(KEY_E)
	await secs(1.2)
	check(not game.player.is_hidden, "saiu do armário")
	await shot("fora_do_armario")
	await use("pc")
	await until(func() -> bool: return was_told("ainda estou brincando"), 12.0, "a mensagem")
	await secs(0.5)
	await shot("topico")
	await tap(KEY_ESCAPE)
	await secs(0.3)
	check(not game.seated and game.step == "escolher", "levantou, e a casa está livre")
	await check_light("casa")


## Quem não achou as folhas antes ainda acha as seis agora, e dá tempo.
func _gather() -> void:
	for id: String in Diary.PAGES:
		if id not in game.flags.pages:
			await use("pagina_" + id)
			await secs(0.8)
			check(tree.paused, "a leitura abre: " + id)
			await tap(KEY_E)
			await secs(0.3)
	check(game.diary.found() == Diary.TOTAL and not tree.paused, "as seis folhas: %s" % [game.flags.pages])
	check(game.clock < 110.0, "sobra tempo para a costura: %.0f" % game.clock)


func _cup() -> void:
	await use("copo")
	var chapter := _chapter()
	check(chapter.water.is_carried() and chapter.water.gulps > 0, "o copo tem sal")
	if plan.get("dry", false):
		while chapter.water.gulps > 0:
			await tap(KEY_Q, 0.3)
			await secs(0.2)
		await use("sal")
		check(chapter.water.gulps == SaltWater.GULPS, "a cozinha enche o copo")


func _win() -> void:
	await _cup()
	await route(near("banheira"))
	await aim(game.house.at("tub", Vector3(0.08, 0.5, 0.13)))
	await shot("banheira")
	key(KEY_Q, true)
	await secs(0.5)
	check(game.find_spot("banheira").label.begins_with("Jogar o copo"), "com sal na boca, dá para jogar o copo")
	await tap(KEY_E)
	key(KEY_Q, false)
	await secs(1.4)
	await shot("copo")
	for turn in 2:
		await until(func() -> bool: return _is_writing(), 12.0, "poder escrever")
		await type("xeu ven")
		await secs(1.4)
		await shot("eu_venci_%d" % (turn + 1))
		await type("ci")
		await secs(3.0)
	check(not _won_part()._drip, "a torneira parou")
	await until(func() -> bool: return _is_writing(), 8.0, "a terceira")
	await type("e")
	await until(func() -> bool: return game.step == "pulso", 3.0, "a mão")
	await secs(0.4)
	await shot("pulso")
	await type("u venci")
	await until(func() -> bool: return game.step == "letra_dela", 6.0, "a letra dela")
	await secs(3.0)
	await shot("letra_dela")
	await secs(4.8)
	await shot("letra_dela_inteira")
	await until(func() -> bool: return game.step == "ela_conta", 8.0, "ela contar")
	await secs(6.0)
	await shot("ela_conta")
	await until(func() -> bool: return game.step == "depois" and game.black.color.a < 0.1, 20.0, "a casa de novo")
	check(game.player.can_walk and not game.busy, "livre depois de vencer")
	await secs(0.5)
	await shot("depois")


func _burn() -> void:
	check(game.find_spot("lanterna").label == "Olhar", "sem o boneco não há o que queimar")
	await use("banheira")
	await secs(0.4)
	await shot("no_colo")
	await route(game.house.at("veranda", Vector3(3.6, 0.0, -3.6)))
	await route(game.house.at("veranda", Vector3(0.0, 0.0, 0.0)))
	await route(game.house.at("lantern", Vector3(-0.8, 0.0, 0.1)))
	await aim(game.find_spot("lanterna").at)
	check(game.spot_in_reach().get("label", "") == "Queimar", "a lanterna aceita o boneco")
	await tap(KEY_E)
	await secs(3.3)
	await shot("na_lanterna")
	await until(func() -> bool: return _light_of("burned") > 1.2, 12.0, "o fogo")
	await secs(1.5)
	await shot("fogo")
	await until(func() -> bool: return game.step == "ultima_mensagem", 30.0, "o fogo acabar")
	check(not game.busy, "livre no silêncio")
	await shot("cinza")
	await secs(3.5)
	await route(game.house.at("lantern", Vector3(-1.7, 0.0, 0.1)))
	await route(game.house.at("veranda", Vector3(0.0, 0.0, 0.0)))
	await use("pc")
	await until(func() -> bool: return game.terminal._input_line.visible, 25.0, "poder escrever para ela")
	await shot("ainda_estou")
	game.terminal._input_line.text_submitted.emit("oi?")


func _unsew() -> void:
	await use("banheira")
	await secs(0.4)
	await shot("boneco_no_colo")
	await use("costura")
	await until(func() -> bool: return _unsewing() != null and _unsewing().table != null, 5.0, "a mesa")
	await secs(3.0)
	await shot("costurado")
	var table := _unsewing().table
	for n in range(SewingTable.STITCHES - 1, 0, -1):
		await until(func() -> bool: return _unsewing()._hint.text != "", 8.0, "o ponto %d" % n)
		var toward := KEY_A if table.stitch_side(n) > 0.0 else KEY_D
		key(toward, true)
		await secs(0.8)
		if n in [7, 4, 1]:
			await shot("soltando_%d" % n)
		await secs(0.9)
		key(toward, false)
	await until(func() -> bool: return game.step == "tirar_unha" and _unsewing()._hint.text != "", 8.0, "ver a unha")
	await shot("unha")
	await tap(KEY_E)
	await secs(3.2)
	await shot("lenco")
	await until(func() -> bool: return game.step == "decidir_costura" and _unsewing()._hint.text != "", 12.0, "decidir")
	await shot("decidir")
	if plan.get("refused", false):
		await tap(KEY_A, 1.0)
		await secs(0.6)
		check("Olhar" in _unsewing()._hint.text and not "nome" in _unsewing()._hint.text, "o nome não é oferecido")
		await tap(KEY_E)
		await secs(0.6)
		await shot("recusa")
		check(not game.terminal.visible and game.step == "decidir_costura", "recusa sem travar")


func _swap() -> void:
	await _unsew()
	await tap(KEY_D, 1.6)
	await secs(0.6)
	await shot("tesoura")
	await tap(KEY_E)
	await until(func() -> bool: return game.step == "costura_corte", 3.0, "a tesoura")
	await secs(3.6)
	await tap(KEY_E, 2.4)
	await until(func() -> bool: return game.step == "fechando", 25.0, "a sua unha")
	await secs(4.5)
	await shot("fechando")
	await until(func() -> bool: return game.step == "debaixo_da_agua" and game.black.color.a < 0.05, 20.0, "a água")
	await shot("debaixo_da_agua")
	_check_sight(game.house.at("tub", Vector3(0.08, 1.0, 1.08)), "de dentro da água, ela")
	await until(func() -> bool: return game.step == "debaixo_da_agua" and game.black.color.a > 0.95, 12.0, "ela sair")
	await until(func() -> bool: return game.black.color.a < 0.05, 8.0, "a água de novo")
	await shot("sozinho")
	await until(func() -> bool: return game.step == "ela_escreve" and game.black.color.a < 0.05, 15.0, "ela no computador")
	await secs(1.0)
	await shot("ela_escreve")
	_check_sight(game.house.at("computer", Vector3(0.0, 0.9, 0.85)), "ela escrevendo")
	await until(func() -> bool: return game.terminal._input_line.visible, 15.0, "a sua vez de escrever")
	for i in 24:
		await tap(KEY_K)
	await until(func() -> bool: return was_told("não vou esquecer"), 20.0, "a resposta dela")
	await shot("resposta")
	await until(func() -> bool: return game.step == "sapatos" and game.black.color.a < 0.05, 15.0, "a entrada")
	await secs(1.0)
	await shot("sapatos")
	_check_sight(game.house.at("step", Vector3(0.2, 0.15, -0.1)), "os sapatos")


## Nenhuma luz pequena dentro de parede ou de móvel.
func _check_lamps() -> void:
	var shape := SphereShape3D.new()
	shape.radius = 0.08
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = Doll.SIGHT_MASK
	query.exclude = [game.player.get_rid()]
	var lamps := game.find_children("Light", "OmniLight3D", true, false).map(func(light: Node) -> Node: return light.get_parent())
	check(lamps.size() == 7, "as sete luzes pequenas: %d" % lamps.size())
	for lamp: Node3D in lamps:
		query.transform = Transform3D(Basis.IDENTITY, lamp.global_position + Vector3.UP * 0.2)
		var hits := game.get_world_3d().direct_space_state.intersect_shape(query)
		check(hits.is_empty(), "luz dentro de %s, em %s" % [hits.map(func(hit: Dictionary) -> String: return str(hit.collider.get_parent().name)), lamp.global_position])


## Da câmera que está valendo até [param target] não há parede nem móvel.
func _check_sight(target: Vector3, what: String) -> void:
	var from := tree.root.get_camera_3d().global_position
	var query := PhysicsRayQueryParameters3D.create(from, target, Doll.SIGHT_MASK, [game.player.get_rid()])
	var hit := game.get_world_3d().direct_space_state.intersect_ray(query)
	check(hit.is_empty(), "%s: %s no meio, de %s" % [what, "" if hit.is_empty() else str(hit.collider.get_parent().name), from])


func _unplay() -> void:
	await _unsew()
	await tap(KEY_A, 1.6)
	await secs(0.6)
	check("nome" in _unsewing()._hint.text, "dá para escrever o nome")
	check(Unsewing.is_her_name(" " + _her_name().to_upper() + " "), "o nome vale em maiúsculas e com espaço")
	if plan.get("wrong_first", false):
		await _say_name("Momo")
		check(game.step == "decidir_costura" and _unsewing().wrong_names == 1, "nome errado deixa tentar de novo")
		await shot("nome_errado")
		# E dá para levantar, voltar e achar tudo como ficou.
		await tap(KEY_S)
		await until(func() -> bool: return game.step == "escolher", 6.0, "levantar da mesa")
		await secs(0.2)
		check(game.find_spot("costura").label == "Voltar à costura", "a costura continua aberta")
		await secs(1.0)
		await use("costura")
		await until(func() -> bool: return _unsewing() != null and game.step == "decidir_costura" and _unsewing()._hint.text != "", 8.0, "voltar à costura")
		await tap(KEY_A, 1.6)
		await secs(0.6)
	await _say_name(_her_name().to_lower())
	await until(func() -> bool: return game.step == "responder", 4.0, "o nome certo")
	for answer: int in [KEY_1, KEY_2]:
		await until(func() -> bool: return game.terminal._choices.get_child_count() == 2, 25.0, "ela perguntar")
		await shot("mou_ii_kai")
		await tap(answer)
		await secs(1.0)
	await secs(3.5)
	await shot("murcho")
	await until(func() -> bool: return game.step == "luzes" and game.black.color.a < 0.05, 20.0, "as luzes")
	await shot("luzes")
	_check_lamps()
	if game.house.rooms.is_empty():
		await route(game.house.at("door_sewing", Vector3(0.0, 0.0, 0.6)))
		await route(game.house.at("veranda", Vector3(-3.6, 0.0, -3.6)))
		await aim(game.house.at("veranda", Vector3(0.35, 0.9, -0.15)))
		await shot("ela_de_longe")
		await route(game.house.at("veranda", Vector3(-3.6, 0.0, 0.0)))
		await aim(game.house.at("veranda", Vector3(0.35, 0.8, -0.15)))
		await shot("ela_na_varanda")
		await route(game.house.at("veranda", Vector3(-2.2, 0.0, 0.0)))
	else:
		var her := game.house.at("veranda", Vector3(4.73, 0.8, -0.09))
		await route(game.house.at("door_altar", Vector3(0.0, 0.0, 1.5)))
		await aim(game.house.at("veranda", Vector3(0.0, 0.8, 0.0)))
		await shot("ela_de_longe")
		await route(game.house.at("veranda"))
		await aim(her)
		await shot("ela_na_varanda")
		check(game.step == "luzes", "da porta do altar, ela ainda está lá")
		_check_sight(her, "ela na varanda")
		await route(game.house.at("veranda", Vector3(2.4, 0.0, 0.0)))
	await until(func() -> bool: return not game.find_spot("luz").is_empty(), 12.0, "a luz que sobrou")
	await shot("so_a_luz")
	await use("luz")
	await secs(0.5)
	await shot("com_a_luz")
	await use("altar")
	await until(func() -> bool: return game.step == "altar", 3.0, "o altar")
	await secs(8.0)
	await shot("altar")
	await secs(4.5)
	await shot("mou_ii_yo")


func _be_late() -> void:
	match plan.way:
		"porta":
			if plan.get("refused", false):
				await _unsew()
				await tap(KEY_S)
				await until(func() -> bool: return game.step == "escolher", 6.0, "levantar da mesa")
				await secs(1.0)
			await use("porta")
			check(_chapter()._choice.is_empty(), "a primeira vez na porta não decide nada")
			await secs(0.3)
			await tap(KEY_E)
		"relogio":
			await use("relogio")
			await secs(0.4)
			await shot("relogio")
			await tap(KEY_E)
			await secs(1.0)
			check(game.clock > 101.0, "os ponteiros correm")
		"costura":
			# A hora vira no meio da cena: a cena termina, e só então amanhece.
			await use("banheira")
			await use("costura")
			await until(func() -> bool: return _unsewing() != null and _unsewing().table != null, 5.0, "a mesa")
			game.advance_clock(100.0)
			await secs(3.0)
			check(game.step == "descostura", "as 5h não interrompem a costura")
			for n in range(SewingTable.STITCHES - 1, 0, -1):
				var toward := KEY_A if _unsewing().table.stitch_side(n) > 0.0 else KEY_D
				await until(func() -> bool: return _unsewing()._hint.text != "", 8.0, "o ponto %d" % n)
				await tap(toward, 1.7)
			await until(func() -> bool: return game.step == "tirar_unha" and _unsewing()._hint.text != "", 8.0, "ver a unha")
			await tap(KEY_E)
			await until(func() -> bool: return game.step == "decidir_costura" and _unsewing()._hint.text != "", 15.0, "decidir")
			await tap(KEY_S)
		"tempo":
			# Parado: a casa insiste um pouco, o relógio anda, e a noite acaba sozinha.
			var before := game.clock
			await secs(70.0)
			check(game.clock > before + 1.5 and _chapter()._nudges == 1, "o relógio anda e a casa insiste")
			await use("pc")
			await secs(0.5)
			game.advance_clock(100.0)
			await secs(1.0)
			check(game.seated and game.step == "escolher", "as 5h esperam quem está lendo")
			await tap(KEY_ESCAPE)
	if plan.way != "porta":
		await until(func() -> bool: return game.step == "amanheceu", 14.0, "as cinco horas")
		await until(func() -> bool: return not game.find_spot("sair").is_empty(), 20.0, "poder sair")
		await secs(1.0)
		await shot("manha")
		await use("sair")
	await until(func() -> bool: return game.step == "rua" and game.black.color.a < 0.05, 30.0, "a rua")
	await secs(2.5)
	await shot("rua")
	await until(func() -> bool: return game.step == "chuvisco", 12.0, "o chuvisco")
	await secs(1.0)
	await shot("chuvisco_1")
	await secs(6.5)
	await shot("chuvisco_todas")


# --- Mãos do robô -------------------------------------------------------------------------

func type(text: String) -> void:
	for letter in text:
		var event := InputEventKey.new()
		event.unicode = letter.unicode_at(0)
		event.keycode = OS.find_keycode_from_string(letter.to_upper()) if letter != " " else KEY_SPACE
		event.pressed = true
		Input.parse_input_event(event)
		await secs(0.05)
		event = event.duplicate()
		event.pressed = false
		Input.parse_input_event(event)
		await secs(0.03)


func _say_name(name: String) -> void:
	await tap(KEY_E)
	await until(func() -> bool: return game.terminal._input_line.visible, 3.0, "o campo do nome")
	game.terminal._input_line.text = name
	await shot("campo_do_nome")
	game.terminal._input_line.text_submitted.emit(name)
	await secs(1.5)


## Montado aqui para não aparecer escrito numa busca pelo código.
func _her_name() -> String:
	return PackedByteArray([65, 107, 97, 114, 105]).get_string_from_ascii()


func _chapter() -> Chapter:
	return _part("res://scripts/chapters/c6_ending.gd")


func _won_part() -> Chapter:
	return _part("res://scripts/endings/won.gd")


func _unsewing() -> Unsewing:
	return _part("res://scripts/endings/unsewing.gd") as Unsewing


func _is_writing() -> bool:
	var part := _won_part()
	return part != null and part._listening


func _light_of(ending: String) -> float:
	var part := _part("res://scripts/endings/%s.gd" % ending)
	return part._light.light_energy if part != null else 0.0


func _part(path: String) -> Chapter:
	for node in game.get_children():
		if node is Chapter and node.get_script().resource_path == path and not node.is_queued_for_deletion():
			return node
	return null
