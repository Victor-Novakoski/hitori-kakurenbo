## Joga o capítulo inteiro e compara a casa de antes com a de depois.
## As escolhas de antes vêm em flags: só mudam o armário do fim.
extends "res://tools/play/bot.gd"

const BRANCHES := {
	"adiantado": {"early": true, "flags": {"hideouts": ["KidsWardrobeSpot"]}},
	"visitas": {"last": "GuestWardrobe"},
	"trocado": {"flags": {"swapped": true, "hideouts": [], "outcome": -1}, "last": "KidsWardrobe", "wanders": true},
	"mamae": {"flags": {"swapped": true, "hideouts": ["ParentsWardrobeSpot"], "outcome": 0}, "last": "ParentsWardrobe", "lost": true},
	"caixas": {"flags": {"hideouts": ["StoreWardrobeSpot"]}, "last": "StoreWardrobe"},
	"lencois": {"flags": {"hideouts": ["LaundryWardrobeSpot", "TubSpot"]}, "last": "LaundryWardrobe"},
}

var _time := 0.0


func play() -> void:
	var chapter: Node = game.get_children().filter(func(n: Node) -> bool: return n is Chapter)[0]
	check(game.step == "olhos_chamado" and game.black.color.a == 1.0, "começa na tela preta")
	var before := _snapshot()
	var started := Time.get_ticks_msec()
	_count_time()
	await until(func() -> bool: return not game.busy, 40.0, "abrir os olhos")
	if plan.get("early", false):
		await _ahead_of_the_house()
		return
	var then: HouseThen = chapter.then
	check(game.player.eye_height < 1.0, "câmera baixa")
	check(game.house.visible, "a casa está à vista")
	check(not game.house.changed, "a casa está no lugar")
	check(_seen("Drawings") and not _seen("CrateModel0") and not _seen("ShoesMan"), "a casa é a de 2007")
	await secs(1.8)
	await shot("banheiro")
	if plan.get("wanders", false):
		# Quem sai do caminho também acha armários vazios, e nada anda sem a quina.
		await use("espiar_ParentsWardrobe")
		await until(func() -> bool: return not game.busy, 10.0, "espiar fora de hora")
		check(game.step == "olhos_criancas", "o tempo só anda na hora")
	# Diante do armário: um ponto contado do cômodo cairia na escrivaninha.
	await route(game.house.at("kids_wardrobe", Vector3(-0.1, 0.0, 1.65)))
	await aim(game.house.at("kids_wardrobe", Vector3(0.0, 0.8, 0.05)))
	await shot("chamado")
	await use("espiar_KidsWardrobe")
	await secs(2.2)
	await shot("espiar")
	await until(func() -> bool: return game.step == "olhos_sapatos", 25.0, "os pais chegarem")
	await aim(game.house.at("door_kids_parents", Vector3(0.0, 0.2, 0.0)))
	await shot("luz_sob_a_porta")
	check(then.has("door_kids") and then.has("door_hall") and then.has("man"), "os pais chegaram")

	await route(game.house.at("genkan", Vector3(0.0, 0.0, -0.7)))
	await aim(game.house.at("step", Vector3(0.1, 0.3, -0.2)))
	await shot("entrada")
	for pair: String in ["man", "woman"]:
		# Meio sapato de folga até o degrau e até a porta: já ficaram enterrados nele.
		var z: float = then._things[pair].global_position.z
		check(z < game.house.get_node("Step").global_position.z - 0.31 and z > game.house.at("front_door").z + 0.17, "sapatos no chão da entrada: " + pair)
	await use("sapatos")
	await secs(1.0)
	await shot("sapatos")
	await until(func() -> bool: return not game.find_spot("porta").is_empty(), 25.0, "a porta")
	await use("porta")
	await secs(4.0)

	await route(game.house.at("veranda", Vector3(-3.6, 0.0, -2.6)))
	await aim(game.house.at("sewing_room", Vector3(1.7, 0.9, 0.2)))
	await shot("verao")
	await route(game.house.at("sewing_room", Vector3(0.0, 0.0, 0.9)))
	await aim(game.house.at("sewing", Vector3(-0.2, 0.7, 0.35)))
	await until(func() -> bool: return chapter._lure == null, 5.0, "a costura parar")
	check(then.has("tea") and not then.has("man"), "verão: chá na costura, sapatos dele a menos")
	await shot("costura")
	await use("vestido")
	await secs(1.6)
	await shot("vestido")
	await until(func() -> bool: return game.step == "olhos_lencois", 25.0, "seguir para os lençóis")

	await use("espiar_LaundryWardrobe")
	await until(func() -> bool: return not game.busy, 25.0, "espiar nos lençóis")
	check(_seen("Clothesline") and not then.has("tea"), "outono: lençóis no varal, sem chá")
	await aim(game.house.at("clothesline", Vector3(-0.275, 1.0, 0.4)))
	await shot("lencois")
	for i in 3:
		await use("chamar")
		await secs(0.1)
		if i == 1:
			await shot("bater")
	await until(func() -> bool: return then.has("cup"), 10.0, "a xícara cair")
	await until(func() -> bool: return not game.find_spot("xicara").is_empty(), 10.0, "poder olhar a xícara")
	await route(game.house.at("veranda", Vector3(0.0, 0.0, 0.0)))
	await aim(game.house.at("garden", Vector3(-1.5, 0.9, 0.0)))
	await shot("chuva")
	await route(game.house.at("kitchen", Vector3(-0.8, 0.0, 0.0)))
	await aim(game.house.at("kitchen", Vector3(0.2, 0.1, -0.5)))
	await shot("xicara")
	await use("xicara")
	await until(func() -> bool: return game.step == "olhos_desenhos", 25.0, "seguir para o quarto")

	await route(game.house.at("veranda", Vector3(3.6, 0.0, -7.2)))
	await aim(game.house.at("garden", Vector3(1.0, 0.9, -0.5)))
	await secs(6.0)
	await shot("neve")
	await route(game.house.at("kids_room", Vector3(-0.1, 0.0, 0.3)))
	await aim(game.house.at("drawings", Vector3(-0.2, 0.8, 0.135)))
	await shot("sem_desenhos")
	check(not _seen("Drawings") and then.drawings_up == 0 and not then.has("futon"), "inverno: parede vazia, um futon a menos")
	for i in 4:
		await use("desenho_%d" % i)
		await secs(0.75)
		if i == 1:
			await aim(game.house.at("drawings", Vector3(-0.2, 0.85, 0.135)))
			await shot("com_desenho")
	check(_seen("Drawings") and then.drawings_up == 4, "os desenhos voltaram")
	await until(func() -> bool: return game.step == "olhos_altar", 25.0, "seguir para o altar")

	await route(game.house.at("veranda", Vector3(3.6, 0.0, 0.0)))
	await use("altar")
	# De frente para a foto: de onde o robô mira, o móvel aparece de lado.
	await route(game.house.at("altar", Vector3(0.0, 0.0, 0.95)))
	await aim(game.house.at("altar", Vector3(0.0, 0.7, 0.2)))
	await shot("altar")
	check(then.has("photo") and not then.has("altar") and not then.has("door_hall"), "anos: retrato deitado, porta aberta")
	await use("retrato")
	await secs(1.2)
	await shot("retrato")
	await until(func() -> bool: return not game.find_spot("sapatos").is_empty(), 40.0, "a mãe ir embora")

	check(not then.has("woman"), "a mãe recolheu os sapatos dela")
	await use("sapatos")
	await secs(1.0)
	await shot("so_os_meus")
	await secs(5.0)
	await use("espiar_GuestWardrobe")
	await until(func() -> bool: return not game.busy, 25.0, "espiar no quarto das visitas")
	check(then.has("boxes") and game.room_light < 2.0, "casa vazia e escura")
	await aim(game.house.at("guest_room", Vector3(1.4, 0.4, 1.6)))
	await shot("vazia")
	await use("contar")
	check(not _seen("LowTableModel"), "a sala ficou vazia")
	await secs(1.0)
	await shot("maos_no_rosto")
	await until(func() -> bool: return _seen("TvScreen"), 45.0, "a conta acabar em hoje")
	check(game.black.color.a == 1.0 and _seen("LowTableModel"), "hoje volta na tela preta")
	await until(func() -> bool: return not game.busy, 25.0, "abrir os olhos hoje")
	check(game.house.visible, "a casa de hoje está à vista")
	await shot("tv_ligada")

	# Na partida inteira, o armário depende de onde o robô se escondeu.
	var last: String = chapter._last_wardrobe()
	check(plan.get("last", last) == last, "o armário do fim: " + last)
	var ward: Node3D = game.house.get_node(last)
	await until(func() -> bool: return then.has("you"), 5.0, "alguém no armário")
	check("respirando" in game._notes.text, "o objetivo diz o que procurar: " + game._notes.text)
	if plan.get("lost", false):
		# Quem fica na sala da TV sem saber para onde ir.
		await secs(21.0)
		check("armário da mamãe" in game._notes.text and "armário da mamãe" in game._thought.text, "quem se perde lê o lugar: " + game._notes.text)
		await shot("perdido")
	if last == "StoreWardrobe":
		# O depósito é estreito: quem entra já está na frente, e a cena começa no caminho.
		route(ward.to_global(Vector3(0.0, 0.0, 1.0)))
		await until(func() -> bool: return game.step == "olhos_frente", 25.0, "ela parar na frente")
	else:
		await _come_close(ward, last)
	check(game.step == "olhos_frente", "ela para na frente")
	var person: Person = then.find_children("*", "Person", true, false)[0]
	var chest := func() -> float: return person._breathing[0].get_blend_shape_value(0)
	await secs(5.4)
	var held: float = chest.call()
	var before_turn := person._head.rotation
	await secs(0.8)
	check(absf(chest.call() - held) < 0.02, "lá dentro, prende a respiração")
	check(person._head.rotation != before_turn, "mas a cabeça treme")
	await shot("vulto")
	await secs(1.2)
	await shot("olhos")
	await secs(3.9)
	await shot("recuo")
	await secs(3.0)
	await shot("cresceu")
	await until(func() -> bool: return game.step == "olhos_fim", 20.0, "o fim")
	var after := _snapshot()
	check(game.black.color.a == 1.0, "termina na tela preta")
	_compare(before, after, "depois do capítulo")
	chapter.settle()
	_compare(after, _snapshot(), "settle() e o fim jogado")
	check(game.player.global_position.distance_to(game.house.at("beside_computer", Vector3(0.0, 0.02, 0.0))) < 0.1, "de pé diante do computador")
	print("      %s: %.0f s de história, em %.0f s" % [last, _time, (Time.get_ticks_msec() - started) / 1000.0])


func _come_close(ward: Node3D, last: String) -> void:
	# O ponto de frente passa da mesa baixa, na sala, e da porta, nos lençóis:
	# chega-se pelo lado, sem cruzar a frente do armário.
	var far: Vector3 = {"GuestWardrobe": Vector3(0.75, 0, 1.9), "LaundryWardrobe": Vector3(-0.98, 0, 0.93)}.get(last, Vector3(0.1, 0, 2.1))
	await route(ward.to_global(far))
	check(game.step == "olhos_armario", "de longe, ela ainda anda")
	await aim(ward.to_global(Vector3(0, 1.0, 0.3)))
	await shot("armario_longe")
	# Aqui ela para sozinha, antes de chegar.
	await walk(ward.to_global(Vector3(0, 0, 1.0)), 0.2, 1.2)


## Quem chega ao cômodo antes de a casa chamar não precisa sair e voltar.
func _ahead_of_the_house() -> void:
	var ready := func(id: String) -> void:
		await until(func() -> bool: return not game.find_spot(id).is_empty(), 15.0, "parado no cômodo, a casa seguir até " + id)
	await use("espiar_KidsWardrobe")
	await until(func() -> bool: return not game.busy, 25.0, "os pais chegarem")
	await route(game.house.at("genkan"))
	await use("sapatos")
	await route(game.house.at("sewing", Vector3(-0.2, 0.0, 1.5)))
	check(game.step == "olhos_sapatos", "na costura antes da hora")
	await ready.call("vestido")
	await use("vestido")
	await until(func() -> bool: return game.step == "olhos_lencois", 25.0, "os lençóis")
	await use("espiar_LaundryWardrobe")
	await ready.call("chamar")
	for i in 3:
		await use("chamar")
		await secs(0.1)
	await use("xicara")
	await route(game.house.at("kids_room", Vector3(-0.1, 0.0, 0.3)))
	check(game.step == "olhos_xicara", "no quarto antes da hora")
	# De costas para a parede: os desenhos não somem à vista.
	await aim(game.house.at("door_kids", Vector3(0.0, 0.8, 0.0)))
	await until(func() -> bool: return game.step == "olhos_desenhos", 15.0, "os desenhos")
	await secs(3.0)
	await walk(game.house.at("drawings", Vector3(0.5, 0.0, 1.035)), 0.6)
	await ready.call("desenho_0")
	for i in 4:
		await use("desenho_%d" % i)
		await secs(0.75)
	await route(game.house.at("altar_room", Vector3(0.5, 0.0, 0.8)))
	check(game.step == "olhos_desenhos", "no altar antes da hora")
	await aim(game.house.at("veranda", Vector3(0.0, 1.0, 0.0)))
	await ready.call("altar")
	await use("altar")
	await use("retrato")
	await route(game.house.at("tv_room", Vector3(0.0, 0.0, 0.3)))
	check(game.step == "olhos_altar", "na sala antes da hora")
	await until(func() -> bool: return game.step == "olhos_vazia", 20.0, "a casa vazia")
	await use("espiar_GuestWardrobe")
	await ready.call("contar")
	await use("contar")
	await until(func() -> bool: return game.step == "olhos_armario", 60.0, "hoje")
	var ward: Node3D = game.house.get_node("KidsWardrobe")
	route(ward.to_global(Vector3(0.0, 0.0, 0.7)))
	await until(func() -> bool: return game.step == "olhos_fim", 60.0, "o fim")


func _count_time() -> void:
	while game.step != "olhos_fim":
		await secs(0.5)
		_time += 0.5


func _seen(item: String) -> bool:
	return (game.house.get_node(item) as Node3D).visible


## Tudo o que o capítulo poderia deixar fora do lugar, por caminho e propriedade.
func _snapshot() -> Dictionary:
	var found := {}
	var environment: Environment = (game.get_node("WorldEnvironment") as WorldEnvironment).environment
	found["ambiente"] = environment.ambient_light_color
	found["olhos"] = [game.player.eye_height, game.player.speed, game.player.camera.fov, game.player.camera.get_child_count(), game.player.camera.position.x]
	found["passo"] = [game.player.get_node("Steps").stream, game.player.get_node("Steps").volume_db, game.player.step_pitch]
	found["jogo"] = [game.has_phone, game.phone.visible, game.can_hide, game.must_stay_hidden, game.echo_steps, game.hideout]
	found["pontos"] = game._spots.map(func(s: Dictionary) -> String: return s.id)
	found["tv"] = game.tv_sound.volume_db
	found["mudada"] = game.house.changed
	for node: Node in game.house.find_children("*", "", true, false):
		var state := []
		for property: String in ["visible", "transform", "collision_layer", "light_color", "material_override"]:
			if property in node:
				state.append(node.get(property))
		found[String(game.house.get_path_to(node))] = state
	return found


func _compare(before: Dictionary, after: Dictionary, when: String) -> void:
	var wrong: Array[String] = []
	for path: String in before:
		if not after.has(path):
			wrong.append("sumiu " + path)
		elif before[path] != after[path]:
			wrong.append("%s era %s e ficou %s" % [path, before[path], after[path]])
	for path: String in after:
		if not before.has(path):
			wrong.append("sobrou " + path)
	check(wrong.is_empty(), "%s: %d diferenças, %s" % [when, wrong.size(), wrong.slice(0, 4)])
