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
	await use("furar")
	await secs(0.3)
	for i: int in plan.get("stabs", 1):
		await tap(KEY_E)
		await secs(0.2)
	await check_light("banheiro")
	await shot("furou")
	await route(Vector3(2.2, 0, -6.1))
	await secs(0.5)
	await route(Vector3(-2.2, 0, 6.1))
	check(game.step == "furou" and not game.doll.visible, "o boneco saiu da banheira")
	check(game.flags.stabs == plan.get("stabs", 1), "facadas contadas")
	var looked: int = game.flags.looked_back
	await use("pc")
	await talk(func() -> bool: return game.step == "esconder")
	check(game.flags.looked_back - looked == int(plan.get("look_back", false)), "olhar para trás guardado")
	check(game.flags.said_come == (plan.get("choice", 0) == 1), "resposta a mou ii kai guardada")
