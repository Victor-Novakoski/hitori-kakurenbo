## Plano: choice (0 usa a própria unha), stabs, look_back, doll.
extends "res://tools/play/bot.gd"

const BRANCHES := {
	"propria_unha": {"choice": 0, "stabs": 1},
	"unha_dela": {"choice": 1, "stabs": 5, "look_back": true},
}


func play() -> void:
	for item: String in ["boneco", "arroz", "linha"]:
		await use(item)
		await secs(0.2)
	await shot("itens")
	await use("costura")
	await _sew()
	await talk(func() -> bool: return game.step == "banheira")
	check(game.flags.doll_name == plan.get("doll", "Momo"), "nome do boneco guardado")
	check(game.flags.used_own_nail == (plan.get("choice", 0) == 0), "unha guardada")
	await use("banheira")
	await secs(0.5)
	await shot("na_agua")
	await use("tv")
	await secs(3.0)
	await shot("tv_ligada")
	var time := 0.0
	while game.step == "contando" and time < 40.0:
		await tap(KEY_E)
		await secs(0.6)
		time += 0.75
	check(game.step == "procurar", "contou até dez")
	check("na banheira" in game._notes.text, "o objetivo aparece: " + game._notes.text)
	await use("furar")
	await secs(0.3)
	for i: int in plan.get("stabs", 1):
		await tap(KEY_E)
		await secs(0.2)
	await check_light("banheiro")
	await shot("furou")
	await route(game.house.at("kitchen", Vector3(0.0, 0.0, 0.2)))
	await secs(0.5)
	await route(game.house.at("genkan", Vector3(0.0, 0.0, -0.2)))
	check(game.step == "furou" and not game.doll.visible, "o boneco saiu da banheira")
	check(game.flags.stabs == plan.get("stabs", 1), "facadas contadas")
	var looked: int = game.flags.looked_back
	await use("pc")
	await talk(func() -> bool: return game.step == "esconder")
	check(game.flags.looked_back - looked == int(plan.get("look_back", false)), "olhar para trás guardado")
	check(game.flags.said_come == (plan.get("choice", 0) == 1), "resposta a mou ii kai guardada")


## A costura, com teclas.
func _sew() -> void:
	await until(func() -> bool: return game.step == "costura_arroz", 5.0, "mesa montada")
	await secs(1.5)
	await shot("arroz_vazio")
	for i in 3:
		key(KEY_E, true)
		await secs(6.0)
		await shot("arroz_%d" % i)
		key(KEY_E, false)
		await secs(0.4)
	await _hold_until("costura_lenco")
	await secs(3.0)
	await shot("lenco_dobrado")
	await tap(KEY_E, 1.4)
	await shot("lenco_abrindo")
	await _hold_until("costura_escolha")
	await secs(0.5)
	await shot("escolha")
	var own: bool = plan.get("choice", 0) == 0
	await tap(KEY_D if own else KEY_A, 1.0)
	await secs(0.8)
	await shot("olhou")
	await tap(KEY_E)
	if own:
		await until(func() -> bool: return game.step == "costura_corte", 2.0, "tesoura")
		await secs(3.0)
		await shot("antes_do_corte")
		await tap(KEY_E, 1.0)
		await shot("cortando")
		await tap(KEY_E, 1.9)
		await secs(0.4)
		await shot("cortou")
	else:
		await secs(1.3)
		await shot("pegou")
	var sewing := _sewing()
	await until(func() -> bool: return sewing.table.nail.position.distance_to(sewing.nail_rest()) < 0.001, 20.0, "unha no boneco")
	await secs(1.2)
	await shot("unha_dentro")
	await until(func() -> bool: return game.step == "costura_pontos", 3.0, "agulha")
	for n in range(1, SewingTable.STITCHES):
		await secs(2.0)
		var toward := KEY_D if sewing.table.stitch_side(n) > 0.0 else KEY_A
		if n in [2, 3, 6]:
			key(toward, true)
			await secs(0.7)
			await shot("ponto_%d" % n)
		if n == 5 and not own:
			await _drag(sewing.table.stitch_side(n), n)
			continue
		key(toward, true)
		await until(func() -> bool: return sewing.table.stitch(n).visible, 6.0, "ponto %d" % n)
		key(toward, false)
	await secs(2.5)
	await shot("largou")
	await secs(3.8)
	await shot("sozinho")
	await until(func() -> bool: return sewing.table.stitch(SewingTable.STITCHES).visible, 6.0, "o último ponto")
	await secs(1.3)
	await shot("fechado")
	await until(func() -> bool: return game.step == "costura_nome", 6.0, "nome")


## Puxa o ponto só com o mouse.
func _drag(side: float, n: int) -> void:
	for i in 90:
		if _sewing().table.stitch(n).visible:
			return
		var event := InputEventMouseMotion.new()
		event.relative = Vector2(side * 12.0, 0.0)
		Input.parse_input_event(event)
		await secs(0.05)
	check(false, "o mouse não puxou a linha")


func _hold_until(step: String) -> void:
	key(KEY_E, true)
	await until(func() -> bool: return game.step == step, 20.0, step)
	key(KEY_E, false)


func _sewing() -> Sewing:
	for part in game.get_children():
		if part is Sewing:
			return part
	return null
