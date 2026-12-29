extends Round
## Primeira rodada: três desfechos para quem se esconde, que mudam a cada partida, e
## a troca de papéis para quem não se esconde.


func play() -> void:
	# Do outro lado do jardim. Some quando o jogador desvia o olhar.
	game.doll.appear(Vector3(3.62, 0.0, -1.2), 1.0)
	forget_when_unseen()
	await count_down(12.0 if game.flags.said_come else 24.0)
	game.doll.vanish()
	game.set_mood(Game.Mood.DARK)
	game.tv_sound.volume_db = -40.0
	await game.wait(3.0)
	if game.player.is_hidden:
		var outcome := (int(game.memory.get("outcome", randi() % 3)) + 1) % 3
		game.memory.outcome = outcome
		game.flags.outcome = outcome
		await [_passes_by, _stays, _already_inside][outcome].call()
	else:
		await finds_you()
	release()
	game.tv_sound.volume_db = -12.0
	game.set_mood(Game.Mood.RITUAL)


## Ela cruza as ripas e passa direto. O susto que não vem.
func _passes_by() -> void:
	var front := game.hideout_front()
	var sides := sides_of(front, game.hideout)
	await game.walk_sound(front + Vector3(4.0, 0, 3.0), sides[0], 8)
	await she_walks(sides[0], front, 0.62)
	# Para um instante, sem virar.
	await game.wait(1.6)
	await she_leaves(sides[1])
	await game.walk_sound(sides[1], front + Vector3(-4.0, 0, -4.0), 7)
	await game.wait(7.0)


## Ela para na frente e fica. Vai embora sem fazer barulho.
func _stays() -> void:
	var front := game.hideout_front()
	var sides := sides_of(front, game.hideout)
	await game.walk_sound(front + Vector3(4.0, 0, 3.0), sides[0], 8)
	await she_stops_at(sides[0], front)
	await game.wait(9.0)
	await she_leaves(sides[1], false)
	await game.wait(4.0)


## Os passos param longe. As batidas vêm de dentro.
func _already_inside() -> void:
	var front := game.hideout_front()
	await game.walk_sound(front + Vector3(5.0, 0, 5.0), front + Vector3(2.5, 0, 2.5), 6)
	await game.wait(5.0)
	game.breath.stop()
	await game.wait(2.5)
	await game.knock(game.player.camera.global_position + game.player.global_basis.z * 0.35, 3, 0.7)
	await game.wait(5.0)
