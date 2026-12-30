class_name HouseAmbience
extends Node
## A casa viva: vento, relógio, geladeira e madeira, cada um no seu lugar;
## as vozes da madrugada, do outro lado do muro (NightSounds);
## o som dos passos do jogador conforme o chão; e o eco de cada cômodo.
##
## Ela se cala antes da tensão, e o silêncio é o aviso: escondido, com a casa que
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
## A madrugada: [volume, tamanho].
const VOICES := {
	"mole_cricket": [-24.0, 4.0],
	"night_bird": [-29.0, 12.0],
	"owl": [-26.0, 12.0],
	"train": [-19.0, 30.0],
}
## Quanto as vozes de longe crescem para quem sai no jardim.
const OUTDOORS_DB := 5.0
## Os cedros atrás do muro, em metros, como em tools/blender/yard.py; e a linha do trem.
const TREES: Array[Vector3] = [Vector3(0.9, 3.0, 17.0), Vector3(12.0, 3.3, 16.6), Vector3(-10.5, 3.4, 14.5), Vector3(23.3, 3.5, 14.6)]
const TRACKS := Vector3(-30.0, 2.0, -28.0)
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
var _until_mole := randf_range(5.0, 12.0)
var _until_far := randf_range(12.0, 24.0)
var _mole := AudioStreamPlayer3D.new()
var _far := AudioStreamPlayer3D.new()
var _last_far := ""
var _outdoors := 0.0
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
	for source: AudioStreamPlayer3D in [_mole, _far]:
		source.bus = Game.WORLD_BUS
		add_child(source)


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
		_follow_night(0.0, is_paused)
		return
	var wanted := wanted_level()
	# Some depressa e volta devagar.
	level = move_toward(level, wanted, delta * (0.7 if wanted < level else 0.12))
	for i in _loops.size():
		_loops[i].volume_db = LOOPS[i][2] + linear_to_db(maxf(level, 0.001))
	_follow_floor(delta)
	if level > 0.9:
		_sing(delta)
	_follow_night(delta, false)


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


## Um estalo ou uma voz de vez em quando, nunca em ritmo.
func _sing(delta: float) -> void:
	_until_settle -= delta
	_until_mole -= delta
	_until_far -= delta
	if _until_settle <= 0.0:
		_until_settle = randf_range(16.0, 55.0)
		# Do forro, a alguns metros: passo e batida vêm de baixo.
		var away := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(3.0, 6.0)
		var at := game.player.global_position + away
		var house := game.house.bounds
		game.play_at(HouseSounds.settle(), Vector3(clampf(at.x, house.position.x, house.end.x), 2.4, clampf(at.z, house.position.y, house.end.y)), SETTLE_DB, 3.0)
	if _until_mole <= 0.0:
		_until_mole = randf_range(14.0, 34.0)
		# Com gente no jardim, ela se cala.
		if _floor != StepSounds.Floor.EARTH:
			var yard := game.house.garden.grow(-0.3)
			_call(_mole, "mole_cricket", Vector3(randf_range(yard.position.x, yard.end.x), -0.4, randf_range(yard.position.y, yard.end.y)))
	if _until_far <= 0.0:
		_until_far = randf_range(22.0, 60.0)
		# O trem é raro, e nenhuma voz sai duas vezes seguidas.
		var choices := ["night_bird", "night_bird", "owl", "owl", "train"].filter(func(voice: String) -> bool: return voice != _last_far)
		_last_far = choices.pick_random()
		_call(_far, _last_far, TRACKS if _last_far == "train" else TREES.pick_random())


func _call(source: AudioStreamPlayer3D, voice: String, at: Vector3) -> void:
	source.stream = Callable(NightSounds, voice).call()
	source.unit_size = VOICES[voice][1]
	source.set_meta("volume", VOICES[voice][0])
	source.global_position = at
	source.play()


## As vozes de fora seguem a casa: somem antes da tensão, e no jardim se ouvem melhor.
func _follow_night(delta: float, is_paused: bool) -> void:
	_outdoors = move_toward(_outdoors, 1.0 if _floor == StepSounds.Floor.EARTH else 0.0, delta)
	for source: AudioStreamPlayer3D in [_mole, _far]:
		source.stream_paused = is_paused
		if is_paused or not source.playing:
			continue
		if level <= 0.0 or (source == _mole and _outdoors >= 1.0):
			source.stop()
			continue
		var near := 1.0 - _outdoors if source == _mole else 1.0
		source.volume_db = source.get_meta("volume") + linear_to_db(maxf(level * near, 0.001)) + (OUTDOORS_DB * _outdoors if source == _far else 0.0)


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
			jobs.append([StepSounds.step.bind(ground, is_hers), 1])
	for loop: Array in LOOPS:
		jobs.append([Callable(HouseSounds, loop[0]), 1])
	jobs.append_array([
		[Sfx.knock, 5], [HouseSounds.settle, 6], [NightSounds.mole_cricket, 5], [NightSounds.night_bird, 5], [NightSounds.owl, 5], [NightSounds.train, 1], [Sfx.key_click, 6], [Sfx.stab, 5], [Sfx.rice, 4],
		[RitualSfx.pour, 1], [RitualSfx.rustle.bind(0.6), 4], [RitualSfx.rustle.bind(1.2), 4], [RitualSfx.snip, 3], [RitualSfx.pierce, 5], [RitualSfx.thread.bind(2.2), 3],
		[DiarySound.paper, 5], [DiarySound.lamp_switch, 2],
		[LaughSounds.together, 1], [LaughSounds.behind_door, 1], [LaughSounds.held, 1],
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
