## Mede cada som do jogo sem ninguém ouvir. Gera os .wav numa pasta, imprime a
## tabela de equilíbrio e sai com erro se achar defeito: estalo no começo ou no fim,
## corte por excesso, emenda ruim em laço, ruído branco puro, som sempre igual, susto
## acima do teto ou ambiente alto demais. Som novo entra em _catalog().
## Uso: godot --headless --path . --script tools/sound_report.gd -- <pasta> [--images]
## --images desenha também os espectrogramas, com o ffmpeg que estiver instalado, e
## junta tudo em <pasta>/all.png. Medida não é ouvido: alguém precisa escutar.
extends SceneTree

const Night := preload("res://scripts/sound/night_2007.gd")
const WINDOW := 2048
## Nenhum susto passa disto, contando o volume com que toca.
const SCARE_PEAK_DB := -6.0
## Quanto o ambiente fica abaixo do passo do jogador, no mínimo.
const AMBIENT_MARGIN := 6.0

## O que cada som faz no jogo.
enum Use { STEP, HERS, HAND, LOOP, ALERT, SCARE, HOUSE, NIGHT }

var _sounds: Array[Dictionary] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0].begins_with("--"):
		printerr("falta a pasta: -- <pasta> [--images]")
		quit(2)
		return
	var folder := args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	_catalog()
	var defects := 0
	print("%-16s %6s %6s %6s %6s %7s %7s %11s %7s" % ["som", "seg", "pico", "médio", "volume", "no jogo", "centro", "faixa Hz", "ms"])
	for sound in _sounds:
		_measure(sound, folder)
	var step_level := _level_of("step_tatami")
	for sound in _sounds:
		if sound.use == Use.HOUSE and sound.heard > step_level - AMBIENT_MARGIN:
			sound.defects.append("ambiente alto demais perto do passo do jogador")
		if sound.use == Use.NIGHT and sound.heard > step_level:
			sound.defects.append("voz da noite mais alta que o passo do jogador")
		print("%-16s %6.2f %6.1f %6.1f %6.1f %7.1f %7.0f %5.0f-%-5.0f %7.1f" % [
			sound.name, sound.seconds, sound.peak, sound.average, sound.level, sound.heard,
			sound.center, sound.low, sound.high, sound.cost])
		for defect: String in sound.defects:
			defects += 1
			print("      DEFEITO: ", defect)
	_print_balance()
	if "--images" in args:
		_draw(folder)
	print("SEM DEFEITOS (%d sons)" % _sounds.size() if defects == 0 else "%d DEFEITOS" % defects)
	quit(mini(defects, 1))


## [param volume] é o volume com que o jogo toca o som; em 3D, já com a distância
## em que ele costuma ser ouvido (ver _far()).
func _add(name: String, use: Use, volume: float, make: Callable, varies := true) -> void:
	_sounds.append({"name": name, "use": use, "volume": volume, "make": make, "varies": varies, "defects": []})


## Volume de um som 3D ouvido a [param distance] metros.
func _far(volume: float, unit_size: float, distance: float) -> float:
	return minf(volume + linear_to_db(unit_size / distance), 3.0)


func _catalog() -> void:
	const FLOORS := {"tatami": StepSounds.Floor.TATAMI, "wood": StepSounds.Floor.WOOD, "tile": StepSounds.Floor.TILE, "earth": StepSounds.Floor.EARTH}
	for ground: String in FLOORS:
		_add("step_" + ground, Use.STEP, -13.0, StepSounds.step.bind(FLOORS[ground]))
	for ground: String in FLOORS:
		_add("hers_" + ground, Use.HERS, _far(0.0, 4.0, 3.0), StepSounds.step.bind(FLOORS[ground], true))
	_add("knock", Use.ALERT, _far(-4.0, 5.0, 4.0), Sfx.knock)
	_add("tv_static", Use.LOOP, minf(_far(-12.0, 5.0, 3.0), Game.TV_CEILING), Sfx.tv_static, false)
	# Ao lado dela, onde o som é mais forte.
	_add("tv_near", Use.LOOP, Game.TV_CEILING, Sfx.tv_static, false)
	_add("tv_radar_calm", Use.LOOP, Radar.CALM_VOLUME + Radar.NEAR_GAIN, Sfx.tv_static, false)
	_add("tv_radar_loud", Use.LOOP, Radar.LOUD_VOLUME + Radar.NEAR_GAIN, Sfx.tv_static, false)
	_add("drone", Use.LOOP, -24.0, Sfx.drone, false)
	_add("breath", Use.LOOP, -20.0, Sfx.breath, false)
	_add("rice", Use.ALERT, _far(-12.0, 1.0, 0.5), Sfx.rice)
	_add("ping", Use.ALERT, _far(0.0, 7.0, 6.0), Sfx.ping, false)
	_add("key_click", Use.HAND, -14.0, Sfx.key_click)
	_add("stab", Use.HAND, -3.0, Sfx.stab)
	_add("sting", Use.SCARE, -4.0, Sfx.sting, false)
	_add("beside_you", Use.SCARE, -4.0, RoundSounds.beside_you, false)
	_add("gulp", Use.HAND, -9.0, RoundSounds.gulp)
	_add("splash", Use.HAND, -3.0, RoundSounds.splash)
	_add("glass", Use.ALERT, _far(-4.0, 6.0, 5.0), RoundSounds.glass)
	_add("heart", Use.HAND, -3.0, RoundSounds.heart, false)
	_add("creak", Use.ALERT, _far(0.0, 4.0, 3.0), RoundSounds.creak)
	_add("pour", Use.HAND, -11.0, RitualSfx.pour, false)
	_add("rustle", Use.HAND, -12.0, RitualSfx.rustle)
	_add("snip", Use.HAND, -3.0, RitualSfx.snip)
	_add("pierce", Use.HAND, -8.0, RitualSfx.pierce)
	_add("thread", Use.HAND, -9.0, RitualSfx.thread)
	_add("paper", Use.HAND, -10.0, DiarySound.paper)
	_add("lamp_switch", Use.HAND, -6.0, DiarySound.lamp_switch, false)
	_add("settle", Use.HOUSE, _far(HouseAmbience.SETTLE_DB, 3.0, 4.0), HouseSounds.settle)
	for voice: String in HouseAmbience.VOICES:
		var how: Array = HouseAmbience.VOICES[voice]
		_add(voice, Use.NIGHT, _far(how[0], how[1], {"mole_cricket": 6.0, "train": 40.0}.get(voice, 16.0)), Callable(NightSounds, voice), voice != "train")
	for spot: Array in HouseAmbience.LOOPS:
		_add(spot[0], Use.HOUSE, _far(spot[2], spot[3], 2.0), Callable(HouseSounds, spot[0]), false)
	_add("2007_clock", Use.LOOP, _far(-10.0, 3.0, 2.0), Night.clock, false)
	_add("2007_fridge", Use.LOOP, _far(-10.0, 3.0, 2.0), Night.fridge, false)
	_add("2007_frogs", Use.LOOP, _far(-14.0, 5.0, 3.0), Night.frogs, false)
	_add("2007_shoe", Use.HERS, _far(-4.0, 4.0, 3.0), Night.small_shoe)
	_add("2007_cloth", Use.HAND, -8.0, Night.cloth)
	_add("2007_thread", Use.HAND, -8.0, Night.thread)
	_add("2007_water", Use.HAND, -6.0, Night.water)
	_add("2007_door", Use.HAND, _far(-4.0, 4.0, 2.0), Night.sliding_door.bind(1.4, false), false)
	_add("2007_door_shut", Use.HAND, _far(-2.0, 4.0, 2.0), Night.sliding_door.bind(3.2, true), false)
	_add("2007_ringback", Use.HAND, -6.0, Night.ringback, false)
	_add("chime", Use.ALERT, _far(0.0, 9.0, 6.0), EndingSounds.chime, false)
	_add("drip", Use.ALERT, _far(-6.0, 4.0, 3.0), EndingSounds.drip)
	_add("finger", Use.HAND, _far(-8.0, 2.0, 1.5), EndingSounds.finger)
	_add("grab", Use.SCARE, -1.0, EndingSounds.grab, false)
	_add("fire", Use.LOOP, _far(-5.0, 3.0, 2.0), EndingSounds.fire, false)
	_add("rice_pop", Use.HAND, _far(-8.0, 3.0, 2.0), EndingSounds.rice_pop)
	_add("birds", Use.LOOP, _far(-8.0, 9.0, 3.0), EndingSounds.birds, false)
	_add("underwater", Use.LOOP, -7.0, EndingSounds.underwater, false)
	_add("altar_bell", Use.ALERT, _far(-4.0, 7.0, 3.0), EndingSounds.altar_bell, false)
	_add("laugh_2007", Use.ALERT, -10.0, LaughSounds.together, false)
	_add("laugh_door", Use.ALERT, _far(-9.0, 4.0, 3.0), LaughSounds.behind_door, false)
	_add("laugh_held", Use.ALERT, _far(0.0, 6.0, 9.0), LaughSounds.held, false)
	_add("c5_step", Use.HAND, -17.0, DollEyesSound.cloth_step)
	_add("c5_machine", Use.LOOP, _far(3.0, 6.0, 4.0), DollEyesSound.sewing_machine, false)
	_add("c5_door", Use.ALERT, _far(0.0, 8.0, 5.0), DollEyesSound.sliding_door, false)
	_add("c5_bell", Use.ALERT, _far(2.0, 6.0, 5.0), DollEyesSound.altar_bell, false)
	_add("c5_cup", Use.ALERT, _far(0.0, 9.0, 3.0), DollEyesSound.cup_break, false)
	_add("c5_creak", Use.ALERT, _far(0.0, 6.0, 4.0), DollEyesSound.wood_creak)
	_add("c5_tape", Use.ALERT, _far(3.0, 6.0, 4.0), DollEyesSound.tape)
	_add("c5_drip", Use.ALERT, _far(-8.0, 4.0, 2.0), DollEyesSound.drip)
	_add("c5_crickets", Use.LOOP, -14.0, DollEyesSound.crickets, false)
	_add("c5_cicadas", Use.LOOP, -12.0, DollEyesSound.cicadas, false)
	_add("c5_rain", Use.LOOP, -11.0, DollEyesSound.rain, false)
	_add("c5_wind", Use.LOOP, -13.0, DollEyesSound.wind, false)


# --- Medidas ----------------------------------------------------------------

func _measure(sound: Dictionary, folder: String) -> void:
	var clock := Time.get_ticks_usec()
	var stream: AudioStreamWAV = sound.make.call()
	sound.cost = (Time.get_ticks_usec() - clock) / 1000.0
	stream.save_to_wav("%s/%s.wav" % [folder, sound.name])
	var samples := _read(stream)
	var rate := stream.mix_rate
	var peak := 0.0
	var power := 0.0
	var offset := 0.0
	for value in samples:
		peak = maxf(peak, absf(value))
		power += value * value
		offset += value
	sound.seconds = float(samples.size()) / rate
	sound.peak = linear_to_db(peak)
	sound.average = linear_to_db(sqrt(power / samples.size()))
	_measure_bands(sound, samples, rate)
	sound.heard = sound.level + sound.volume
	var defects: Array = sound.defects
	if absf(offset / samples.size()) > 0.005:
		defects.append("fora do centro: %.3f" % (offset / samples.size()))
	_check_edges(defects, samples, stream)
	if sound.flatness > 0.5:
		defects.append("ruído branco puro: %.2f" % sound.flatness)
	if sound.use == Use.SCARE and sound.peak + sound.volume > SCARE_PEAK_DB:
		defects.append("susto acima do teto: %.1f dB" % (sound.peak + sound.volume))
	if sound.varies:
		var versions := {}
		for i in 12:
			var version: AudioStreamWAV = sound.make.call()
			if not versions.has(hash(version.data)):
				versions[hash(version.data)] = true
				_check_edges(defects, _read(version), version)
		if versions.size() < 3:
			defects.append("só %d versões" % versions.size())


## O que pode dar errado em qualquer uma das versões: pontas e excesso.
func _check_edges(defects: Array, samples: PackedFloat32Array, stream: AudioStreamWAV) -> void:
	var peak := 0.0
	for value in samples:
		peak = maxf(peak, absf(value))
	if peak > 0.985:
		defects.append("corta por excesso")
	if stream.loop_mode != AudioStreamWAV.LOOP_DISABLED:
		_check_seam(defects, samples, stream.mix_rate)
		return
	if absf(samples[0]) > maxf(0.01, peak * 0.06):
		defects.append("estalo no começo: %.2f" % samples[0])
	if absf(samples[-1]) > 0.01 or _rms(samples, samples.size() - stream.mix_rate / 200, samples.size()) > 0.012:
		defects.append("corte seco no fim: %.3f" % samples[-1])


## A volta do laço não pode pular nem mudar de força de repente.
func _check_seam(defects: Array, samples: PackedFloat32Array, rate: int) -> void:
	var biggest := 0.0
	for i in range(1, samples.size()):
		biggest = maxf(biggest, absf(samples[i] - samples[i - 1]))
	if absf(samples[0] - samples[-1]) > biggest * 1.1:
		defects.append("emenda pula: %.3f, e o maior salto de dentro é %.3f" % [absf(samples[0] - samples[-1]), biggest])
	# Um som que já vai e vem por dentro pode ir e vir também na emenda.
	var window := rate / 10
	var last := maxf(_rms(samples, samples.size() - window, samples.size()), 0.003)
	var seam := absf(linear_to_db(last / maxf(_rms(samples, 0, window), 0.003)))
	var inside := 0.0
	for start in range(window, samples.size() - window, window):
		inside = maxf(inside, absf(linear_to_db(maxf(_rms(samples, start, start + window), 0.003) / maxf(_rms(samples, start - window, start), 0.003))))
	if seam > inside + 1.0:
		defects.append("a força muda %.1f dB na emenda, e por dentro no máximo %.1f" % [seam, inside])


## Volume com o peso do ouvido (curva A) no trecho mais forte, centro e faixa em que
## está 90% da energia, e quanto o espectro é plano (ruído branco dá perto de 1).
func _measure_bands(sound: Dictionary, samples: PackedFloat32Array, rate: int) -> void:
	var half := WINDOW / 2
	var total := PackedFloat64Array()
	total.resize(half)
	var loudest := 0.0
	var frames := 0
	for start in range(0, maxi(samples.size() - half, 1), WINDOW):
		var real := PackedFloat64Array()
		var imaginary := PackedFloat64Array()
		real.resize(WINDOW)
		imaginary.resize(WINDOW)
		for i in mini(WINDOW, samples.size() - start):
			real[i] = samples[start + i]
		_fourier(real, imaginary)
		var level := 0.0
		for i in range(1, half):
			var power := (real[i] * real[i] + imaginary[i] * imaginary[i]) * 2.0 / (float(WINDOW) * WINDOW)
			total[i] += power
			level += power * _ear(float(i) * rate / WINDOW)
		loudest = maxf(loudest, level)
		frames += 1
	sound.level = 10.0 * log(maxf(loudest, 1e-12)) / log(10.0)
	var sum := 0.0
	var weighted := 0.0
	var logs := 0.0
	# De oito em oito linhas, para um sorteio não parecer um vale.
	for i in range(8, half, 8):
		var band := 1e-15
		for j in 8:
			band += total[i + j]
		logs += log(band)
	for i in half:
		sum += total[i]
		weighted += total[i] * i * rate / WINDOW
	var count := half / 8 - 1
	sound.flatness = exp(logs / count) / (sum / count)
	sound.center = weighted / sum
	var running := 0.0
	sound.low = 0.0
	sound.high = 0.0
	for i in half:
		running += total[i]
		if running < sum * 0.05:
			sound.low = float(i) * rate / WINDOW
		if running < sum * 0.95:
			sound.high = float(i) * rate / WINDOW


## Curva A, em potência.
func _ear(hz: float) -> float:
	var f := hz * hz
	var gain := 1.2589 * (12194.0 * 12194.0 * f * f) / ((f + 424.36) * sqrt((f + 11599.29) * (f + 544496.41)) * (f + 148693636.0))
	return gain * gain


func _fourier(real: PackedFloat64Array, imaginary: PackedFloat64Array) -> void:
	var size := real.size()
	var j := 0
	for i in range(1, size):
		var bit := size >> 1
		while j & bit:
			j ^= bit
			bit >>= 1
		j ^= bit
		if i < j:
			var swap := real[i]
			real[i] = real[j]
			real[j] = swap
	var length := 2
	while length <= size:
		var half := length >> 1
		var turn_real := cos(TAU / length)
		var turn_imaginary := -sin(TAU / length)
		var w_real := 1.0
		var w_imaginary := 0.0
		for k in half:
			for i in range(k, size, length):
				var a := i + half
				var b_real := real[a] * w_real - imaginary[a] * w_imaginary
				var b_imaginary := real[a] * w_imaginary + imaginary[a] * w_real
				real[a] = real[i] - b_real
				imaginary[a] = imaginary[i] - b_imaginary
				real[i] += b_real
				imaginary[i] += b_imaginary
			var next := w_real * turn_real - w_imaginary * turn_imaginary
			w_imaginary = w_real * turn_imaginary + w_imaginary * turn_real
			w_real = next
		length <<= 1


func _read(stream: AudioStreamWAV) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(stream.data.size() / 2)
	for i in samples.size():
		samples[i] = stream.data.decode_s16(i * 2) / 32767.0
	return samples


func _rms(samples: PackedFloat32Array, from: int, to: int) -> float:
	var power := 0.0
	for i in range(from, to):
		power += samples[i] * samples[i]
	return sqrt(power / (to - from))


func _level_of(name: String) -> float:
	for sound in _sounds:
		if sound.name == name:
			return sound.heard
	return 0.0


## Do mais forte ao mais fraco, como chegam ao jogador.
func _print_balance() -> void:
	var order := _sounds.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.heard > b.heard)
	var step_level := _level_of("step_tatami")
	print("\nEquilíbrio, em dB acima (+) ou abaixo (-) do passo do jogador no tatame:")
	for sound: Dictionary in order:
		print("%+6.1f  %-16s %s" % [sound.heard - step_level, sound.name, Use.keys()[sound.use].to_lower()])


func _draw(folder: String) -> void:
	var inputs := PackedStringArray()
	var labels := PackedStringArray()
	for i in _sounds.size():
		var name: String = _sounds[i].name
		var output := []
		var filter := "showspectrumpic=s=300x160:legend=0:scale=log:fscale=log:drange=80,pad=310:180:5:18"
		var code := OS.execute("ffmpeg", ["-y", "-v", "error", "-i", "%s/%s.wav" % [folder, name], "-lavfi", filter, "%s/%02d.png" % [folder, i]], output, true)
		if code != 0:
			print("sem espectrogramas: ", output)
			return
		inputs.append(name)
		labels.append("%d %s" % [i, name])
	OS.execute("ffmpeg", ["-y", "-v", "error", "-i", folder + "/%02d.png", "-vf", "tile=6x%d" % ceili(_sounds.size() / 6.0), "-frames:v", "1", "-update", "1", folder + "/all.png"])
	print("\nEspectrogramas em %s/all.png, da esquerda para a direita, com os graves embaixo:\n%s" % [folder, ", ".join(labels)])
