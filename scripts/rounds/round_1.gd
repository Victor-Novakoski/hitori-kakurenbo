extends Round
## Primeira rodada: três desfechos para quem se esconde, que mudam a cada partida, e
## a troca de papéis para quem não se esconde.


func play() -> void:
	# Some quando o jogador desvia o olhar.
	game.doll.appear(_far_side(), 1.0)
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


## Na casa antiga, do outro lado do jardim. Na japonesa, na sala de visitas: é o que se vê
## no fim da sala de receber, para quem sai do computador.
func _far_side() -> Vector3:
	if game.house.rooms.is_empty():
		return game.house.at("door_kids", Vector3(-1.0, 0.0, -0.68))
	return game.house.at("guest_room")


## Ela vem do outro lado da casa até o lado do armário. Só o som.
func _comes(front: Vector3, side: Vector3) -> void:
	await game.walk_steps(game.house.steps_between(game.house.far_from(front), side, 8))


## Ela cruza as ripas e passa direto. O susto que não vem.
func _passes_by() -> void:
	var front := game.hideout_front()
	var sides := sides_of(front, game.hideout)
	await _comes(front, sides[0])
	await she_walks(sides[0], front, 0.62)
	# Para um instante, sem virar.
	await game.wait(1.6)
	await she_leaves(sides[1])
	await game.walk_steps(game.house.steps_between(sides[1], game.house.far_from(front), 7))
	await game.wait(7.0)


## Ela para na frente e fica. Vai embora sem fazer barulho.
func _stays() -> void:
	var front := game.hideout_front()
	var sides := sides_of(front, game.hideout)
	await _comes(front, sides[0])
	await she_stops_at(sides[0], front)
	await game.wait(9.0)
	await she_leaves(sides[1], false)
	await game.wait(4.0)


## Os passos param longe. As batidas vêm de dentro.
func _already_inside() -> void:
	var front := game.hideout_front()
	var far := game.house.far_from(front)
	var path := game.house.way(far, front)
	var halfway := ChangingHouse.along(path, ChangingHouse.length_of(path) * 0.5)
	await game.walk_steps(game.house.steps_between(far, halfway, 6))
	await game.wait(5.0)
	game.breath.stop()
	await game.wait(2.5)
	await game.knock(game.player.camera.global_position + game.player.global_basis.z * 0.35, 3, 0.7)
	await game.wait(5.0)
