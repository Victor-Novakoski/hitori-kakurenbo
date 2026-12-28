class_name DollEyesSound
## Os sons do capítulo 5, gerados por código como em Sfx: o passo de pano, a vida dos
## pais ouvida de longe e o tempo lá fora. Os de laço emendam no próprio começo.


## Pé de pano cheio de arroz: abafado, sem salto e sem madeira.
static func cloth_step() -> AudioStreamWAV:
	var samples := Sfx._buffer(0.32)
	var low := 0.0
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		low = lerpf(low, randf_range(-1.0, 1.0), 0.2)
		var grain := randf_range(-1.0, 1.0) if randf() < 0.05 else 0.0
		samples[i] = sin(TAU * 58.0 * t) * exp(-t * 38.0) * 0.35 + low * exp(-t * 20.0) * 0.55 + grain * exp(-absf(t - 0.09) * 26.0) * 0.14
	return Sfx._to_wav(samples)


## Máquina de costura de pedal: a agulha bate e a correia gira.
static func sewing_machine() -> AudioStreamWAV:
	var samples := Sfx._buffer(2.4)
	var low := 0.0
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		var beat := fmod(t, 0.12)
		low = lerpf(low, randf_range(-1.0, 1.0), 0.3)
		var needle := (sin(TAU * 520.0 * beat) + 0.6 * sin(TAU * 1330.0 * beat)) * exp(-beat * 95.0)
		var pedal := 0.6 + 0.4 * sin(TAU * t / 1.2)
		samples[i] = needle * 0.34 * pedal + low * 0.10 * pedal + sin(TAU * 50.0 * t) * 0.06
	return _loop(samples)


## Porta de correr no trilho, com a batida no fim.
static func sliding_door() -> AudioStreamWAV:
	var samples := Sfx._buffer(1.3)
	var low := 0.0
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		low = lerpf(low, randf_range(-1.0, 1.0), 0.25)
		var roll := low * sin(PI * clampf(t / 0.9, 0.0, 1.0)) * (0.6 + 0.4 * sin(TAU * 23.0 * t)) * 0.55
		var after := maxf(t - 0.86, 0.0)
		var shut := sin(TAU * 140.0 * after) * exp(-after * 30.0) * 0.7 if t > 0.86 else 0.0
		samples[i] = roll + shut
	return Sfx._to_wav(samples)


## O sino do altar: um toque só, comprido.
static func altar_bell() -> AudioStreamWAV:
	var samples := Sfx._buffer(4.5)
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		var tone := 0.0
		for part: Array in [[1046.0, 0.22, 0.9], [1049.0, 0.18, 0.9], [2790.0, 0.10, 2.4], [5200.0, 0.05, 6.0]]:
			tone += sin(TAU * part[0] * t) * part[1] * exp(-t * part[2])
		samples[i] = tone * minf(t * 400.0, 1.0)
	return Sfx._to_wav(samples)


## Xícara no assoalho: a batida e os cacos que ainda andam.
static func cup_break() -> AudioStreamWAV:
	var samples := Sfx._buffer(1.2)
	for hit in 9:
		var start := int((0.0 if hit == 0 else randf_range(0.03, 0.55)) * Sfx.RATE)
		var pitch := randf_range(1900.0, 4200.0)
		var loud := 0.5 if hit == 0 else randf_range(0.06, 0.2)
		for i in 3000:
			var t := float(i) / Sfx.RATE
			samples[start + i] += (sin(TAU * pitch * t) + 0.5 * sin(TAU * pitch * 1.63 * t)) * exp(-t * 45.0) * loud
	return Sfx._to_wav(samples)


## Madeira que estala, como porta de armário que alguém encostou.
static func wood_creak() -> AudioStreamWAV:
	var samples := Sfx._buffer(1.1)
	var phase := 0.0
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		phase += (34.0 + 26.0 * sin(t * 5.0)) / Sfx.RATE
		var tick := exp(-fposmod(phase, 1.0) * 14.0)
		var body := sin(TAU * 410.0 * t) + 0.6 * sin(TAU * 690.0 * t + sin(t * 30.0))
		samples[i] = body * tick * sin(PI * t / 1.1) * 0.3
	return Sfx._to_wav(samples)


## Fita soltando da parede, e o papel que vem junto.
static func tape() -> AudioStreamWAV:
	var samples := Sfx._buffer(0.7)
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		var rip := randf_range(-1.0, 1.0) * (1.0 if fmod(t * 90.0, 1.0) < 0.4 else 0.25)
		samples[i] = rip * sin(PI * clampf(t / 0.35, 0.0, 1.0)) * 0.3 + randf_range(-0.12, 0.12) * sin(PI * t / 0.7)
	return Sfx._to_wav(samples)


## Pingo na água da banheira.
static func drip() -> AudioStreamWAV:
	var samples := Sfx._buffer(0.35)
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		samples[i] = sin(TAU * (620.0 + 900.0 * t) * t) * exp(-t * 24.0) * 0.4
	return Sfx._to_wav(samples)


## Noite de abril: grilos longe, um por um.
static func crickets() -> AudioStreamWAV:
	var samples := Sfx._buffer(4.0)
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		var first := maxf(sin(TAU * 14.0 * t), 0.0) * float(fmod(t, 1.0) < 0.5)
		var second := maxf(sin(TAU * 11.0 * t), 0.0) * float(fmod(t + 0.6, 2.0) < 0.7)
		samples[i] = sin(TAU * 4200.0 * t) * first * 0.10 + sin(TAU * 3650.0 * t) * second * 0.07
	return _loop(samples)


## Verão: cigarras, uma parede de som que incha e murcha.
static func cicadas() -> AudioStreamWAV:
	var samples := Sfx._buffer(4.0)
	var before := 0.0
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		var noise := randf_range(-1.0, 1.0)
		var bright := noise - before
		before = noise
		var swell := 0.55 + 0.45 * sin(TAU * t / 4.0)
		var saw := 0.5 + 0.5 * sin(TAU * 62.0 * t)
		samples[i] = (bright * 0.10 + sin(TAU * 3900.0 * t) * 0.05) * saw * swell
	return _loop(samples)


## Outono: chuva no jardim.
static func rain() -> AudioStreamWAV:
	var samples := Sfx._buffer(4.0)
	var low := 0.0
	var drop := 0.0
	for i in samples.size():
		var noise := randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.45)
		drop = randf_range(0.3, 1.0) if randf() < 0.002 else drop * 0.985
		samples[i] = low * 0.15 + noise * drop * 0.16
	return _loop(samples)


## Inverno e depois: vento nas frestas.
static func wind() -> AudioStreamWAV:
	var samples := Sfx._buffer(6.0)
	var low := 0.0
	var lower := 0.0
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		var gust := 0.5 + 0.3 * sin(TAU * t / 6.0) + 0.2 * sin(TAU * t / 2.0 + 1.0)
		low = lerpf(low, randf_range(-1.0, 1.0), 0.02 + 0.03 * gust)
		lower = lerpf(lower, low, 0.3)
		samples[i] = lower * gust * 1.7
	return _loop(samples)


## Emenda o fim no começo, para o laço não estalar.
static func _loop(samples: PackedFloat32Array) -> AudioStreamWAV:
	var blend := int(0.08 * Sfx.RATE)
	var length := samples.size() - blend
	for i in blend:
		samples[i] = lerpf(samples[length + i], samples[i], float(i) / blend)
	samples.resize(length)
	var stream := Sfx._to_wav(samples)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = length
	return stream
