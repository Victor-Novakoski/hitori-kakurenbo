extends Chapter
## A noite de 2007, jogada: você criança, a irmã do seu lado, sem rosto à mostra.
##
## Começa com a tela preta e o jogador ainda sentado, e termina na tela preta, com a
## casa como estava. O que muda na casa está em scripts/night_2007/past.gd; ela, em
## sister.gd; o gesto da unha, em nail.gd; as facadas no boneco, em
## stabs.gd. O peso é culpa: nada aqui dá susto, e
## nada explica a unha. Ela nunca é mostrada sumindo.

const Past := preload("res://scripts/night_2007/past.gd")
const Sister := preload("res://scripts/night_2007/sister.gd")
const Sounds := preload("res://scripts/sound/night_2007.gd")
const RULE := "Quem começou não sai.\nEla leu essa parte duas vezes."
## O que uma criança tentaria para não ter de sair.
## id: [lugar, desvio, rótulo, o que acontece]
const TRIES := {
	"telefone": ["low_table", Vector3(0.2, 0.5, -0.15), "Ligar para a mamãe", "Chama. Chama.\nNinguém atende a esta hora."],
	"tv": ["tv", Vector3(0.0, 0.7, 0.2), "Desligar a TV", "A página dizia para nunca desligar.\nVocê tira a mão."],
	"banheira": ["tub", Vector3(0.08, 0.5, 0.13), "Tirar o boneco da água", "A água está gelada.\nA sua mão não entra."],
	"cama": ["kids_futon", Vector3(0.0, 0.15, 0.0), "Cobrir a cabeça", "Ainda é a mesma noite."],
	"roupas": ["kids_wardrobe", Vector3(0.0, 1.0, 0.25), "Procurar por ela", "É aqui que ela sempre se esconde.\nHoje, não."],
	"pc": ["computer", Vector3(0.0, 0.95, 0.35), "Ler como termina", "Precisava de um copo de água com sal.\nVocês não leram até aqui."],
}

var _past: Past
var _sister: Sister
var _tried := 0

@onready var _tub := game.house.at("tub", Vector3(0.08, 0.5, 0.13))
@onready var _tv := game.house.at("tv", Vector3(0.0, 0.7, 0.2))
@onready var _front_door := game.house.at("front_door", Vector3(-0.3, 1.0, 0.07))
@onready var _outside := game.house.at("front_door", Vector3(-0.4, 0.02, -1.83))


func play() -> void:
	game.step = "2007"
	game.stand_up()
	_past = Past.new()
	_past.game = game
	add_child(_past)
	_past.stage()
	_sister = Sister.new()
	_sister.game = game
	add_child(_sister)
	await _bedroom()
	await _sewing_room()
	await _bathroom()
	await _count_to_ten()
	await _back_to_the_doll()
	await _hide()
	await _nothing_works()
	await _leave()
	_past.restore()
	game.player.place_at(game.house.at("beside_computer", Vector3(0.0, 0.02, 0.0)), game.house.facing("beside_computer"))
	game.end_scene()


# --- Antes de contar ----------------------------------------------------------

func _bedroom() -> void:
	game.set_notes("")
	game.player.place_at(game.house.at("kids_room", Vector3(1.3, 0.02, -0.05)), game.house.facing("kids_room", 1.6))
	game.player.camera.rotation.x = -0.18
	_sister.put("kneel", game.house.at("kids_room", Vector3(-0.95, 0.0, -0.35)), game.house.at("kids_room", Vector3(-1.5, 0.0, -0.2)), 0.5)
	_past.put("drawing", game.house.at("kids_room", Vector3(-1.34, 0.004, -0.25)), game.house.facing("kids_room", -PI / 2.0 + 0.3))
	var hanky := _past.put("hanky_open", game.house.at("kids_room", Vector3(0.0, 0.0, -0.12)), game.house.facing("kids_room", 0.4))
	var scissors := _past.put("scissors", game.house.at("kids_room", Vector3(0.18, 0.002, 0.01)), game.house.facing("kids_room", 1.1))
	var spool := _past.put("spool", game.house.at("kids_desk", Vector3(0.0, 0.701, 0.05)), game.house.facing("kids_desk"))
	_look_around()
	game.show_center("abril de 2007")
	# Acaba quando os olhos abrem: ninguém ri na frente de quem joga.
	game.play_at(LaughSounds.together(), game.player.camera.global_position, -15.0)
	await game.wait(3.5)
	game.show_center("")
	game.step = "quarto"
	game.open_eyes(3.0)
	game.think("A mamãe e o papai só voltam amanhã.", 4.5)
	game.add_note("irma", _sister.position + Vector3(0.0, 0.75, 0.0), "Olhar", "Ela está desenhando você.\nVocê conta, ela se esconde.")
	await game.wait(3.0)
	game.think("Ela pediu a linha vermelha, da mesinha.\nVocê quer o lenço que está no chão.", 5.5)
	game.call_from(Vector3.ZERO, Callable(), "Falta a linha, na mesinha, e o lenço, no chão.")
	game.show_goal("pegar a linha, na mesinha\n- dobrar o lenço, no chão")
	game.add_spot("linha", game.house.at("kids_desk", Vector3(0.0, 0.75, 0.05)), "Pegar a linha", _take.bind("linha", spool))
	game.add_spot("lenco", game.house.at("kids_room", Vector3(0.03, 0.05, -0.1)), "Dobrar o lenço", _take.bind("lenco", hanky))
	while spool.visible or hanky.visible:
		await game.spot_used
	scissors.visible = false
	game.remove_spot("irma")


func _take(id: String, item: Node3D) -> void:
	game.remove_spot(id)
	item.visible = false
	game.play(Sounds.cloth(), -8.0)
	# Quem pega o lenço faz isso pelas costas dela; o jogo não comenta.
	game.think("Ela continua desenhando." if id == "lenco" else "A agulha já está com o fio passado.\nEla passou para você.", 4.0)
	game.call_from(Vector3.ZERO, Callable(), "Falta a linha vermelha, na mesinha." if id == "lenco" else "Falta o lenço, no chão.")
	game.show_goal("pegar a linha, na mesinha" if id == "lenco" else "dobrar o lenço, no chão")


## O que dá para olhar na casa de 2007, sem pressa e sem obrigação.
func _look_around() -> void:
	game.add_note("porta", _front_door, "Olhar", "A mamãe pediu para não abrir para ninguém.")
	game.add_note("sapatos", game.house.at("step", Vector3(0.26, 0.1, 0.0)), "Olhar", "Os seus sapatos. Os dela não estão aqui.\nEla anda com eles dentro de casa quando a mamãe não vê.")
	game.add_note("altar", game.house.at("altar", Vector3(0.0, 0.9, 0.3)), "Olhar", "O vovô e a vovó.")
	game.add_note("manequim", game.house.at("mannequin", Vector3(0.0, 1.1, 0.0)), "Olhar", "Um vestido novo, pela metade.\nEla cresceu rápido este ano.")
	game.add_note("geladeira", game.house.at("fridge", Vector3(0.0, 1.0, 0.0)), "Olhar", "O jantar está nos potes. Dois potes, dois nomes.")
	game.add_note("telefone", game.house.at("low_table", Vector3(0.2, 0.5, -0.15)), "Olhar", "O número do hotel, na letra da mamãe.")
	game.add_note("pc", game.house.at("computer", Vector3(0.0, 0.95, 0.35)), "Olhar", "A página ainda está aberta.\nFoi ela que achou. Foi você que quis fazer.")


func _sewing_room() -> void:
	game.step = "costura"
	game.call_from(game.house.at("sewing", Vector3(-0.1, 0.7, 0.55)), Sounds.cloth, "O boneco ficou na mesa de costura da mamãe.")
	game.show_goal("levar o lenço à mesa de costura")
	_sister.run_to("stand", game.house.at("sewing", Vector3(0.85, 0.0, 1.25)), game.house.at("sewing", Vector3(1.55, 0.0, 1.1)), 0.5)
	game.add_spot("tesoura", game.house.at("sewing", Vector3(0.12, 0.72, 0.2)), "Cortar a sua", _own_nail)
	_past.put("scissors", game.house.at("sewing", Vector3(0.12, 0.704, 0.2)), game.house.facing("sewing", 0.7 - PI / 2.0))
	await game.wait_for_spot("lenco", game.house.at("sewing", Vector3(-0.35, 0.72, 0.15)), "Pôr o lenço na mesa")
	game.remove_spot("tesoura")
	game.set_notes("")
	var gesture := game.make_part("res://scripts/night_2007/nail.gd")
	gesture.set("doll", _past.doll)
	# Ela vai para a porta enquanto a câmera só mostra as mãos: a sala é pequena, e depois
	# não haveria hora sem ela à vista.
	gesture.connect("sewn", _sister.run_to.bind("hand", game.house.at("door_sewing", Vector3(0.05, 0.0, 0.4)), game.house.at("door_sewing", Vector3(0.05, 0.0, -0.4)), 0.35))
	await gesture.play()
	game.drop_part(gesture)
	# Ela veio até a porta, sem olhar para a mesa.
	game.step = "mao"
	# Ela bate o sapato no chão, sem paciência.
	game.call_from(game.house.at("door_sewing", Vector3(0.05, 0.1, 0.65)), Sounds.small_shoe, "Ela está de mão estendida, na porta.", 5.0, -8.0)
	game.show_goal("dar a mão para ela")
	await game.wait_for_spot("mao", game.house.at("door_sewing", Vector3(0.0, 0.72, 0.9)), "Dar a mão")
	game.begin_scene()
	game.set_notes("")
	game.think("As unhas dela estão bem curtas.", 3.0)
	await _shut_eyes(1.6)
	_sister.leave()


## A outra escolha estava ali, do lado.
func _own_nail() -> void:
	game.remove_spot("tesoura")
	game.think("Você encosta a tesoura no dedo.\nE guarda a mão no bolso.", 4.5)


func _bathroom() -> void:
	# De mãos dadas pela casa, os dois passos juntos.
	var from := game.house.at("door_sewing", Vector3(0.0, 0.0, -0.3))
	_sister.steps(from, game.house.at("bath"), 13, -5.0)
	await game.wait(0.5)
	await game.walk_steps(game.house.steps_between(from, game.house.at("bath"), 4))
	game.player.place_at(game.house.at("tub", Vector3(-0.16, 0.02, 1.71)), game.house.facing("tub", -0.4))
	_sister.put("kneel", game.house.at("tub", Vector3(0.68, 0.0, 0.92)), game.house.at("tub", Vector3(0.5, 0.0, 0.0)), 0.4)
	game.clear_thought()
	game.step = "banheira"
	game.open_eyes(1.2)
	game.end_scene()
	game.call_from(_tub, Sounds.water, "Ela espera você pôr o boneco na água.", 7.0, -12.0)
	game.show_goal("pôr o boneco na banheira")
	await game.wait_for_spot("banheira", _tub, "Pôr o boneco na água")
	game.play(Sounds.water(), -6.0)
	game.doll.appear(game.house.at("tub_water", Vector3(0.03, 0.025, -0.28)), 0.6)
	game.doll.rotation = Vector3(-PI / 2.0, game.house.facing("tub", PI), 0.0)
	game.add_note("banheira", _tub, "Olhar", "Ele olha para o teto.")
	await game.wait(1.0)
	game.play(Sounds.water(), -10.0)
	game.think("Ela espirra água em você.\nDepois fica séria, como manda a página.", 5.0)


## Você conta. Ela conta junto, de onde estiver.
func _count_to_ten() -> void:
	game.step = "tv"
	game.call_from(game.house.at("counting_wall", Vector3(0.0, 0.1, 0.38)), Sounds.small_shoe, "Falta ligar a TV e apagar as luzes.", 6.0, -6.0)
	game.show_goal("ligar a TV e apagar as luzes")
	_sister.run_to("wall", game.house.at("counting_wall", Vector3(0.0, 0.0, 0.38)), game.house.at("counting_wall", Vector3(0.0, 0.0, -0.7)), 0.3)
	await game.wait_for_spot("tv", _tv, "Ligar a TV e apagar as luzes")
	game.step = "contando"
	game.begin_scene(true)
	game.set_notes("")
	_past.lights_off()
	game.turn_tv_on()
	game.think("Ela já tapou os olhos. Quem conta é você.", 3.0)
	await game.wait(3.2)
	game.close_eyes()
	game.player.can_look = false
	game.clear_thought()
	for i in Game.COUNT_WORDS.size():
		match i:
			2:
				_sister.steps(_sister.position, game.house.at("door_genkan", Vector3(-0.2, 0.0, 0.2)), 12)
			5:
				_shoes_off()
			7:
				# O número que você sempre esquece.
				await game.wait(1.4)
				game.show_center("")
				game.say(Game.COUNT_WORDS[i])
				await game.wait(2.2)
				continue
		if i < 2:
			game.show_center("[E] contar" if i == 0 else Game.COUNT_WORDS[0] + "\n\n[E] contar")
		await game.interacted
		game.say("")
		game.show_center(Game.COUNT_WORDS[i])
		await game.wait(0.45)
	await game.wait(1.4)
	game.show_center("")
	_sister.leave()


## Os dois sapatos deixados na entrada. Dali em diante não se ouve mais onde ela está.
func _shoes_off() -> void:
	_past.leave_her_shoes()
	for i in 2:
		game.play_at(Sounds.small_shoe(), game.house.at("step", Vector3(-0.2, 0.1, 0.0)), -4.0)
		await game.wait(0.45)


# --- Depois -------------------------------------------------------------------

## Sozinho, como manda a página. Ela já foi se esconder.
func _back_to_the_doll() -> void:
	game.step = "furar"
	_past.leave_flashlight()
	_past.change(game.house.get_node("Knife"), "visible", true)
	game.remove_spot("banheira")
	game.add_note("porta", _front_door, "Olhar", RULE)
	game.add_note("sapatos", game.house.at("step", Vector3(-0.2, 0.1, 0.0)), "Olhar", "Os sapatos dela.\nEla tirou para não fazer barulho.")
	game.remove_spot("telefone")
	game.remove_spot("pc")
	game.remove_spot("geladeira")
	game.open_eyes(1.0)
	game.end_scene()
	game.think("Oito. Você sempre esquece o oito.", 4.0)
	game.call_from(_tub, Sounds.water, "O boneco ficou na água, no banheiro.", 8.0, -10.0)
	game.show_goal("procurar o boneco na banheira")
	while not _is_by_the_tub():
		await game.next_frame()
	game.think("A lanterna acesa, a faca na borda.\nEla deixou tudo arrumado para você.", 5.0)
	await game.wait_for_spot("furar", game.house.at("tub", Vector3(0.03, 0.5, 0.1)), "Achei você")
	game.set_notes("")
	var stabs := game.make_part("res://scripts/night_2007/stabs.gd")
	stabs.set("past", _past)
	await stabs.play()
	game.drop_part(stabs)


## Perto da banheira, e não do outro lado da parede.
func _is_by_the_tub() -> bool:
	var you := game.player.global_position
	return you.distance_to(_tub) <= 2.6 and game.house.room_at(you) == game.house.room_at(_tub)


func _hide() -> void:
	game.step = "esconder"
	game.think("Agora é ele que procura.\nVocê precisa se esconder.", 5.0)
	game.call_to_hide("Você ainda não se escondeu.")
	game.show_goal("se esconder num armário")
	game.can_hide = true
	var waited := 0.0
	while not game.player.is_hidden and waited < 60.0:
		await game.next_frame()
		waited += get_process_delta_time()
	if game.player.is_hidden:
		await game.wait(3.0)
		game.think("Ela se esconde melhor que você.\nVocê nunca ouve nem a respiração.", 5.0)
		await game.wait(11.0)
	await _call()


## As três batidas, cada vez mais longe, até não haver mais nenhuma.
func _call() -> void:
	var far := 2.5 + 3.5 * _past.quiet
	var away := game.player.global_position.direction_to(game.house.at("garden"))
	if _past.quiet < Past.QUIETEST:
		await game.knock(game.player.global_position + Vector3(away.x, 0.0, away.z) * far + Vector3.UP)
		game.say("[font_size=%d]mou ii kai?[/font_size]\n[font_size=%d]já posso ir?[/font_size]" % [38 - 6 * _past.quiet, 22 - 2 * _past.quiet])
		await game.wait(3.2)
		game.say("")
	else:
		await game.wait(3.0)


## Só a porta da frente adianta. O resto não castiga: a casa se cala mais um pouco.
func _nothing_works() -> void:
	game.step = "medo"
	game.set_notes("")
	game.think("Você quer que acabe.", 4.0)
	for id: String in TRIES:
		game.add_spot(id, game.house.at(TRIES[id][0], TRIES[id][1]), TRIES[id][2], _try.bind(id))
	_wait_it_out()
	await game.wait_for_spot("porta", _front_door, "Abrir a porta")
	game.step = "porta"
	game.set_notes("")
	game.can_hide = false
	for id: String in TRIES:
		game.remove_spot(id)


## Ficar parado ou escondido também é tentar.
func _wait_it_out() -> void:
	var still := 0.0
	var waited := 0.0
	var is_called := false
	while game.step == "medo":
		await game.next_frame()
		var delta := get_process_delta_time()
		waited += delta
		still = still + delta if game.player.is_hidden and not game.busy else 0.0
		if still > 20.0:
			still = 0.0
			await _answer_with_silence()
		if not is_called and (waited > 30.0 or _tried >= 2) and game.step == "medo":
			is_called = true
			game.call_from(_front_door, DollEyesSound.wood_creak, "A porta da frente.\nÉ só abrir e ir embora.")
			game.show_goal("sair pela porta da frente")


func _try(id: String) -> void:
	game.remove_spot(id)
	_tried += 1
	game.begin_scene(true)
	match id:
		"telefone":
			game.play(Sounds.ringback(), -6.0)
			await game.wait(6.0)
		"cama":
			await _shut_eyes(0.8)
			await game.wait(3.0)
			game.open_eyes(1.0)
	game.think(TRIES[id][3], 4.5)
	await game.wait(1.0)
	game.end_scene()
	await game.wait(3.5)
	if game.step == "medo":
		await _answer_with_silence()


func _answer_with_silence() -> void:
	var before := _past.quiet
	_past.hush()
	await _call()
	if game.step == "medo" and before < Past.QUIETEST and _past.quiet == Past.QUIETEST:
		game.think("Ela não chama mais.", 4.0)


func _leave() -> void:
	game.say("")
	game.think("Ela ainda está brincando.", 5.0)
	await _past.open_door()
	await game.wait_for_spot("sair", game.house.at("front_door", Vector3(-0.4, 1.0, -0.03)), "Sair")
	game.step = "saiu"
	game.begin_scene()
	game.clear_thought()
	var player := game.player
	player.set_physics_process(false)
	player.snap_look_at(game.house.at("front_door", Vector3(-0.4, 1.1, -5.73)), 0.7)
	await _walk(game.house.at("front_door", Vector3(-0.4, 0.02, 0.57)))
	_past.your_shoes.visible = false
	game.play(Sounds.cloth(), -10.0)
	await _walk(_outside)
	# Do lado de fora, virando para trás: a luz acesa e os sapatos dela.
	player.snap_look_at(game.house.at("front_door", Vector3(-0.18, 0.5, 0.27)), 1.6)
	await game.wait(4.0)
	await _past.shut_door()
	await game.wait(1.6)
	game.close_eyes()
	player.set_physics_process(true)
	await game.wait(2.0)
	# De volta para dentro da casa, a 7 m.
	var inside := Basis(Vector3.UP, game.house.facing("front_door")) * Vector3(0.0, 0.0, 7.0)
	await game.knock(player.global_position + Vector3.UP + inside)
	game.say("mou ii kai?\n[font_size=22]já posso ir?[/font_size]")
	await game.wait(3.5)
	game.say("")
	await game.wait(2.0)


func _walk(to: Vector3) -> void:
	var player := game.player
	var seconds := player.global_position.distance_to(to) / 1.5
	create_tween().tween_property(player, "global_position", to, seconds)
	var steps := maxi(int(seconds / 0.42), 1)
	for i in steps:
		game.play_at(Sfx.footstep(), player.global_position, -10.0)
		await game.wait(seconds / steps)


func _shut_eyes(seconds: float) -> void:
	game.open_eyes()
	var tween := create_tween()
	tween.tween_property(game.black, "color:a", 1.0, seconds)
	await tween.finished
