## Plano: look (olha no armário), name, choice (0 diz que olhou e que lembra).
extends "res://tools/play/bot.gd"

const BRANCHES := {
	"olhou_e_disse": {"look": true, "choice": 0},
	"olhou_e_mentiu": {"look": true, "choice": 1},
	"nao_olhou_e_mentiu": {"look": false, "choice": 0},
	"nao_olhou_e_disse": {"look": false, "choice": 1, "name": "vc não sabe nem eu"},
	"voltou": {"look": true, "choice": 0, "memory": {"name": "Bia", "unfinished": true, "left_at": 0.0}},
}


func play() -> void:
	var is_new := not game.memory.has("name")
	await secs(1.5)
	check((game.step == "antes") == is_new, "o motivo é contado a quem chega pela primeira vez")
	await shot("antes")
	await until(func() -> bool: return game.step == "deitado", 40.0, "abrir os olhos")
	await secs(3.8)
	await shot("deitado")
	await until(func() -> bool: return game.step == "quarto", 50.0, "levantar")
	check(game.house.room_at(game.player.global_position) == "kids_room" and game.player.can_walk, "de pé no quarto")
	await secs(1.0)
	await shot("quarto")
	if plan.get("look", true):
		await use("armario")
	await use("rolo")
	await secs(0.6)
	check("esperar" in game._thought.text, "o rolo diz o que está escrito")
	await shot("rolo")
	var returning := game.memory.get("unfinished", false) as bool
	await use("pc")
	await talk(func() -> bool: return game.terminal.can_leave)
	await secs(0.5)
	await shot("conversa1")
	check(game.flags.your_name == plan.get("name", "Bia"), "nome guardado")
	check(was_told("por que você saiu?") == returning, "ela só pergunta por que saiu a quem saiu")
	var lied: bool = plan.get("look", true) != (plan.get("choice", 0) == 0)
	check(game.flags.lies == (["wardrobe"] if lied else []), "mentira sobre o armário guardada")
	await tap(KEY_ESCAPE)
	check(not game.seated, "levantou com Esc")
