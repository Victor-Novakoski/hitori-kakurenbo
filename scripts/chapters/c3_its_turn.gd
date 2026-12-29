extends Chapter
## 3. A vez dele: três rodadas de esconde-esconde. Entre a primeira e a segunda,
## a casa muda. --flag=round:2 (ou 3) começa direto numa rodada.

const ROUNDS: Array[String] = [
	"res://scripts/rounds/round_1.gd",
	"res://scripts/rounds/round_2.gd",
	"res://scripts/rounds/round_3.gd",
]


func play() -> void:
	game.advance_clock_to(30.0)
	game.run_clock()
	var first := clampi(game.flags.round, 1, ROUNDS.size())
	if first > 1:
		_settle_first_round()
	for i in range(1, first - 1):
		var part := game.make_part(ROUNDS[i])
		part.settle()
		game.drop_part(part)
	for number in range(first, ROUNDS.size() + 1):
		game.flags.round = number
		# Quem fecha o jogo no meio volta nesta rodada, e não na primeira.
		if number > 1:
			game.save_checkpoint()
		if number > 1:
			await game.diary.rest(number - 1)
		await run_part(ROUNDS[number - 1])
		if number == 1:
			await _house_changes()
	game.stop_clock()


func fake_flags() -> Dictionary:
	return {"doll_name": "Momo", "stabs": 3}


func settle() -> void:
	_settle_first_round()
	for i in range(1, ROUNDS.size()):
		var part := game.make_part(ROUNDS[i])
		part.settle()
		game.drop_part(part)


## Como a primeira rodada termina: corredor sem fim, portas já abertas.
func _settle_first_round() -> void:
	if _is_new_house():
		game.player.place_at(game.house.at("veranda", Vector3.UP * 0.02), game.house.facing("veranda"))
	else:
		game.house.set_changed(true)
		game.house.open_doors()
		game.player.place_at(Vector3(-ChangingHouse.RING, 0.02, 0.0), PI)
	_after_change()


## A TV calada, a luz fria e o boneco sem o braço que ficou no caminho.
func _after_change() -> void:
	game.tv_sound.stop()
	game.drone.play()
	game.set_mood(Game.Mood.MAZE)
	if not game.flags.swapped:
		game.doll.lose_arm().free()


## O corredor sem fim é a planta da casa antiga. Na japonesa ele cairia dentro das
## paredes: até os cômodos que trocam ficarem prontos (parte 3.4 do plano), não há trecho.
func _is_new_house() -> bool:
	return not game.house.rooms.is_empty()


# --- A casa muda ------------------------------------------------------------

## Da varanda que chama até as portas abrirem de novo, no oitavo corredor.
func _house_changes() -> void:
	if _is_new_house():
		while game.player.is_hidden:
			await game.next_frame()
		await game.blackout(0.6)
		_after_change()
		return
	game.step = "mudar"
	# Só as batidas chamam.
	game.set_notes("")
	_call_to_ring()
	while game.player.is_hidden or not game.house.is_well_inside(game.player.global_position):
		await game.next_frame()
	# Dentro da varanda, a luz falha um instante. Quando volta, é outra casa.
	game.step = "labirinto"
	game.set_notes("")
	await game.blackout(0.2)
	game.house.corridor_entered.connect(on_corridor)
	game.house.set_changed(true)
	game.tv_sound.stop()
	game.drone.play()
	await game.wait(0.5)
	game.set_mood(Game.Mood.MAZE)
	while game.house.corridors < 8:
		await game.house.corridor_entered
	game.house.corridor_entered.disconnect(on_corridor)
	game.house.open_doors()


## Batidas na madeira da varanda, no ponto mais perto do jogador.
func _call_to_ring() -> void:
	await game.wait(2.5)
	while game.step == "mudar":
		var at := game.player.global_position
		var ring := ChangingHouse.RING
		if absf(at.x) > absf(at.z):
			at = Vector3(signf(at.x) * ring, 1.0, clampf(at.z, -ring, ring))
		else:
			at = Vector3(clampf(at.x, -ring, ring), 1.0, signf(at.z) * ring)
		await game.knock(at)
		await game.wait(5.0)


## O que espera em cada corredor. Pública por causa de tools/photo.gd.
func on_corridor(count: int) -> void:
	var house := game.house
	var side := house.next_side()
	match count:
		2:
			# Quem se escondeu fica quieta: sem passos atrás.
			game.echo_steps = not game.flags.swapped
		3:
			# Os sapatos vermelhos da entrada, um par atrás do outro, indo embora.
			var ahead := house.point_on(side, 1.0) - house.point_on(side, 0.0)
			for i in 7:
				house.put_model("shoes_child", house.point_on(side, -0.2 + i * 0.1), atan2(ahead.x, ahead.z) + randf_range(-0.12, 0.12))
		4:
			# Nome comprido: menos vezes e menor, para dar para ler.
			var your_name: String = game.flags.your_name
			var fit := clampf(6.0 / your_name.length(), 0.3, 1.0)
			for i in maxi(int(16 * fit), 7):
				house.write_on_wall(side, randf_range(-0.7, 0.7), 0.35 + 0.19 * (i % 7), your_name.to_lower(), int(randi_range(50, 110) * fit))
		5:
			game.echo_steps = false
			house.write_on_wall(side, 0.0, 0.9, "eu não me chamo %s" % game.flags.doll_name.to_lower(), 90)
			house.scatter_rice(side, 420)
		6 when not game.flags.swapped:
			# Parado no fundo do corredor.
			game.doll.appear(house.point_on(side, 0.72), 1.35)
			game.vanish_doll_when_near(2.7, true)
