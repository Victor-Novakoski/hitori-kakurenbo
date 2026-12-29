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
			await run_part("res://scripts/rounds/lost_rooms.gd")
	game.stop_clock()


func fake_flags() -> Dictionary:
	return {"doll_name": "Momo", "stabs": 3}


func settle() -> void:
	_settle_first_round()
	for i in range(1, ROUNDS.size()):
		var part := game.make_part(ROUNDS[i])
		part.settle()
		game.drop_part(part)


## Como a primeira rodada termina: no banho, com a casa de volta, a TV calada, a luz fria e
## o boneco sem o braço que ficou no caminho.
func _settle_first_round() -> void:
	LostRooms.change_scroll(game)
	game.player.place_at(game.house.at("bath", Vector3.UP * 0.02), game.house.facing("bath", PI))
	game.tv_sound.stop()
	game.drone.play()
	game.set_mood(Game.Mood.MAZE)
	if not game.flags.swapped:
		game.doll.lose_arm().free()
