class_name Sewing
extends Chapter
## A costura, jogada com as mãos. play() conta a cena do capítulo 2 e deixa em
## game.flags: used_own_nail e doll_name.
##
## Cada passo é uma função que outra cena pode chamar com await (a noite de 2007, a
## descostura). Tudo funciona só com o teclado; o mouse é alternativa.
##   var sewing := game.make_part("res://scripts/ritual/sewing.gd") as Sewing
##   await sewing.set_up()          # monta a mesa e prende o jogador; aceita outro lugar
##   await sewing.fill()            # segurar [E]: arroz
##   await sewing.open_kerchief()   # segurar [E]: lenço
##   var own := await sewing.choose_nail()   # olhar para um lado e [E]; true é a tesoura
##   await sewing.cut_own_nail()    # ou take_old_nail(): a unha do lenço
##   await sewing.put_nail_in()
##   await sewing.sew()             # um gesto por ponto; o último se dá sozinho
##   await sewing.ask_name()        # grava doll_name
##   await sewing.clean_up()        # desmonta e devolve o jogador
##   game.drop_part(sewing)
## Passos podem faltar: para começar de um boneco já cheio, sewing.table.set_fill(1.0).
## O que se vê, com funções de 0 a 1 para animar o resto, está em sewing_table.gd.

const FILL_SECONDS := 20.0
const OPEN_SECONDS := 3.0
const CUT_SECONDS := 1.3
## O ponto que cobre a unha.
const NAIL_STITCH := 4
const MOUSE_PULL := 0.0035
## Câmera de cada passo: [de onde, para onde, abertura].
const DOLL_VIEW := [Vector3(-0.4, 0.33, 0.47), Vector3(-0.45, 0.06, 0.02), 42.0]
const KERCHIEF_VIEW := [Vector3(0.43, 0.32, 0.34), Vector3(0.45, 0.0, 0.0), 40.0]
const NAIL_VIEW := [Vector3(0.39, 0.17, 0.16), Vector3(0.402, 0.0, 0.002), 32.0]
const SCISSORS_VIEW := [Vector3(0.5, 0.24, 0.24), Vector3(0.53, 0.0, 0.015), 36.0]
const CUT_VIEW := [Vector3(0.43, 0.23, 0.2), Vector3(0.405, 0.012, 0.125), 27.0]
const TEAR_VIEW := [Vector3(-0.43, 0.27, 0.24), Vector3(-0.465, 0.075, 0.035), 36.0]
const FACE_VIEW := [Vector3(-0.47, 0.22, 0.12), Vector3(-0.47, 0.04, -0.09), 40.0]

var table: SewingTable

var _hint: Label
var _clicked := false
var _drag := 0.0
var _pour_sound := AudioStreamPlayer.new()
var _hand_sound := AudioStreamPlayer.new()


func play() -> void:
	await set_up()
	await fill()
	await open_kerchief()
	game.flags.used_own_nail = await choose_nail()
	if game.flags.used_own_nail:
		await cut_own_nail()
	else:
		await take_old_nail()
	await put_nail_in()
	await sew()
	await ask_name()
	await clean_up()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		_clicked = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_clicked = true
	elif event is InputEventMouseMotion:
		_drag += event.relative.x * MOUSE_PULL


# --- Passos ---------------------------------------------------------------------

## Monta a cena sobre a mesa de costura, ou com a origem em [param place]: o meio de
## um tampo de 1,2 por 0,6 m, com quem costura em +Z.
func set_up(place := Transform3D.IDENTITY) -> void:
	game.begin_scene()
	game.set_notes("")
	game.clear_thought()
	if place == Transform3D.IDENTITY:
		place = (game.house.get_node("SewMachine") as Node3D).global_transform.translated_local(Vector3(0.0, 0.701, 0.0))
	await _fade(1.0, 0.5)
	table = SewingTable.new()
	game.add_child(table)
	table.global_transform = place
	table.set_kerchief(0.0)
	_view(DOLL_VIEW, 0.0)
	table.camera.make_current()
	game.set_light(1.5, 0.35)
	_hint = game.get_node("Ui/Hint").duplicate()
	game.ui.add_child(_hint)
	game.ui.move_child(_hint, game.terminal.get_index())
	_pour_sound.stream = RitualSfx.pour()
	_pour_sound.volume_db = -60.0
	for sound: AudioStreamPlayer in [_pour_sound, _hand_sound]:
		add_child(sound)
	await _fade(0.0, 0.9)


## Segurar [E] enche; soltar para. Quase no fim o arroz falha sozinho por um
## instante, e no silêncio alguma coisa se ajeita debaixo do pano.
func fill() -> void:
	game.step = "costura_arroz"
	await table.move_sack(true, 1.1)
	_pour_sound.play()
	var amount := 0.0
	var settled := false
	await _released()
	while amount < 1.0:
		await game.next_frame()
		var delta := get_process_delta_time()
		var on := _holding()
		_hint.text = "" if on else "[E] Segurar para encher"
		table.pour(on, delta)
		_pour_sound.volume_db = move_toward(_pour_sound.volume_db, -11.0 if on else -60.0, delta * 160.0)
		if on:
			amount += delta / FILL_SECONDS
			table.set_fill(amount)
		if amount > 0.84 and not settled:
			settled = true
			await _settle()
	_hint.text = ""
	_pour_sound.stop()
	while table.is_pouring():
		await game.next_frame()
		table.pour(false, get_process_delta_time())
	table.move_sack(false, 1.2)
	game.think("Pesado como um bicho dormindo.", 3.0)
	await game.wait(3.2)


## Segurar [E] abre o lenço, uma ponta de cada vez.
func open_kerchief() -> void:
	game.step = "costura_lenco"
	game.think("Falta a unha.", 2.6)
	await _view(KERCHIEF_VIEW, 2.2)
	await _released()
	var amount := 0.0
	var heard := -1
	while amount < 1.0:
		await game.next_frame()
		_hint.text = "" if _holding() else "[E] Segurar para abrir"
		if _holding():
			amount += get_process_delta_time() / OPEN_SECONDS
			table.set_kerchief(amount)
			if int(amount * 5.5) > heard and heard < 3:
				heard += 1
				_sound(RitualSfx.rustle(0.6), -12.0)
	_hint.text = ""
	game.think("Uma unha. Pequena, antiga.", 3.2)
	await game.wait(1.6)


## Espera o jogador olhar para a unha ou para a tesoura e pegar com [E]. Devolve
## true para a tesoura: cortar a própria.
func choose_nail() -> bool:
	game.step = "costura_escolha"
	var gaze := 0.0
	var shown := 0.0
	_clicked = false
	_drag = 0.0
	while true:
		await game.next_frame()
		var delta := get_process_delta_time()
		gaze = clampf(gaze + Input.get_axis("move_left", "move_right") * delta * 2.0 + _drag, -1.0, 1.0)
		_drag = 0.0
		shown = lerpf(shown, gaze, 1.0 - exp(-delta * 5.0))
		var side: Array = NAIL_VIEW if shown < 0.0 else SCISSORS_VIEW
		var near := smoothstep(0.0, 1.0, absf(shown))
		table.look(KERCHIEF_VIEW[0].lerp(side[0], near), KERCHIEF_VIEW[1].lerp(side[1], near), lerpf(KERCHIEF_VIEW[2], side[2], near), 0.0)
		if absf(gaze) < 0.5:
			_hint.text = "[A] [D] Olhar"
			_clicked = false
			continue
		_hint.text = "[E] Pegar a unha" if gaze < 0.0 else "[E] Pegar a tesoura"
		if _clicked:
			break
	_hint.text = ""
	game.clear_thought()
	return gaze > 0.0


## A mão esquerda pousa na mesa e a tesoura corta a ponta da unha. Sem sangue.
func cut_own_nail() -> void:
	game.step = "costura_corte"
	var hand := table.resting_hand
	var tip := hand.get_node("NailTip") as Node3D
	var scissors := table.scissors
	hand.position = SewingTable.FINGER + Vector3(-0.05, 0.03, 0.3)
	hand.visible = true
	_view(CUT_VIEW, 1.8)
	await _move(hand, SewingTable.FINGER, 1.4)
	# As lâminas vêm da direita, deitadas sobre a ponta da unha, sem tocar no dedo.
	var cut := SewingTable.FINGER + tip.position + Vector3(0.0, 0.0035, 0.0)
	var way := Vector3(-1.0, 0.0, -0.18).normalized()
	var turned := Basis(way.cross(Vector3.UP), Vector3.UP, -way)
	# A lâmina de cá fica parada na linha do corte; só a de lá se fecha.
	var open := func(angle: float) -> void:
		table.open_scissors(angle)
		scissors.quaternion = Quaternion(Vector3.UP, -angle) * turned.get_rotation_quaternion()
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tween.tween_property(scissors, "position", cut - way * 0.052, 1.1)
	tween.tween_property(scissors, "quaternion", Quaternion(Vector3.UP, -0.3) * turned.get_rotation_quaternion(), 1.1)
	tween.tween_method(table.open_scissors, 0.0, 0.3, 1.1)
	await tween.finished
	await _released()
	var closed := 0.0
	while closed < 1.0:
		await game.next_frame()
		_hint.text = "" if _holding() else "[E] Segurar para cortar"
		closed = clampf(closed + get_process_delta_time() / (CUT_SECONDS if _holding() else -CUT_SECONDS), 0.0, 1.0)
		open.call(lerpf(0.3, 0.1, closed))
	_hint.text = ""
	_sound(RitualSfx.snip(), -3.0)
	create_tween().tween_method(open, 0.1, 0.0, 0.05)
	_swap_nail(hand.position + tip.position, tip)
	await game.wait(0.12)
	# A mão se encolhe um pouco, e a ponta cai no pano.
	_move(hand, SewingTable.FINGER + Vector3(-0.004, 0.0, 0.012), 0.12)
	await _move(table.nail, Vector3(SewingTable.FINGER.x + 0.006, 0.0015, SewingTable.FINGER.z - 0.03), 0.22)
	game.think("Dói mais do que devia.", 3.0)
	await game.wait(1.8)
	_move(scissors, SewingTable.SCISSORS + Vector3(0.0, 0.0, 0.02), 1.0)
	await _move(hand, SewingTable.FINGER + Vector3(-0.05, 0.03, 0.3), 1.0)
	hand.visible = false
	await _pick_nail()


## A mão direita pega a unha do lenço.
func take_old_nail() -> void:
	game.step = "costura_unha"
	await _pick_nail()
	game.think("Mais fácil assim. Foi mais fácil da outra vez também.", 4.0)
	await game.wait(1.4)


## A unha vai para dentro do rasgo, em cima do arroz.
func put_nail_in() -> void:
	var rest := nail_rest()
	var above := rest + Vector3(0.02, 0.09, 0.02)
	table.carry_nail(above + Vector3(0.25, 0.05, 0.1))
	await _view(TEAR_VIEW, 2.2)
	await _carry(above, 0.9)
	await _carry(rest, 0.9)
	_sound(Sfx.rice(), -16.0)
	await game.wait(0.3)
	await _move(table.needle_hand, table.needle_hand.position + Vector3(0.16, 0.12, 0.12), 1.0)
	await game.wait(0.7)


## Um gesto por ponto: puxar a linha para o lado em que a agulha saiu, com [A] e
## [D], as setas ou o mouse. Soltar afrouxa. O último ponto se dá sozinho.
func sew() -> void:
	game.step = "costura_pontos"
	var hand := table.needle_hand
	hand.get_node("Needle").visible = true
	hand.position = table.stitch_start(1) + Vector3(0.12, 0.09, 0.06)
	hand.visible = true
	for n in range(1, SewingTable.STITCHES):
		await _pierce(hand, n)
		hand = await _pass_needle(hand, table.needle_hand if table.stitch_side(n) > 0.0 else table.other_hand)
		await _pull(hand, n)
	await _last_stitch()


## Pergunta o nome do boneco, que não pode ser o do jogador, e guarda em doll_name.
func ask_name() -> void:
	game.step = "costura_nome"
	var terminal := game.terminal
	await _view(FACE_VIEW, 2.0)
	terminal.open(false)
	terminal.note("Ele precisa de um nome. Não pode ser o seu.", "cccccc")
	var doll_name := await terminal.ask_text("nome do boneco")
	while doll_name.to_lower() == game.flags.your_name.to_lower():
		terminal.note("Não pode ser o seu.", "cccccc")
		doll_name = await terminal.ask_text("nome do boneco")
	game.flags.doll_name = doll_name
	await terminal.pause(0.6)
	terminal.close()


## Desmonta a mesa e devolve o jogador, com a luz que a casa tinha.
func clean_up() -> void:
	await _fade(1.0, 0.7)
	game.player.camera.make_current()
	table.queue_free()
	_hint.queue_free()
	game.set_mood(game.mood)
	game.end_scene()
	await _fade(0.0, 0.7)


## Onde a unha fica dentro do rasgo.
func nail_rest() -> Vector3:
	return SewingTable.DOLL + (table.doll.get_node("NailRest") as Node3D).position


# --- Dentro dos passos ------------------------------------------------------------

func _settle() -> void:
	_hint.text = ""
	_pour_sound.volume_db = -60.0
	var time := 0.0
	while time < 1.1:
		await game.next_frame()
		time += get_process_delta_time()
		table.pour(false, get_process_delta_time())
	_sound(RitualSfx.rustle(1.2), -13.0)
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_method(table.set_settle, 0.0, 1.0, 0.7)
	tween.tween_method(table.set_settle, 1.0, 0.0, 1.1)
	await tween.finished
	await game.wait(0.9)


func _pick_nail() -> void:
	var hand := table.needle_hand
	hand.get_node("Needle").visible = false
	var held := table.nail.position
	hand.position = held + Vector3(0.16, 0.12, 0.12)
	hand.visible = true
	await _move(hand, held - SewingTable.PINCH + SewingTable.NAIL_GRIP, 1.1)
	await game.wait(0.25)
	await _carry(held + Vector3(0.02, 0.1, 0.06), 1.0)


## A ponta cortada vira a unha da cena; a antiga fica no lenço.
func _swap_nail(at: Vector3, tip: Node3D) -> void:
	table.nail = table.nail.duplicate()
	table.add_child(table.nail)
	(table.nail.get_node("Nail") as MeshInstance3D).material_override = (tip as MeshInstance3D).mesh.surface_get_material(0)
	tip.visible = false
	table.nail.position = at


## A agulha vai até o outro lado do rasgo e fura.
func _pierce(hand: Node3D, n: int) -> void:
	var from := hand.position
	var to := table.stitch_end(n) + Vector3(0.0, -0.007, 0.0)
	var seconds := randf_range(0.8, 1.0)
	var time := 0.0
	while time < seconds:
		await game.next_frame()
		time += get_process_delta_time()
		var t := smoothstep(0.0, 1.0, time / seconds)
		hand.position = from.lerp(to, t) + Vector3.UP * sin(PI * t) * 0.02
		table.hang_thread(table.stitch_start(n), _eye(hand), 0.02 * sin(PI * t) + 0.004)
	_sound(RitualSfx.pierce(), -8.0)
	await game.wait(0.15)


## A outra mão pega a agulha do lado em que ela saiu. Devolve a mão que ficou.
func _pass_needle(from: Node3D, to: Node3D) -> Node3D:
	if from == to:
		return to
	var at := from.position
	var away := Vector3(signf(to.scale.x) * 0.16, 0.08, 0.12)
	to.position = at + away
	to.get_node("Needle").visible = false
	to.visible = true
	_move(from, at + away * Vector3(-1.0, 1.0, 1.0), 0.55)
	from.get_node("Needle").visible = false
	table.lone_needle.position = at
	table.lone_needle.visible = true
	await _move(to, at, 0.5)
	table.lone_needle.visible = false
	to.get_node("Needle").visible = true
	return to


func _pull(hand: Node3D, n: int) -> void:
	var side := table.stitch_side(n)
	var from := hand.position
	var to := table.stitch_end(n) + Vector3(side * 0.055, 0.05, 0.03)
	# No meio da costura a linha prende uma vez, e o pano reclama.
	var catches := n == 5
	var seconds := randf_range(1.6, 2.0)
	var nail_height := table.nail.position.y
	var tightness := 0.0
	var pulling := false
	var idle := 1.0
	_drag = 0.0
	while tightness < 1.0:
		await game.next_frame()
		var delta := get_process_delta_time()
		var gesture := maxf(Input.get_axis("move_left", "move_right") * side, 0.0) * delta / seconds + maxf(_drag * side, 0.0)
		_drag = 0.0
		if catches and tightness > 0.55 and tightness < 0.7:
			gesture *= 0.16
			table.set_settle(smoothstep(0.55, 0.7, tightness) * 0.3)
		if gesture > 0.0 and not pulling:
			_sound(RitualSfx.thread(seconds), -9.0)
		# O mouse anda aos pulos: só afrouxa quem parou mesmo de puxar.
		idle = 0.0 if gesture > 0.0 else idle + delta
		pulling = idle < 0.3
		tightness = clampf(tightness + (gesture if pulling else -0.12 * delta), 0.0, 1.0)
		_hint.text = "" if pulling else ("[D] Puxar a linha  →" if side > 0.0 else "←  [A] Puxar a linha")
		hand.position = from.lerp(to, smoothstep(0.0, 1.0, tightness))
		table.set_stitch(n, tightness, _eye(hand))
		if n == NAIL_STITCH:
			table.nail.position.y = nail_height - 0.012 * smoothstep(0.3, 0.9, tightness)
	_hint.text = ""
	if catches:
		table.set_settle(0.0)
	await game.wait(0.25)


## A mão larga a agulha. Ninguém puxa a linha.
func _last_stitch() -> void:
	var hand := table.other_hand if table.other_hand.position.y < table.needle_hand.position.y else table.needle_hand
	var n := SewingTable.STITCHES
	var needle := table.lone_needle
	needle.position = hand.position
	needle.visible = true
	hand.get_node("Needle").visible = false
	var end := table.stitch_end(n)
	var lying := end + Vector3(-0.035, 0.006, 0.02)
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tween.tween_property(hand, "position", hand.position + Vector3(hand.scale.x * 0.18, 0.1, 0.14), 1.3)
	tween.tween_property(needle, "position", lying, 0.6)
	tween.tween_property(needle, "rotation", Vector3(0.3, 0.0, 1.2), 0.6)
	while tween.is_running():
		await game.next_frame()
		table.hang_thread(table.stitch_start(n), _eye(needle), 0.012)
	hand.visible = false
	await game.wait(1.8)
	# Primeiro a agulha se levanta, depois a linha corre.
	tween = create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(needle, "position", end + Vector3(0.0, -0.007, 0.0), 1.3)
	tween.parallel().tween_property(needle, "rotation", Vector3.ZERO, 1.3)
	while tween.is_running():
		await game.next_frame()
		table.hang_thread(table.stitch_start(n), _eye(needle), 0.012)
	_sound(RitualSfx.pierce(), -10.0)
	await game.wait(0.7)
	_sound(RitualSfx.thread(2.2), -9.0)
	var out := end + Vector3(table.stitch_side(n) * 0.05, 0.004, 0.02)
	tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tween.tween_property(needle, "position", out, 2.2)
	tween.tween_property(needle, "rotation", Vector3(0.2, 0.0, 1.45), 2.2)
	var time := 0.0
	while time < 2.2:
		await game.next_frame()
		time += get_process_delta_time()
		table.set_stitch(n, minf(time / 2.2, 1.0), _eye(needle))
	table.set_stitch(n, 1.0, _eye(needle))
	await game.wait(1.0)
	game.think("O fio era do tamanho exato.", 3.4)
	await game.wait(3.6)


func _eye(holder: Node3D) -> Vector3:
	return holder.position + holder.basis * (table.needle_hand.get_node("Eye") as Node3D).position


func _view(view: Array, seconds: float) -> void:
	await table.look(view[0], view[1], view[2], seconds)


func _move(item: Node3D, to: Vector3, seconds: float) -> void:
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(item, "position", to, seconds)
	await tween.finished


func _carry(to: Vector3, seconds: float) -> void:
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(table.carry_nail, table.nail.position, to, seconds)
	await tween.finished


func _sound(stream: AudioStream, volume: float) -> void:
	_hand_sound.stream = stream
	_hand_sound.volume_db = volume
	_hand_sound.pitch_scale = randf_range(0.93, 1.08)
	_hand_sound.play()


func _fade(alpha: float, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(game.black, "color:a", alpha, seconds)
	await tween.finished


func _holding() -> bool:
	return Input.is_action_pressed("interact") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)


## Espera soltar o que ficou apertado do passo anterior.
func _released() -> void:
	while _holding():
		await game.next_frame()
