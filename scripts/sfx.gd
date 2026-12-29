class_name Sfx
## Sons do jogo, gerados por código, menos os passos (ver StepSounds), e as peças de
## que todos são feitos: golpe com corpo e cauda (strike), sopro filtrado (hiss,
## brush), grãos (grains), gota (drop) e acabamento (finish, loop). Nada começa nem
## termina de repente.
##
## Cada som tem algumas versões, guardadas em one_of(): ele não se repete igual, e
## tocar de novo não custa nada. HouseAmbience.warm() as gera com o jogo aberto.
## Quem mede tudo é tools/sound_report.gd; som novo entra lá.

const RATE := 22050
## Um susto nunca passa disto, em nenhum ponto.
const SCARE_CEILING := 0.7

## Ligado enquanto HouseAmbience gera os sons por fora: nesse meio tempo, a linha
## principal repete uma versão pronta em vez de parar para fazer outra.
static var is_warming := false

static var _versions := {}
static var _lock := Mutex.new()
## Sorteio só dos sons, para não mexer no do jogo. Várias linhas de execução usam:
## só por _roll() e _fork().
static var _dice := RandomNumberGenerator.new()


# --- Os sons ----------------------------------------------------------------

## Chuvisco da TV. Liso de propósito: quem pulsa é o radar, não a gravação.
static func tv_static() -> AudioStreamWAV:
	return one_of("tv_static", 1, func() -> AudioStreamWAV:
		var samples := _buffer(3.3)
		hiss(samples, 0.0, 3.3, 260.0, 2700.0, 1.0, 0.0, 0.0)
		grains(samples, 0.0, 3.2, 60, 1800.0, 5000.0, 900.0, 0.4)
		samples = seamless(samples, 0.3)
		# O transformador do aparelho, por baixo.
		for i in samples.size():
			var t := float(i) / RATE
			samples[i] += 0.05 * sin(TAU * 120.0 * t) + 0.025 * sin(TAU * 360.0 * t)
		return loop(samples, 0.46))


## Passo dela na madeira: descalço, pesado e molhado. Ver StepSounds.
static func footstep() -> AudioStreamWAV:
	return StepSounds.step(StepSounds.Floor.WOOD, true)


## Nó do dedo na madeira de uma porta oca.
static func knock() -> AudioStreamWAV:
	return one_of("knock", 5, func() -> AudioStreamWAV:
		var samples := _buffer(0.42)
		var size := vary(1.0, 0.05)
		strike(samples, 0.0, [[96.0, 26.0, 0.35], [188.0, 30.0, 0.8], [296.0, 36.0, 0.55], [437.0, 48.0, 0.45], [728.0, 75.0, 0.25], [1180.0, 120.0, 0.16]], size)
		hiss(samples, 0.0, 0.05, 700.0, 4200.0, 0.55, 0.0008, 130.0)
		# A folha da porta ainda treme no trilho.
		hiss(samples, 0.03, 0.16, 180.0, 900.0, 0.07, 0.01, 26.0)
		return finish(samples, vary(0.84, 0.08), 0.0006))


## Grãos caindo no tatame: um punhado, e uns poucos que ainda rolam.
static func rice() -> AudioStreamWAV:
	return one_of("rice", 4, func() -> AudioStreamWAV:
		var samples := _buffer(1.3)
		for grain in 17:
			var at := 0.02 + 0.8 * pow(_roll(0.0, 1.0), 1.4)
			var pitch := _roll(2100.0, 4300.0)
			var loudness := _roll(0.3, 1.0)
			# Cada grão quica: mais baixo e mais junto a cada vez.
			for bounce in 3:
				strike(samples, at, [[pitch, 480.0, loudness], [pitch * 0.43, 300.0, loudness * 0.4]])
				at += vary(0.055, 0.3) / (bounce + 1)
				loudness *= 0.36
		hiss(samples, 0.0, 0.7, 1200.0, 5000.0, 0.03, 0.05, 5.0)
		return finish(samples, 0.36))


## Respiração de quem joga, dentro do armário. Duas, e nenhuma igual à outra.
static func breath() -> AudioStreamWAV:
	return one_of("breath", 1, func() -> AudioStreamWAV:
		var samples := _buffer(7.4)
		for i in 2:
			var at := 0.15 + 3.6 * i
			brush(samples, at, vary(1.35, 0.08), 700.0, 2600.0, 0.8, 0.62)
			brush(samples, at + 1.6, vary(1.7, 0.08), 260.0, 1300.0, 1.0, 0.3)
		return loop(samples, 0.24))


## Acorde áspero e curto.
static func sting() -> AudioStreamWAV:
	return one_of("sting", 1, func() -> AudioStreamWAV:
		var samples := _buffer(1.9)
		strike(samples, 0.0, [[233.0, 2.6, 0.5], [247.0, 2.7, 0.5], [698.0, 3.4, 0.3], [741.0, 3.6, 0.3], [1109.0, 5.0, 0.16], [58.0, 5.0, 0.8]])
		hiss(samples, 0.0, 0.4, 200.0, 3000.0, 0.7, 0.004, 14.0)
		return finish(samples, 0.55, 0.004, 0.25))


## Zumbido da casa: dois graves quase iguais que batem devagar, com harmônicos para
## não sumir em caixa de som pequena. As frequências fecham em 8 s, sem emenda.
static func drone() -> AudioStreamWAV:
	return one_of("drone", 1, func() -> AudioStreamWAV:
		const LOW_RATE := 5512
		var samples := PackedFloat32Array()
		samples.resize(LOW_RATE * 8)
		for i in samples.size():
			var t := float(i) / LOW_RATE
			var swell := 0.75 + 0.25 * sin(TAU * 0.125 * t)
			samples[i] = sin(TAU * 41.0 * t) + sin(TAU * 43.5 * t) + 0.5 * sin(TAU * 87.0 * t) \
				+ swell * (0.34 * sin(TAU * 130.5 * t) + 0.2 * sin(TAU * 174.25 * t)) + (1.0 - swell) * 0.2 * sin(TAU * 217.5 * t)
		return loop(samples, 0.62, LOW_RATE))


static func key_click() -> AudioStreamWAV:
	return one_of("key_click", 6, func() -> AudioStreamWAV:
		var samples := _buffer(0.07)
		strike(samples, 0.0, [[410.0, 110.0, 0.5], [1650.0, 260.0, 0.5], [2900.0, 400.0, 0.3]], vary(1.0, 0.08))
		hiss(samples, 0.0, 0.02, 900.0, 4500.0, 0.7, 0.0006, 260.0)
		return finish(samples, 0.6))


## Aviso do computador: duas notas de sino.
static func ping() -> AudioStreamWAV:
	return one_of("ping", 1, func() -> AudioStreamWAV:
		var samples := _buffer(1.4)
		strike(samples, 0.0, [[880.0, 5.0, 1.0], [1760.0, 11.0, 0.18], [2637.0, 20.0, 0.06]])
		strike(samples, 0.14, [[660.0, 5.0, 1.0], [1320.0, 11.0, 0.18]])
		return finish(samples, 0.22, 0.003, 0.2))


## Lâmina entrando em pano cheio de arroz.
static func stab() -> AudioStreamWAV:
	return one_of("stab", 5, func() -> AudioStreamWAV:
		var samples := _buffer(0.6)
		strike(samples, 0.0, [[92.0, 26.0, 0.8], [151.0, 34.0, 0.45]], vary(1.0, 0.08))
		hiss(samples, 0.0, 0.2, 300.0, 2600.0, 1.7, 0.003, 26.0)
		# O arroz cede em volta da lâmina e depois se acomoda.
		grains(samples, 0.008, 0.16, 60, 1700.0, 4600.0, 600.0, 0.5)
		grains(samples, 0.12, 0.4, 16, 2000.0, 4600.0, 600.0, 0.16)
		brush(samples, 0.06, 0.3, 400.0, 2200.0, 0.16, 0.2)
		return finish(samples, 0.7, 0.001))


# --- Peças ------------------------------------------------------------------

## O som [param key], em até [param count] versões feitas por [param make]. Nunca
## devolve a mesma duas vezes seguidas, se houver outra. Pode ser chamada de outra
## linha de execução.
static func one_of(key: String, count: int, make: Callable) -> AudioStreamWAV:
	_lock.lock()
	var made: Array = _versions.get_or_add(key, [])
	var is_enough := made.size() >= count
	if is_warming and not made.is_empty() and OS.get_thread_caller_id() == OS.get_main_thread_id():
		is_enough = true
	if is_enough:
		# As usadas vão para o fim, e a última não entra no sorteio.
		var stream: AudioStreamWAV = made.pop_at(_dice.randi_range(0, maxi(made.size() - 2, 0)))
		made.append(stream)
		_lock.unlock()
		return stream
	_lock.unlock()
	var stream: AudioStreamWAV = make.call()
	_lock.lock()
	# Outra linha pode ter completado a conta enquanto esta gerava.
	if made.size() < count:
		made.append(stream)
	_lock.unlock()
	return stream


## Como one_of(), mas de arquivos: [param path] tem %d no lugar do número, de 1 a
## [param count]. Todas as versões entram de uma vez.
static func recorded(key: String, count: int, path: String) -> AudioStreamWAV:
	_lock.lock()
	var is_loaded := _versions.has(key)
	_lock.unlock()
	if not is_loaded:
		var files := range(1, count + 1).map(func(i: int) -> AudioStreamWAV: return load(path % i))
		_lock.lock()
		# Outra linha pode ter lido os mesmos arquivos enquanto esta lia.
		if not _versions.has(key):
			_versions[key] = files
		_lock.unlock()
	return one_of(key, count, Callable())


## Gera vários ao mesmo tempo, um em cada núcleo do processador, e espera por todos.
static func make_together(sounds: Array[Callable]) -> void:
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void: sounds[i].call(), sounds.size(), -1, true, "sons")
	WorkerThreadPool.wait_for_group_task_completion(task)


## [param value] mais ou menos uma fração [param amount] dele.
static func vary(value: float, amount: float) -> float:
	return value * _roll(1.0 - amount, 1.0 + amount)


## Verdadeiro em [param odds] das vezes, de 0 a 1.
static func chance(odds: float) -> bool:
	return _roll(0.0, 1.0) < odds


## Um golpe em algo que ressoa. [param modes]: [Hz, quão rápido some, força].
static func strike(samples: PackedFloat32Array, at: float, modes: Array, size := 1.0) -> void:
	var start := int(at * RATE)
	for mode: Array in modes:
		var turn := TAU * float(mode[0]) * size * _roll(0.985, 1.015) / RATE
		var keep := exp(-float(mode[1]) / RATE)
		var pull := 2.0 * keep * cos(turn)
		var loss := keep * keep
		var before := -sin(turn) * float(mode[2]) / keep
		var now := 0.0
		for i in range(start, mini(start + int(7.0 / float(mode[1]) * RATE), samples.size())):
			samples[i] += now
			var next := pull * now - loss * before
			before = now
			now = next


## Ruído entre [param low] e [param high] Hz que sobe em [param attack] segundos e some
## com [param decay] (0 não some). Nunca acaba seco: os 8% finais descem a zero.
static func hiss(samples: PackedFloat32Array, at: float, seconds: float, low: float, high: float, gain: float, attack: float, decay: float) -> void:
	var count := int(seconds * RATE)
	var shape := PackedFloat32Array()
	shape.resize(count)
	var keep := exp(-decay / RATE)
	var level := gain
	var rise := maxf(attack * RATE, 1.0)
	var is_steady := attack <= 0.0 and decay <= 0.0
	for i in count:
		shape[i] = gain if is_steady else level * minf(i / rise, 1.0) * minf((count - i) / (count * 0.08), 1.0)
		level *= keep
	_noise(samples, at, low, high, shape)


## Um roçar: incha e murcha, com o pico em [param peak] (0 a 1 da duração) e a força
## tremendo um pouco, como a mão.
static func brush(samples: PackedFloat32Array, at: float, seconds: float, low: float, high: float, gain: float, peak := 0.4) -> void:
	var count := int(seconds * RATE)
	var shape := PackedFloat32Array()
	shape.resize(count)
	var tremble := 1.0
	var wanted := 1.0
	var dice := _fork()
	for i in count:
		var t := float(i) / count
		if i % 400 == 0:
			wanted = dice.randf_range(0.55, 1.0)
		tremble += (wanted - tremble) * 0.004
		var side := t / peak if t < peak else (1.0 - t) / (1.0 - peak)
		shape[i] = gain * tremble * side * side * (3.0 - 2.0 * side)
	_noise(samples, at, low, high, shape)


## [param count] estalinhos soltos ao longo de [param seconds].
static func grains(samples: PackedFloat32Array, at: float, seconds: float, count: int, low: float, high: float, decay: float, gain: float) -> void:
	for grain in count:
		var start := at + _roll(0.0, seconds)
		strike(samples, start, [[_roll(low, high), vary(decay, 0.3), gain * pow(_roll(0.0, 1.0), 1.8)]])


## Gota: a bolha sobe de tom enquanto some.
static func drop(samples: PackedFloat32Array, at: float, pitch: float, gain: float, decay := 40.0) -> void:
	var start := int(at * RATE)
	var count := mini(int(6.0 / decay * RATE), samples.size() - start)
	var phase := 0.0
	var keep := exp(-decay / RATE)
	var level := gain
	for i in count:
		phase += TAU * pitch * (1.0 + 0.2 * decay * i / RATE) / RATE
		samples[start + i] += sin(phase) * level * minf(i / 30.0, 1.0)
		level *= keep


## Madeira que prende e solta: [param seconds] de estalinhos que se apressam e param.
static func groan(samples: PackedFloat32Array, at: float, seconds: float, pitch: float, gain: float, rate := 46.0) -> void:
	var time := 0.0
	while time < seconds:
		var t := time / seconds
		var force := gain * sin(PI * t) * _roll(0.5, 1.0)
		strike(samples, at + time, [[pitch, 150.0, force], [pitch * 1.83, 210.0, force * 0.5], [pitch * 2.9, 320.0, force * 0.22]], 1.0 + 0.12 * t)
		time += vary(1.0 / (rate * (0.55 + 0.9 * sin(PI * t))), 0.25)


## Dobra o fim por cima do começo, para o laço não ter emenda. Encurta em
## [param overlap] segundos. Tom contínuo entra depois disto, e não antes.
static func seamless(samples: PackedFloat32Array, overlap: float) -> PackedFloat32Array:
	var fold := int(overlap * RATE)
	var size := samples.size() - fold
	for i in fold:
		var t := float(i) / fold * PI / 2.0
		samples[i] = samples[i] * sin(t) + samples[size + i] * cos(t)
	samples.resize(size)
	return samples


## Som que toca uma vez, com o ponto mais forte em [param peak] e as pontas em zero.
## Tira também o que está abaixo de 20 Hz: ninguém ouve, e força a caixa de som.
static func finish(samples: PackedFloat32Array, peak: float, fade_in := 0.0005, fade_out := 0.03) -> AudioStreamWAV:
	var size := samples.size()
	var rise := maxi(int(fade_in * RATE), 1)
	var fall := maxi(int(fade_out * RATE), 1)
	var drift := 1.0 - exp(-TAU * 20.0 / RATE)
	var slow := 0.0
	for i in size:
		slow += (samples[i] - slow) * drift
		samples[i] -= slow
	for i in rise:
		samples[i] *= float(i) / rise
	for i in fall:
		samples[size - 1 - i] *= float(i) / fall
	_level(samples, peak)
	return _to_wav(samples)


## Som contínuo, com o ponto mais forte em [param peak].
static func loop(samples: PackedFloat32Array, peak: float, rate := RATE) -> AudioStreamWAV:
	_level(samples, peak)
	var stream := _to_wav(samples, rate)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = samples.size()
	return stream


static func _noise(samples: PackedFloat32Array, at: float, low: float, high: float, shape: PackedFloat32Array) -> void:
	var start := int(at * RATE)
	var smooth := 1.0 - exp(-TAU * high / RATE)
	var drift := 1.0 - exp(-TAU * low / RATE)
	# Filtrar tira força: devolve, para o ganho valer igual em qualquer faixa.
	var makeup := sqrt((2.0 - smooth) / smooth)
	var once := 0.0
	var twice := 0.0
	var slow := 0.0
	# Um sorteio por chamada: travar o comum a cada amostra custaria caro.
	var dice := _fork()
	for i in mini(shape.size(), samples.size() - start):
		once += (dice.randf_range(-1.0, 1.0) - once) * smooth
		twice += (once - twice) * smooth
		slow += (twice - slow) * drift
		samples[start + i] += (twice - slow) * makeup * shape[i]


## Leva o ponto mais forte a [param peak].
static func _level(samples: PackedFloat32Array, peak: float) -> void:
	var highest := 0.0
	for value in samples:
		highest = maxf(highest, absf(value))
	var scale := peak / maxf(highest, 0.0001)
	for i in samples.size():
		samples[i] *= scale


static func _roll(from: float, to: float) -> float:
	_lock.lock()
	var value := _dice.randf_range(from, to)
	_lock.unlock()
	return value


static func _fork() -> RandomNumberGenerator:
	var dice := RandomNumberGenerator.new()
	_lock.lock()
	dice.seed = _dice.randi()
	_lock.unlock()
	return dice


static func _buffer(seconds: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(seconds * RATE))
	return samples


static func _to_wav(samples: PackedFloat32Array, rate := RATE) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = bytes
	return stream
