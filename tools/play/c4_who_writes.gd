## Plano: choice e stay (na noite de 2007, não se esconde e tenta tudo antes de
## sair). As escolhas de antes vêm em flags.
extends "res://tools/play/bot.gd"

const BRANCHES := {
	"escondido": {},
	"salvo_na_banheira": {"flags": {"hideouts": ["TubSpot"], "outcome": 0}},
	"trocado": {"stay": true, "flags": {"swapped": true, "hideouts": [], "outcome": -1, "used_own_nail": true, "looked_back": 2}},
}
const Past := preload("res://scripts/night_2007/past.gd")
const Stabs := preload("res://scripts/night_2007/stabs.gd")
const Sister := preload("res://scripts/night_2007/sister.gd")


func play() -> void:
	var flags := game.flags
	var lines := {"heard": []}
	await use("pc")
	await talk(func() -> bool:
		if game.seated:
			lines.heard = game.terminal._lines.duplicate()
		return game.step == "reflexo")
	var heard := "\n".join(lines.heard)
	check(("você me procurou." in heard) == flags.swapped, "fala de quem trocou de papel")
	check(("você se escondeu" in heard) == not flags.swapped, "fala de quem se escondeu")
	check(("você olhou para trás" in heard) == (flags.looked_back > 0), "fala sobre olhar para trás")
	check(("hoje você usou a sua." in heard) == flags.used_own_nail, "fala sobre a unha")
	await secs(9.5)
	await shot("reflexo")
	await _night_2007()


func _night_2007() -> void:
	# O boneco ainda está atrás da cadeira, e a tela já é preta: o estado do capítulo 4.
	var before := _house_state()
	var chosen := game.flags.duplicate(true)
	var laughs := count_plays(LaughSounds.together())
	await until(func() -> bool: return game.step == "quarto", 20.0, "a noite de 2007 começar")
	var past: Past = _part(Past)
	var sister: Sister = _part(Sister)
	await secs(3.5)
	check(laughs[0] == 1, "vocês riem antes de abrir os olhos: %d" % laughs[0])
	check(game.player.camera.position.y < 1.2, "os olhos são de criança")
	check(game.house.is_visible_in_tree(), "a casa continua à vista em 2007")
	_check_place(sister, "kids_room")
	_check_place(game.player, "kids_room")
	await shot("2007_quarto")
	await use("lenco")
	await shot("2007_sem_lenco")
	await use("linha")
	await secs(0.3)
	await use("tesoura")
	check(sister.visible, "ela está na sala de costura")
	_check_place(sister, "sewing_room")
	await aim(sister.global_position + Vector3.UP * 0.8)
	await shot("2007_costura")
	await use("lenco")
	await until(func() -> bool: return game.step == "unha", 3.0, "o gesto da unha")
	await _press_until("mao", ["lenco_na_mesa", "lenco_aberto", "unha", "", "ponto", "pontos"])
	await secs(1.0)
	await route(game.house.at("door_sewing", Vector3(0.0, 0.0, 1.9)))
	await secs(2.5)
	await aim(game.house.at("door_sewing", Vector3(0.05, 0.8, 0.7)))
	await shot("2007_mao")
	check(sister.global_position.distance_to(game.house.at("door_sewing")) < 0.8, "ela espera na porta, de mão estendida")
	await route(game.house.at("door_sewing", Vector3(0.0, 0.0, 1.5)))
	await aim(game.find_spot("mao").at)
	await tap(KEY_E)
	await until(func() -> bool: return game.step == "banheira" and not game.busy, 20.0, "chegar ao banheiro")
	if not failures.is_empty():
		return
	_check_place(sister, "bath")
	_check_place(game.player, "bath")
	await secs(1.5)
	await shot("2007_banheiro")
	await use("banheira")
	await secs(1.5)
	await shot("2007_na_agua")
	await secs(1.5)
	await route(game.house.at("door_tv_room", Vector3(0.0, 0.0, 0.3)))
	await aim(game.house.at("counting_wall", Vector3(0.0, 0.7, 0.4)))
	await secs(2.0)
	await shot("2007_sala")
	check(sister.visible, "ela está na sala da TV")
	_check_place(sister, "tv_room")
	await use("tv")
	await secs(1.5)
	await aim(sister.global_position + Vector3.UP * 0.8)
	await shot("2007_tv")
	await _press_until("furar", [])
	check(not sister.visible, "ela se escondeu")
	await secs(2.0)
	await shot("2007_depois_de_contar")
	await _stab_the_doll()
	if plan.get("stay", false):
		await _try_everything(past)
	else:
		await _hide_and_go()
	if not failures.is_empty():
		return
	await use("porta")
	await until(func() -> bool: return not game.find_spot("sair").is_empty(), 6.0, "a porta abrir")
	await shot("2007_porta_aberta")
	await use("sair")
	await secs(4.6)
	await shot("2007_la_fora")
	await secs(3.0)
	await shot("2007_fechando")
	await until(func() -> bool: return game.black.color.a >= 1.0, 10.0, "a tela preta")
	var night: WeakRef = weakref(past)
	await until(func() -> bool: return night.get_ref() == null, 20.0, "a noite acabar")
	check(game.black.color.a >= 1.0, "termina na tela preta")
	check(game.flags == chosen, "2007 não mexe nas escolhas de hoje")
	check(not game.player.is_hidden and game.player.eye_height == Player.EYE_HEIGHT and game.player.speed == Player.SPEED, "o jogador volta a ser adulto")
	var after := _house_state()
	for key: String in before:
		check(after.get(key) == before[key], "não voltou: %s era %s e está %s" % [key, before[key], after.get(key)])
	check(after.size() == before.size(), "sobrou coisa na casa")


## O jogador dá três; a criança passa disso sozinha. Só o boneco e a faca.
func _stab_the_doll() -> void:
	check(not game.can_hide, "primeiro o boneco, depois se esconder")
	await route(game.house.at("tub", Vector3(0.3, 0.0, 1.5)))
	await aim(game.house.at("tub", Vector3(0.1, 0.45, 0.2)))
	await shot("2007_deixou_arrumado")
	await use("furar")
	await secs(1.8)
	await shot("2007_furar")
	var stabs: Node = game.find_children("*", "Node", true, false).filter(func(n: Node) -> bool: return n.get_script() == Stabs)[0]
	for i in Stabs.ASKED:
		await tap(KEY_E)
		await secs(0.7)
	check(stabs.total >= Stabs.ASKED, "as que o jogador deu")
	await secs(3.0)
	await shot("2007_alem")
	check(stabs.total > Stabs.ASKED, "a criança continua sozinha")
	await until(func() -> bool: return game.step == "esconder" and not game.busy, 20.0, "acabar as facadas")
	await shot("2007_uma_vez_so")
	check(game.house.get_node("Knife").visible, "a faca volta para a borda")


func _hide_and_go() -> void:
	await route(game.house.at("guest_wardrobe", Vector3(0.0, 0.0, 1.35)))
	await aim(game.house.at("guest_wardrobe", Vector3(0.0, 1.0, 0.0)))
	await tap(KEY_E)
	check(game.player.is_hidden, "entrou no esconderijo")
	await until(func() -> bool: return "mou ii kai" in game._her_text.text, 30.0, "o chamado")
	await shot("2007_chamado")
	await until(func() -> bool: return game.step == "medo", 10.0, "o medo")
	await tap(KEY_E)
	check(not game.player.is_hidden, "sair do esconderijo é livre")


## Nada disso adianta nem castiga: a casa só se cala.
func _try_everything(past: Past) -> void:
	await use("porta")
	check(game.step == "esconder", "antes do chamado a porta não abre")
	await until(func() -> bool: return game.step == "medo", 80.0, "o chamado para quem não se esconde")
	var count := 0
	for id: String in ["tv", "telefone", "banheira", "cama", "roupas", "pc"]:
		await use(id)
		count += 1
		await until(func() -> bool: return not game.busy, 12.0, "acabar " + id)
		await secs(9.0)
		check(past.quiet == mini(count, Past.QUIETEST), "a casa se cala depois de %s: %d" % [id, past.quiet])
		check(game.step == "medo" and game.player.can_walk and game.black.color.a < 0.1, "tentar %s não prende" % id)
		await shot("2007_tentou_" + id)
	check("porta da frente" in game.reminder, "a porta chama para sair: " + game.reminder)


## Aperta [E] até o passo [param step], com uma foto antes de cada aperto.
func _press_until(step: String, names: Array) -> void:
	var presses := 0
	while game.step != step and presses < 60:
		await secs(1.5)
		if presses < names.size() and names[presses] != "":
			await shot("2007_" + names[presses])
		await tap(KEY_E)
		presses += 1
	check(game.step == step, "chegou a " + step)


## [param who] está no cômodo certo e não dentro de parede nem de móvel.
func _check_place(who: Node3D, room: String) -> void:
	var at := who.global_position
	check(game.house.room_at(at) == room, "%s devia estar em %s, e está em '%s' (%s)" % [who.name, room, game.house.room_at(at), at])
	var body := CapsuleShape3D.new()
	body.radius = 0.2
	body.height = 1.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform.origin = at + Vector3.UP * 0.65
	query.exclude = [game.player.get_rid()]
	for hit in game.get_world_3d().direct_space_state.intersect_shape(query):
		if not who.is_ancestor_of(hit.collider):
			check(false, "%s está dentro de %s em %s" % [who.name, hit.collider.get_path(), room])


func _part(script: Script) -> Node3D:
	for node in game.find_children("*", "Node3D", true, false):
		if node.get_script() == script:
			return node
	return null


## Tudo o que 2007 poderia deixar mudado, menos o boneco e o lugar do jogador. O
## diário fica de fora: o capítulo seguinte já o pôs de volta quando isto compara.
func _house_state() -> Dictionary:
	var state := {}
	var diary_things: Array = game.diary._sheets.values() + [game.diary._book, game.diary._lamp]
	for node in game.house.find_children("*", "Node3D", true, false):
		if diary_things.any(func(thing: Node) -> bool: return thing != null and (thing == node or thing.is_ancestor_of(node))):
			continue
		var path := str(game.house.get_path_to(node))
		state[path] = [node.visible, node.transform]
		if node is Light3D:
			state[path].append(node.light_color)
		elif node is CollisionObject3D:
			state[path].append(node.collision_layer)
		elif node is MeshInstance3D:
			state[path].append(node.material_override)
	var environment: Environment = game.get_node("WorldEnvironment").environment
	state["_luz"] = [game.mood, game.room_light, game.ambient_light, environment.ambient_light_color, game.has_phone, game.phone.visible]
	state["_papel"] = game.house.get_node("ShojiPaper").material_override.emission
	state["_casa"] = game.house.changed
	state["_tv"] = [game.tv_sound.playing, game.tv_sound.volume_db, game.drone.playing]
	state["_braco"] = game.doll.get_node("ArmLeft").visible
	state["_pontos"] = game._spots.map(func(s: Dictionary) -> String: return s.id).filter(func(id: String) -> bool: return id != "diario" and not id.begins_with("pagina_"))
	state["_esconder"] = [game.can_hide, game.must_stay_hidden, game.hideout, game.echo_steps]
	return state
