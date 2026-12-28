extends Round
## Primeira rodada: três desfechos para quem se esconde, que mudam a cada partida, e
## a troca de papéis para quem não se esconde.


func play() -> void:
	# Do outro lado do jardim. Some quando o jogador desvia o olhar.
	game.doll.appear(Vector3(3.62, 0.0, -1.2), 1.0)
	_forget_when_unseen()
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


func _forget_when_unseen() -> void:
	var doll := game.doll
	while doll.visible and not doll.is_seen():
		await game.next_frame()
	await game.wait(0.4)
	while doll.visible and doll.is_seen():
		await game.next_frame()
	doll.vanish()


## Ela passa direto. O susto que não vem.
func _passes_by() -> void:
	var front := game.hideout_front()
	await game.walk_sound(front + Vector3(4.0, 0, 3.0), front, 8)
	await game.wait(1.0)
	await game.walk_sound(front, front + Vector3(-4.0, 0, -4.0), 9)
	await game.wait(7.0)


## Ela para na frente e fica. Vai embora sem fazer barulho.
func _stays() -> void:
	var front := game.hideout_front()
	await game.walk_sound(front + Vector3(4.0, 0, 3.0), front, 8)
	game.doll.appear(front, 1.25)
	await game.wait(11.0)
	await game.blackout(0.3)
	game.doll.vanish()
	game.set_mood(Game.Mood.DARK)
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


## Quem não se esconde é achado. Os passos chegam, a luz falha, e no chão
## ficam pegadas molhadas que param nos pés de quem joga. Ela não aparece.
## Pública por causa de tools/photo.gd.
func finds_you() -> void:
	var player := game.player
	game.flags.swapped = true
	var from := clearest_direction(player.global_basis.z)
	for i in 9:
		game.footstep(player.global_position + from * lerpf(5.0, 0.9, i / 8.0) + Vector3.UP * 0.1)
		await game.wait(0.62)
	await game.wait(1.6)
	player.can_walk = false
	player.can_look = false
	await game.blackout(0.3)
	# No escuro, a cabeça vira para o lado de onde os passos vieram.
	from = clearest_direction(from)
	player.rotation.y = atan2(-from.x, -from.z)
	player.camera.rotation.x = -0.62
	game.house.put_wet_steps(player.global_position, from, clear_distance(from))
	await game.wait(0.5)
	game.set_mood(Game.Mood.DARK)
	game.phone.visible = true
	await game.wait(1.8)
	player.can_look = true
	game.say("achei você.")
	await game.wait(2.8)
	game.say("agora é a minha vez de me esconder.")
	await game.wait(3.8)
	game.say("")
	player.can_walk = true
