## Plano: hide (se esconde ou é achado), outcome (0 a 2) e watch_doll (olha o
## boneco do outro lado do jardim).
extends "res://tools/play/bot.gd"

const BRANCHES := {
	"ela_passa": {"outcome": 0, "watch_doll": true},
	"ela_fica": {"outcome": 1},
	"ja_estava_dentro": {"outcome": 2, "flags": {"said_come": true}},
	"achado": {"hide": false},
	"rodada_2": {"flags": {"round": 2}},
	"rodada_3": {"flags": {"round": 3}},
}
const RING_CORNERS: Array[Vector3] = [Vector3(-3.6, 0, -3.6), Vector3(3.6, 0, -3.6), Vector3(3.6, 0, 3.6), Vector3(-3.6, 0, 3.6)]


func play() -> void:
	if plan.get("flags", {}).get("round", 1) == 1:
		await _first_round()
		await _changing_house()
	# As rodadas 2 e 3 entram aqui.


func _first_round() -> void:
	var hides: bool = plan.get("hide", true)
	if plan.has("outcome"):
		game.memory.outcome = (int(plan.outcome) + 2) % 3
	await until(func() -> bool: return game.step == "esconder", 5.0, "a rodada começou")
	await secs(0.2)
	if plan.get("watch_doll", false):
		await route(Vector3(-3.6, 0, 3.6))
		await aim(game.doll.global_position)
		await shot("do_outro_lado")
		await secs(0.3)
		game.player.rotation.y += PI
		await secs(1.0)
		check(not game.doll.visible, "o boneco some quando ninguém olha")
	if hides:
		var spot: Marker3D = game.hideouts.get_node("GuestWardrobeSpot")
		await route(spot.get_node("Front").global_position)
		await aim(spot.global_position)
		await tap(KEY_E)
		await secs(0.3)
		check(game.player.is_hidden, "escondeu-se")
	var time := 0.0
	var seen := false
	while game.step != "mudar" and time < 70.0:
		await secs(0.5)
		time += 0.5
		if game.step == "escuro" and hides and time > 26.0 and not seen:
			await tap(KEY_E)
			check(game.player.is_hidden, "não sai do esconderijo antes da hora")
		if game.doll.visible and game.step == "escuro" and not seen:
			seen = true
			await shot("no_escuro")
	check(game.flags.swapped == not hides, "troca de papéis só para quem é achado")
	check(game.flags.outcome == (int(plan.get("outcome", game.flags.outcome)) if hides else -1), "desfecho pedido")
	check(game.flags.hideouts == (["GuestWardrobeSpot"] if hides else []), "esconderijo guardado")
	check(seen == (game.flags.outcome == 1), "ela só fica na frente no desfecho 1")


func _changing_house() -> void:
	if game.player.is_hidden:
		await tap(KEY_E)
		await secs(0.3)
	await route(Vector3(-4.9, 0, 2.2))
	await walk(Vector3(-3.6, 0, 2.2))
	await secs(1.0)
	check(game.house.changed, "a casa mudou")
	await check_light("corredor")
	await shot("corredor")
	var corner := 0
	while game.step == "labirinto" and corner < 14:
		if not await walk(RING_CORNERS[corner % 4], 0.3):
			check(false, "preso no corredor")
			return
		await aim(RING_CORNERS[(corner + 1) % 4] + Vector3.UP)
		await secs(0.3)
		await shot("quina%d" % game.house.corridors)
		corner += 1
	check(game.house.corridors == 8, "as portas abrem no oitavo corredor")
	check(game.doll._arm_left.visible == game.flags.swapped, "o braço só fica para quem se escondeu")
	await check_light("volta")
	await aim(Vector3(game.player.global_position.x * 0.3, 1.2, game.player.global_position.z))
	await shot("volta")
