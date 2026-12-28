class_name EndingSounds
## Sons do encerramento, gerados por código como os de Sfx.


## Uma batida do relógio de parede.
static func chime() -> AudioStreamWAV:
	var samples := Sfx._buffer(3.2)
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		var tone := sin(TAU * 311.0 * t) * exp(-t * 1.5) + 0.5 * sin(TAU * 623.5 * t) * exp(-t * 2.6) + 0.35 * sin(TAU * 934.0 * t) * exp(-t * 4.0)
		samples[i] = tone * 0.3 + randf_range(-0.25, 0.25) * exp(-t * 130.0)
	return Sfx._to_wav(samples)


## Um pingo na banheira cheia.
static func drip() -> AudioStreamWAV:
	var samples := Sfx._buffer(0.5)
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		samples[i] = sin(TAU * (620.0 + 1500.0 * t) * t) * exp(-t * 24.0) * 0.4
	return Sfx._to_wav(samples)


## O dedo molhado riscando a madeira.
static func finger() -> AudioStreamWAV:
	var samples := Sfx._buffer(0.3)
	var low := 0.0
	for i in samples.size():
		var t := float(i) / samples.size()
		low = lerpf(low, randf_range(-1.0, 1.0), 0.16)
		samples[i] = (low * 0.6 + sin(TAU * (260.0 + 70.0 * t) * t * 0.3) * 0.05) * sin(PI * t)
	return Sfx._to_wav(samples)


## O susto do pulso: a água se abre e uma nota grave fica. Diferente do armário, que
## é seco. O teto está aqui: nenhum ponto passa de 0.7.
static func grab() -> AudioStreamWAV:
	var samples := Sfx._buffer(2.6)
	var low := 0.0
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		low = lerpf(low, randf_range(-1.0, 1.0), 0.5 * exp(-t * 2.5) + 0.05)
		var water := low * exp(-t * 4.5) * 1.5
		var hit := sin(TAU * (92.0 - 22.0 * t) * t) * exp(-t * 5.0) * 0.8
		var after := (sin(TAU * 58.0 * t) + sin(TAU * 61.5 * t)) * 0.16 * exp(-t * 1.1) * minf(t * 4.0, 1.0)
		samples[i] = clampf(water + hit + after, -0.7, 0.7)
	return Sfx._to_wav(samples)


## Fogo pequeno em pano (laço).
static func fire() -> AudioStreamWAV:
	var samples := Sfx._buffer(3.0)
	var low := 0.0
	for i in samples.size():
		var t := float(i) / samples.size()
		low = lerpf(low, randf_range(-1.0, 1.0), 0.06)
		samples[i] = low * (0.55 + 0.2 * sin(TAU * 3.0 * t) + 0.12 * sin(TAU * 7.0 * t))
	for spark in 26:
		var start := randi_range(0, samples.size() - 1)
		var loudness := randf_range(0.06, 0.3)
		for i in 180:
			samples[(start + i) % samples.size()] += randf_range(-1.0, 1.0) * exp(-i / 30.0) * loudness
	return _loop(samples)


## Um grão de arroz estourando no fogo.
static func rice_pop() -> AudioStreamWAV:
	var samples := Sfx._buffer(0.12)
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		samples[i] = sin(TAU * 1250.0 * t) * exp(-t * 95.0) * 0.4 + randf_range(-0.6, 0.6) * exp(-t * 300.0)
	return Sfx._to_wav(samples)


## Pardais de manhã cedo (laço).
static func birds() -> AudioStreamWAV:
	var samples := Sfx._buffer(7.0)
	for bird in 5:
		var pitch := randf_range(3100.0, 4700.0)
		var at := randf_range(0.0, 2.0)
		while at < 6.6:
			var start := int(at * Sfx.RATE)
			var loudness := randf_range(0.03, 0.1)
			for i in 1300:
				var t := float(i) / 1300.0
				samples[(start + i) % samples.size()] += sin(TAU * (pitch + 700.0 * sin(PI * t)) * i / Sfx.RATE) * sin(PI * t) * loudness
			at += randf_range(0.11, 0.2) if randf() < 0.7 else randf_range(0.8, 1.7)
	return _loop(samples)


## O mundo ouvido debaixo da água (laço).
static func underwater() -> AudioStreamWAV:
	var samples := Sfx._buffer(4.0)
	var low := 0.0
	for i in samples.size():
		var t := float(i) / samples.size()
		low = lerpf(low, randf_range(-1.0, 1.0), 0.02)
		samples[i] = low * 1.3 + sin(TAU * 48.0 * 4.0 * t) * 0.14 * (0.7 + 0.3 * sin(TAU * 2.0 * t))
	return _loop(samples)


## O sininho do altar.
static func altar_bell() -> AudioStreamWAV:
	var samples := Sfx._buffer(5.0)
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		var beat := 0.85 + 0.15 * sin(TAU * 2.2 * t)
		samples[i] = (sin(TAU * 1046.0 * t) * exp(-t * 0.9) + 0.4 * sin(TAU * 2790.0 * t) * exp(-t * 2.4)) * beat * 0.26 * minf(t * 400.0, 1.0)
	return Sfx._to_wav(samples)


static func _loop(samples: PackedFloat32Array) -> AudioStreamWAV:
	var stream := Sfx._to_wav(samples)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = samples.size()
	return stream
