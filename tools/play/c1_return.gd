## Plano: lock (tranca a porta), name, choice (0 diz que trancou e que lembra).
extends "res://tools/play/bot.gd"

const BRANCHES := {
	"trancou_e_disse": {"lock": true, "choice": 0},
	"trancou_e_mentiu": {"lock": true, "choice": 1},
	"nao_trancou_e_mentiu": {"lock": false, "choice": 0},
	"nao_trancou_e_disse": {"lock": false, "choice": 1, "name": "vc não sabe nem eu"},
	"voltou": {"lock": true, "choice": 0, "memory": {"name": "Bia", "unfinished": true, "left_at": 0.0}},
}


func play() -> void:
	var is_new := not game.memory.has("name")
	await secs(1.5)
	check((game.step == "antes") == is_new, "o motivo é contado a quem chega pela primeira vez")
	await shot("antes")
	await until(func() -> bool: return game.step == "chegada", 40.0, "chegar à casa")
	await secs(3.0)
	await shot("chegada")
	if plan.get("lock", true):
		await use("porta")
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
	var lied: bool = plan.get("lock", true) != (plan.get("choice", 0) == 0)
	check(game.flags.lies == (["door"] if lied else []), "mentira sobre a porta guardada")
	await tap(KEY_ESCAPE)
	check(not game.seated, "levantou com Esc")
