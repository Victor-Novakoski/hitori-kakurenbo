extends Sewing
## A costura de trás para a frente: os pontos se soltam um a um, a unha sai, e quem
## joga decide o que pôr no lugar dela. Usa a mesa e as mãos de sewing.gd.
##   await open(false)     # monta a mesa; true quando os pontos já foram soltos
##   await unpick()        # um gesto por ponto; o último que foi dado se solta sozinho
##   await take_out()      # a unha dela volta para o lenço
##   var choice := await decide(...)
##   await swap() ou await let_go(), e depois pack_up()

enum Choice { LEAVE, OWN_NAIL, NAME }

const UNPICK_SECONDS := 1.5
const TABLE_VIEW := [Vector3(0.02, 0.5, 0.56), Vector3(0.02, 0.0, 0.0), 50.0]
## O nome dela nunca aparece em claro, nem aqui: só dá para conferir.
const SALT := "mou ii kai?"
const NAME_SEAL := "1c388dda6ae05218e177521ca4b0f96d12129d49b539498306c8b87d91a217c6"

## Quantas vezes o nome saiu errado.
var wrong_names := 0

var _own_nail: Node3D


static func is_her_name(text: String) -> bool:
	return (text.strip_edges().to_lower() + SALT).sha256_text() == NAME_SEAL


func open(already_open: bool) -> void:
	game.step = "descostura"
	set_up()
	while table == null:
		await game.next_frame()
	table.set_fill(1.0)
	for n in range(1, SewingTable.STITCHES + 1):
		table.set_stitch(n, 0.0 if already_open else 1.0, table.stitch_end(n))
	_no_thread()
	if already_open:
		table.set_kerchief(1.0)
	else:
		table.nail.position = nail_rest() - Vector3(0.0, 0.012, 0.0)
		if game.flags.used_own_nail:
			_put_tonights_nail()
	await game.wait(1.0)


## O ponto que ninguém deu se solta sozinho. Os outros, quem joga puxa de volta.
func unpick() -> void:
	await game.wait(1.2)
	var last := SewingTable.STITCHES
	_sound(RitualSfx.thread(1.8), -12.0)
	var side := -table.stitch_side(last)
	var time := 0.0
	while time < 1.8:
		await game.next_frame()
		time += get_process_delta_time()
		var t := smoothstep(0.0, 1.0, time / 1.8)
		table.set_stitch(last, 1.0 - t, table.stitch_end(last) + Vector3(side * 0.05 * t, 0.004, 0.02 * t))
	game.think("Esse você não deu.\nEsse se solta sozinho.", 3.6)
	await game.wait(0.8)
	for n in range(last - 1, 0, -1):
		await _unpick_one(n)
	for hand: Node3D in [table.needle_hand, table.other_hand]:
		if hand.visible:
			_put_away(hand)
	_no_thread()
	await game.wait(0.6)


## A unha dela sai de dentro do pano e volta para o lenço, onde se guardava.
func take_out() -> void:
	game.step = "tirar_unha"
	await _view(TEAR_VIEW, 1.4)
	if _own_nail != null:
		game.think("A sua, de hoje, está por cima.\nA dela ficou presa no pano. Desde aquela noite.", 5.0)
		await game.wait(2.4)
	else:
		game.think("A unha dela.\nVocê nunca contou a ninguém.", 4.0)
	await _released()
	_clicked = false
	_hint.text = "[E] Tirar a unha"
	while not _clicked:
		await game.next_frame()
	_hint.text = ""
	if _own_nail != null:
		await _move(_own_nail, _own_nail.position + Vector3(0.10, 0.0, 0.05), 0.7)
		_own_nail.visible = false
	await _pick_nail()
	_view(KERCHIEF_VIEW, 1.8)
	var opening := create_tween()
	opening.tween_method(table.set_kerchief, 0.0, 1.0, 1.6)
	_sound(RitualSfx.rustle(1.2), -13.0)
	await _carry(SewingTable.NAIL + Vector3(-0.05, 0.08, 0.02), 1.6)
	await _carry(SewingTable.NAIL, 0.9)
	await _put_away(table.needle_hand)
	game.think("De volta ao lenço.", 2.6)
	await game.wait(1.6)


## O que pôr no lugar: olhar para o boneco ou para a tesoura, ou levantar.
## [param refusal] diz por que ela não pode ser chamada pelo nome; vazio, pode.
func decide(refusal: String) -> Choice:
	game.step = "decidir_costura"
	await _view(TABLE_VIEW, 1.6)
	await _released()
	var gaze := 0.0
	var shown := 0.0
	var warned := false
	_clicked = false
	_drag = 0.0
	while true:
		await game.next_frame()
		var delta := get_process_delta_time()
		gaze = clampf(gaze + Input.get_axis("move_left", "move_right") * delta * 2.0 + _drag, -1.0, 1.0)
		_drag = 0.0
		shown = lerpf(shown, gaze, 1.0 - exp(-delta * 5.0))
		var side: Array = TEAR_VIEW if shown < 0.0 else SCISSORS_VIEW
		var near := smoothstep(0.0, 1.0, absf(shown))
		table.look(TABLE_VIEW[0].lerp(side[0], near), TABLE_VIEW[1].lerp(side[1], near), lerpf(TABLE_VIEW[2], side[2], near), 0.0)
		if Input.is_action_just_pressed("move_back"):
			_hint.text = ""
			return Choice.LEAVE
		if absf(gaze) < 0.5:
			_hint.text = "[A] [D] Olhar     [S] Levantar"
			_clicked = false
			continue
		if gaze > 0.0:
			_hint.text = "[E] Pegar a tesoura     [S] Levantar"
			if not warned:
				warned = true
				game.think("A sua unha, no lugar da dela.", 4.0)
		else:
			_hint.text = "[E] %s     [S] Levantar" % ("Escrever um nome" if refusal.is_empty() else "Olhar")
		if not _clicked:
			continue
		_clicked = false
		if gaze > 0.0:
			_hint.text = ""
			return Choice.OWN_NAIL
		if not refusal.is_empty():
			game.think(refusal, 6.0)
			continue
		_hint.text = ""
		if await _ask_her_name():
			return Choice.NAME
		_clicked = false
	return Choice.LEAVE


## Um nome errado não custa nada: dá para tentar de novo, ou levantar.
func _ask_her_name() -> bool:
	var terminal := game.terminal
	game.clear_thought()
	terminal.open(false)
	terminal.note("De quem era?", "cccccc")
	var written := await terminal.ask_text("um nome")
	await terminal.pause(1.6)
	terminal.close()
	if is_her_name(written):
		return true
	wrong_names += 1
	game.think("O pano continua quieto. Não era esse." if wrong_names % 2 == 1 else "Ela deixou uma letra em cada folha.\nAs flores dizem a ordem.", 5.5)
	return false


## A ponta da sua unha vai para dentro, e o rasgo se fecha sem ajuda. Termina no preto.
func swap() -> void:
	await cut_own_nail()
	await put_nail_in()
	game.step = "fechando"
	await _view(DOLL_VIEW, 1.6)
	game.think("O fio já sabe o caminho.", 3.6)
	await game.wait(0.8)
	for n in range(1, SewingTable.STITCHES + 1):
		_sound(RitualSfx.thread(0.5), -11.0)
		var time := 0.0
		while time < 0.5:
			await game.next_frame()
			time += get_process_delta_time()
			var t := minf(time / 0.5, 1.0)
			table.set_stitch(n, t, table.stitch_end(n) + Vector3(table.stitch_side(n) * 0.05, 0.012, 0.02))
			if n == NAIL_STITCH:
				table.nail.position.y = nail_rest().y - 0.012 * t
	_no_thread()
	await game.wait(1.2)
	await _fade(1.0, 2.2)


## O nome foi dito. Ela chama uma última vez, e o boneco vira só pano.
func let_go() -> void:
	game.step = "responder"
	game.tv_sound.stop()
	game.drone.stop()
	await _view(DOLL_VIEW, 2.6)
	await game.wait(2.4)
	game.think("Desculpa.", 3.4)
	await game.wait(5.0)
	game.say("mou ii kai?\n[font_size=22]já posso ir?[/font_size]")
	await game.wait(2.6)
	var terminal := game.terminal
	while true:
		terminal.open(false)
		var ready := await terminal.ask_choice(["Mada da yo (ainda não)", "Mou ii yo (pode ir)"]) == 1
		await terminal.pause(0.8)
		terminal.close()
		if ready:
			break
		game.say("tudo bem. eu espero.")
		await game.wait(5.0)
		game.say("mou ii kai?\n[font_size=22]já posso ir?[/font_size]")
		await game.wait(2.0)
	game.say("")
	await game.wait(1.6)
	# O arroz se acomoda, e a barriga desce como a de quem adormece.
	_sound(RitualSfx.rustle(2.6), -17.0)
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_method(table.set_fill, 1.0, 0.3, 4.5)
	await tween.finished
	await game.wait(1.6)
	await _fade(1.0, 2.4)


## Desmonta a mesa. No preto, quando [param in_the_dark]; senão, como a costura.
func pack_up(in_the_dark: bool) -> void:
	if not in_the_dark:
		await clean_up()
		return
	game.player.camera.make_current()
	table.queue_free()
	_hint.queue_free()
	game.set_mood(game.mood)


func _unpick_one(n: int) -> void:
	var side := -table.stitch_side(n)
	var hand := table.needle_hand if side > 0.0 else table.other_hand
	var idle := table.other_hand if side > 0.0 else table.needle_hand
	hand.get_node("Needle").visible = false
	var from := table.stitch_end(n) - SewingTable.PINCH + Vector3(0.0, 0.014, 0.004)
	var to := from + Vector3(side * 0.07, 0.045, 0.035)
	if idle.visible:
		_put_away(idle)
	if not hand.visible:
		hand.position = from + Vector3(side * 0.16, 0.10, 0.12)
		hand.visible = true
	table.hang_thread(table.stitch_end(n), hand.position + SewingTable.PINCH, 0.01)
	await _move(hand, from, 0.45)
	var loose := 0.0
	var pulling := false
	_drag = 0.0
	while loose < 1.0:
		await game.next_frame()
		var gesture := maxf(Input.get_axis("move_left", "move_right") * side, 0.0) * get_process_delta_time() / UNPICK_SECONDS + maxf(_drag * side, 0.0)
		_drag = 0.0
		if gesture > 0.0 and not pulling:
			_sound(RitualSfx.thread(UNPICK_SECONDS), -10.0)
		pulling = gesture > 0.0
		loose = minf(loose + gesture, 1.0)
		_hint.text = "" if pulling else ("[D] Puxar a linha  →" if side > 0.0 else "←  [A] Puxar a linha")
		hand.position = from.lerp(to, smoothstep(0.0, 1.0, loose))
		table.set_stitch(n, 1.0 - loose, hand.position + SewingTable.PINCH)
		if n == NAIL_STITCH:
			table.nail.position.y = nail_rest().y - 0.012 * (1.0 - loose)
	_hint.text = ""
	if n == 6:
		game.think("Os pontos são tortos. Você tinha pressa.", 4.0)


func _put_away(hand: Node3D) -> void:
	await _move(hand, hand.position + Vector3(signf(hand.scale.x) * 0.18, 0.12, 0.14), 0.7)
	hand.visible = false


## A unha cortada esta noite, por cima da antiga.
func _put_tonights_nail() -> void:
	_own_nail = table.nail.duplicate()
	table.add_child(_own_nail)
	var fresh := table.resting_hand.get_node("NailTip") as MeshInstance3D
	(_own_nail.get_node("Nail") as MeshInstance3D).material_override = fresh.mesh.surface_get_material(0)
	_own_nail.position = nail_rest() + Vector3(0.007, 0.002, -0.013)
	_own_nail.rotation.y = 1.9


func _no_thread() -> void:
	var none: Array[Vector3] = []
	table.draw_thread(none)
