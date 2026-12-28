## Plano: choice. As escolhas de antes vêm em flags.
extends "res://tools/play/bot.gd"

const BRANCHES := {
	"escondido": {},
	"trocado": {"flags": {"swapped": true, "hideouts": [], "outcome": -1, "used_own_nail": true, "looked_back": 2}},
}


func play() -> void:
	var flags := game.flags
	var lines := {"heard": []}
	await use("pc")
	await talk(func() -> bool:
		if game.seated:
			lines.heard = game.terminal._lines.duplicate()
		return game.step == "reflexo")
	var heard := "\n".join(lines.heard)
	check(("você não me procurou." in heard) == flags.swapped, "fala de quem trocou de papel")
	check(("você se escondeu" in heard) == not flags.swapped, "fala de quem se escondeu")
	check(("você olhou para trás" in heard) == (flags.looked_back > 0), "fala sobre olhar para trás")
	check(("hoje você usou a sua." in heard) == flags.used_own_nail, "fala sobre a unha")
	await secs(9.5)
	await shot("reflexo")
	# A noite de 2007 entra aqui.
