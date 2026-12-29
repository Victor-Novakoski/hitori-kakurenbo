class_name HouseAmbience
extends Node
## A casa viva: vento, relógio, geladeira, madeira e um grilo, cada um no seu lugar;
## o som dos passos do jogador conforme o chão; e o eco de cada cômodo.
##
## Ela se cala antes da tensão, e o silêncio é o aviso: escondido, no corredor que
## muda, com o boneco por perto, no apagão ou quando o capítulo baixa o zumbido
## (game.drone). Depois do capítulo 3 não volta mais.

const LAST_CHAPTER := 3
## [som em HouseSounds, [lugar, desvio], volume, tamanho].
const LOOPS := [
	["wind", ["garden", Vector3(0.0, 3.0, 0.0)], -40.0, 6.0],
	["clock", ["wall_clock", Vector3(0.6, 1.7, 0.285)], -23.0, 2.5],
	["fridge", ["fridge", Vector3(0.0, 0.4, 0.0)], -23.0, 2.0],
]
const SETTLE_DB := -25.0
const CRICKET_DB := -32.0
## Volume no escuro das rodadas: só o vento e as máquinas, bem ao fundo.
const DARK_LEVEL := 0.25
## A casa se cala com o boneco a esta distância.
const DOLL_NEAR := 6.0
## O eco de cada chão: [tamanho, abafado, quanto se ouve].
const ECHO := {
	StepSounds.Floor.TATAMI: [0.2, 0.9, 0.03],
	StepSounds.Floor.WOOD: [0.4, 0.6, 0.08],
	StepSounds.Floor.TILE: [0.35, 0.2, 0.17],
	StepSounds.Floor.EARTH: [0.2, 1.0, 0.0],
}
const MAZE_ECHO := [0.6, 0.45, 0.14]

var game: Game
## De 0 (calada) a 1.
var level := 0.0

var _loops: Array[AudioStreamPlayer3D] = []
var _making := -1
var _is_closing := false
var _until_settle := randf_range(12.0, 25.0)
var _until_cricket := randf_range(5.0, 12.0)
var _step := AudioStreamRandomizer.new()
var _floor := -1
var _reverb: AudioEffectReverb


func _ready() -> void:
	# Ler uma folha para o jogo, mas não o ambiente. Ver _process().
	process_mode = PROCESS_MODE_ALWAYS
	Sfx.is_warming = true
	_making = WorkerThreadPool.add_task(_warm, false, "sons")
	_step.add_stream(0, StepSounds.step(game.house.floor_at(game.player.global_position)))
	_step.random_volume_offset_db = 1.5
	var steps: AudioStreamPlayer = game.player.get_node("Steps")
	steps.stream = _step
	steps.bus = Game.WORLD_BUS
	game.player.stepped.connect(_next_step)
	_reverb = _find_reverb()


func _exit_tree() -> void:
	# Sair no meio espera só o som que está sendo feito.
	_is_closing = true
	_finish_warming()


func _process(delta: float) -> void:
	if _making != -1 and WorkerThreadPool.is_task_completed(_making):
		_finish_warming()
		_start_loops()
	var is_paused := get_tree().paused and game.drone.process_mode != PROCESS_MODE_ALWAYS
	for source in _loops:
		source.stream_paused = is_paused or level <= 0.0
	if get_tree().paused:
		return
	var wanted := wanted_level()
	# Some depressa e volta devagar.
	level = move_toward(level, wanted, delta * (0.7 if wanted < level else 0.12))
	for i in _loops.size():
		_loops[i].volume_db = LOOPS[i][2] + linear_to_db(maxf(level, 0.001))
	_follow_floor(delta)
	if level > 0.9:
		_sing(delta)


func _finish_warming() -> void:
	if _making == -1:
		return
	WorkerThreadPool.wait_for_task_completion(_making)
	_making = -1
	Sfx.is_warming = false


## Quanto da casa se deve ouvir agora.
func wanted_level() -> float:
	var player := game.player
	if game.chapter > LAST_CHAPTER or game.ended or game.house.changed or game.room_light <= 0.0:
		return 0.0
	if game.must_stay_hidden or game.echo_steps or player.eye_height != Player.EYE_HEIGHT or (player.is_hidden and not game.seated):
		return 0.0
	if game.doll.visible and game.doll.global_position.distance_to(player.global_position) < DOLL_NEAR:
		return 0.0
	# O respiro entre as rodadas é o único momento em que o zumbido baixa por calma.
	if not game.find_spot("respiro").is_empty():
		return 1.0
	var wanted := DARK_LEVEL if game.mood == Game.Mood.DARK else 0.5 if game.seated or game.busy else 1.0
	if game.drone.playing:
		wanted *= clampf(inverse_lerp(-50.0, -24.0, game.drone.volume_db), 0.0, 1.0)
	return wanted


## Um estalo ou um grilo de vez em quando, nunca em ritmo.
func _sing(delta: float) -> void:
	_until_settle -= delta
	_until_cricket -= delta
	if _until_settle <= 0.0:
		_until_settle = randf_range(16.0, 55.0)
		# Do forro, a alguns metros: passo e batida vêm de baixo.
		var away := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(3.0, 6.0)
		var at := game.player.global_position + away
		var house := game.house.bounds
		game.play_at(HouseSounds.settle(), Vector3(clampf(at.x, house.position.x, house.end.x), 2.4, clampf(at.z, house.position.y, house.end.y)), SETTLE_DB, 3.0)
	if _until_cricket <= 0.0:
		_until_cricket = randf_range(7.0, 30.0)
		# Com gente no jardim, ele se cala.
		if _floor != StepSounds.Floor.EARTH:
			var yard := game.house.garden.grow(-0.3)
			game.play_at(HouseSounds.cricket(), Vector3(randf_range(yard.position.x, yard.end.x), 0.1, randf_range(yard.position.y, yard.end.y)), CRICKET_DB, 4.0)


## Trocar o sorteio, e não o som do Player, não corta o passo que está tocando.
func _next_step() -> void:
	_step.set_stream(0, StepSounds.step(game.house.floor_at(game.player.global_position)))


func _follow_floor(delta: float) -> void:
	var here := game.house.floor_at(game.player.global_position)
	if here != _floor:
		_floor = here
		_next_step()
	var echo: Array = MAZE_ECHO if game.house.changed else ECHO[here]
	var step := 1.0 - exp(-3.0 * delta)
	_reverb.room_size = lerpf(_reverb.room_size, echo[0], step)
	_reverb.damping = lerpf(_reverb.damping, echo[1], step)
	_reverb.wet = lerpf(_reverb.wet, echo[2], step)


## Depois do abafado do esconderijo, no canal dos sons da casa.
func _find_reverb() -> AudioEffectReverb:
	var bus := AudioServer.get_bus_index(Game.WORLD_BUS)
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) is AudioEffectReverb:
			return AudioServer.get_bus_effect(bus, i)
	var reverb := AudioEffectReverb.new()
	reverb.spread = 0.6
	reverb.hipass = 0.2
	reverb.predelay_feedback = 0.1
	reverb.wet = 0.0
	AudioServer.add_bus_effect(bus, reverb)
	return reverb


func _start_loops() -> void:
	for loop: Array in LOOPS:
		var source := AudioStreamPlayer3D.new()
		source.stream = Callable(HouseSounds, loop[0]).call()
		source.volume_db = -60.0
		source.unit_size = loop[3]
		source.bus = Game.WORLD_BUS
		add_child(source)
		source.global_position = game.house.at(loop[1][0], loop[1][1])
		source.play()
		_loops.append(source)


## Gera tudo o que o jogo vai pedir, fora da linha principal: na abertura ninguém
## espera, e no meio da cena nada engasga. Som que ficou de fora sai na hora.
func _warm() -> void:
	const NIGHT := preload("res://scripts/sound/night_2007.gd")
	var jobs: Array[Array] = []
	for ground: StepSounds.Floor in StepSounds.Floor.values():
		for is_hers: bool in [false, true]:
			jobs.append([StepSounds.step.bind(ground, is_hers), StepSounds.VERSIONS])
	for loop: Array in LOOPS:
		jobs.append([Callable(HouseSounds, loop[0]), 1])
	jobs.append_array([
		[Sfx.knock, 5], [HouseSounds.settle, 6], [HouseSounds.cricket, 4], [Sfx.key_click, 6], [Sfx.stab, 5], [Sfx.rice, 4],
		[RitualSfx.pour, 1], [RitualSfx.rustle.bind(0.6), 4], [RitualSfx.rustle.bind(1.2), 4], [RitualSfx.snip, 3], [RitualSfx.pierce, 5], [RitualSfx.thread.bind(2.2), 3],
		[DiarySound.paper, 5], [DiarySound.lamp_switch, 2],
		[RoundSounds.creak, 4], [RoundSounds.gulp, 4], [RoundSounds.splash, 4], [RoundSounds.glass, 3], [RoundSounds.heart, 1], [RoundSounds.beside_you, 1],
		[NIGHT.clock, 1], [NIGHT.frogs, 2], [NIGHT.small_shoe, 5], [NIGHT.cloth, 4], [NIGHT.thread, 4], [NIGHT.water, 3],
		[NIGHT.sliding_door.bind(1.4, false), 1], [NIGHT.sliding_door.bind(3.2, true), 1], [NIGHT.ringback, 1],
		# Sons do capítulo 2 ao fim, na ordem em que o jogo chega a eles.
		[Sfx.sting, 1], [NIGHT.fridge, 1], [RitualSfx.rustle.bind(0.7), 4], [RitualSfx.rustle.bind(2.6), 4],
		[DollEyesSound.cloth_step, 4], [DollEyesSound.drip, 4], [DollEyesSound.crickets, 1], [DollEyesSound.wood_creak, 4],
		[DollEyesSound.sliding_door, 1], [DollEyesSound.sewing_machine, 1], [DollEyesSound.cicadas, 1], [DollEyesSound.rain, 1],
		[DollEyesSound.cup_break, 1], [DollEyesSound.tape, 3], [DollEyesSound.wind, 1], [DollEyesSound.altar_bell, 1],
		[EndingSounds.chime, 1], [EndingSounds.finger, 4], [EndingSounds.grab, 1], [EndingSounds.rice_pop, 5],
		[EndingSounds.fire, 1], [EndingSounds.birds, 1], [EndingSounds.underwater, 1],
		[NIGHT.sliding_door.bind(1.0, false), 1], [NIGHT.sliding_door.bind(0.5, true), 1],
		[NIGHT.sliding_door.bind(1.6, true), 1], [NIGHT.sliding_door.bind(1.4, true), 1],
		[NIGHT.sliding_door.bind(1.2, false), 1], [NIGHT.sliding_door.bind(1.0, true), 1], [DiarySound.paper.bind(0.45), 5],
		# A linha da costura: cada puxada dura de 1,6 a 2 segundos, e a volta menos.
		[RitualSfx.thread.bind(0.5), 3], [RitualSfx.thread.bind(1.5), 3], [RitualSfx.thread.bind(1.6), 3],
		[RitualSfx.thread.bind(1.7), 3], [RitualSfx.thread.bind(1.8), 3], [RitualSfx.thread.bind(1.9), 3],
		[RitualSfx.thread.bind(2.0), 3],
	])
	for job in jobs:
		for i: int in job[1]:
			if _is_closing:
				return
			(job[0] as Callable).call()
