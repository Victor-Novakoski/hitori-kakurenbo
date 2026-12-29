## O som da casa: a camada baixa existe, cala-se antes da tensão e volta depois; os
## passos seguem o chão. O que cada som é por dentro quem mede é tools/sound_report.gd.
extends "res://tools/play/bot.gd"

const BRANCHES := {"casa": {}}


func play() -> void:
	var house := game.ambience
	# Os sons são feitos em tempo real, e o teste corre: espera por eles sem pressa.
	var limit := Time.get_ticks_msec() + 20000
	while house._loops.is_empty() and Time.get_ticks_msec() < limit:
		await secs(0.5)
	check(house._loops.size() == HouseAmbience.LOOPS.size(), "os sons da casa ficaram prontos")
	check(not Sfx.is_warming, "o aquecimento acabou")
	for key: String in ["chime", "grab", "altar_bell", "sewing_machine"]:
		check(Sfx._versions.has(key), "o aquecimento deixou pronto: " + key)
	await _rises("com a casa parada")
	for source in house._loops:
		check(source.playing and source.bus == Game.WORLD_BUS, "toca no canal da casa: %s" % source.global_position)
	await _night()
	await _hushes()
	await _pauses()
	_floors()
	var bus := AudioServer.get_bus_index(Game.WORLD_BUS)
	var echoes := range(AudioServer.get_bus_effect_count(bus)).filter(func(i: int) -> bool: return AudioServer.get_bus_effect(bus, i) is AudioEffectReverb)
	check(AudioServer.get_bus_effect(bus, 0) is AudioEffectLowPassFilter and echoes.size() == 1, "um abafado e um eco no canal da casa")
	_versions()


## As vozes da madrugada tocam com a casa calma e param quando ela se cala.
func _night() -> void:
	var house := game.ambience
	for voice: String in HouseAmbience.VOICES:
		var source := house._mole if voice == "mole_cricket" else house._far
		house._call(source, voice, HouseAmbience.TREES[0])
		await secs(0.3)
		check(source.playing and source.bus == Game.WORLD_BUS, "a noite toca: " + voice)
		game.must_stay_hidden = true
		await _falls("no meio de " + voice)
		await secs(0.1)
		check(not source.playing, "a noite se cala antes da tensão: " + voice)
		game.must_stay_hidden = false
		await _rises("depois de " + voice)
	check(game.tv_sound.max_db <= Game.TV_CEILING, "a TV tem teto de perto")


## Cada motivo de silêncio, um por vez, e a volta.
func _hushes() -> void:
	var player := game.player
	game.doll.appear(player.global_position + Vector3(2.0, 0.0, -2.0), 1.0)
	await _falls("com o boneco por perto")
	game.doll.vanish()
	await _rises("sem o boneco")
	game.must_stay_hidden = true
	await _falls("na espera escondido")
	game.must_stay_hidden = false
	await _rises("depois da espera")
	game.house.changed = true
	await _falls("com a casa mudada")
	game.house.changed = false
	await _rises("com a casa de volta")
	game.drone.volume_db = -70.0
	game.drone.play()
	await _falls("com o zumbido calado pelo capítulo")
	game.add_spot("respiro", Vector3.ZERO, "", func() -> void: pass)
	await _rises("no respiro")
	game.remove_spot("respiro")
	game.drone.stop()
	game.drone.volume_db = -24.0
	await _rises("sem zumbido")
	game.set_mood(Game.Mood.DARK)
	await secs(3.0)
	check(is_equal_approx(game.ambience.level, HouseAmbience.DARK_LEVEL), "no escuro ela fica ao fundo: %.2f" % game.ambience.level)
	game.set_mood(Game.Mood.SAFE)
	await _rises("com a luz de volta")


## A pausa cala a casa; ler uma folha, não.
func _pauses() -> void:
	tree.paused = true
	await secs(0.2)
	check(game.ambience._loops.all(func(s: AudioStreamPlayer3D) -> bool: return s.stream_paused), "a pausa cala a casa")
	game.drone.process_mode = Node.PROCESS_MODE_ALWAYS
	await secs(0.2)
	check(not game.ambience._loops.any(func(s: AudioStreamPlayer3D) -> bool: return s.stream_paused), "a leitura não cala a casa")
	game.drone.process_mode = Node.PROCESS_MODE_INHERIT
	tree.paused = false


func _floors() -> void:
	const WHERE := {
		StepSounds.Floor.TATAMI: [["tv_room", Vector3(-0.4, 0, 0.3)], ["kids_room", Vector3(-0.3, 0, 0.2)], ["study", Vector3(-0.7, 0, 0.6)]],
		StepSounds.Floor.WOOD: [["door_kids", Vector3(-2.2, 0, -0.7)], ["kitchen", Vector3(-0.2, 0, -0.9)], ["store", Vector3(0.3, 0, 0.5)]],
		StepSounds.Floor.TILE: [["bath", Vector3(0.3, 0, -0.9)]],
		StepSounds.Floor.EARTH: [["garden", Vector3(0, 0, 1.0)]],
	}
	check(game.house.floor_at(game.house.at("laundry")) == StepSounds.Floor.WOOD, "o chão da lavanderia")
	for ground: StepSounds.Floor in WHERE:
		for spot: Array in WHERE[ground]:
			var at := game.house.at(spot[0], spot[1])
			check(game.house.floor_at(at) == ground, "o chão em %s" % at)
	var steps: AudioStreamPlayer = game.player.get_node("Steps")
	check(steps.stream is AudioStreamRandomizer and steps.bus == Game.WORLD_BUS, "os passos do jogador seguem o chão")


## Tocar o jogo inteiro não junta sons sem fim, e nenhum sai duas vezes seguidas.
func _versions() -> void:
	var before: AudioStream
	for i in 20:
		var now := Sfx.knock()
		check(now != before, "batida igual à anterior")
		before = now
	check(Sfx._versions.knock.size() <= 6, "batidas guardadas: %d" % Sfx._versions.knock.size())


func _falls(when: String) -> void:
	await until(func() -> bool: return game.ambience.level == 0.0, 2.0, "a casa se calar " + when)


func _rises(when: String) -> void:
	await until(func() -> bool: return game.ambience.level == 1.0, 10.0, "a casa voltar " + when)
