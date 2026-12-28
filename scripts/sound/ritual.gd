class_name RitualSfx
## Sons da costura, gerados por código como os de Sfx.


## Arroz caindo no pano, sem parar (laço).
static func pour() -> AudioStreamWAV:
	var samples := Sfx._buffer(2.0)
	var low := 0.0
	for i in samples.size():
		low = lerpf(low, randf_range(-1.0, 1.0), 0.5)
		samples[i] = low * 0.09
	for grain in 420:
		var start := randi_range(0, samples.size() - 1)
		var pitch := randf_range(1500.0, 4200.0)
		var loudness := randf_range(0.04, 0.2)
		for i in 260:
			var t := float(i) / Sfx.RATE
			samples[(start + i) % samples.size()] += sin(TAU * pitch * t) * exp(-t * 520.0) * loudness
	var stream := Sfx._to_wav(samples)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = samples.size()
	return stream


## Pano se ajeitando, ou sendo desdobrado.
static func rustle(seconds := 0.9) -> AudioStreamWAV:
	var samples := Sfx._buffer(seconds)
	var low := 0.0
	var slow := 0.0
	for i in samples.size():
		var t := float(i) / samples.size()
		low = lerpf(low, randf_range(-1.0, 1.0), 0.3)
		slow = lerpf(slow, randf_range(-1.0, 1.0), 0.0025)
		samples[i] = low * clampf(absf(slow) * 14.0, 0.0, 1.0) * sin(PI * t) * 0.5
	return Sfx._to_wav(samples)


## As lâminas se encontram e a unha estala.
static func snip() -> AudioStreamWAV:
	var samples := Sfx._buffer(0.5)
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		var scrape := randf_range(-1.0, 1.0) * smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(0.1, 0.112, t)) * 0.16
		var after := maxf(t - 0.11, 0.0)
		var on := 1.0 if t >= 0.11 else 0.0
		var crack := randf_range(-1.0, 1.0) * exp(-after * 420.0) * 0.9
		var steel := (sin(TAU * 2900.0 * after) + 0.6 * sin(TAU * 4730.0 * after)) * exp(-after * 38.0) * 0.13
		samples[i] = scrape + on * (crack + steel)
	return Sfx._to_wav(samples)


## A agulha fura o pano esticado.
static func pierce() -> AudioStreamWAV:
	var samples := Sfx._buffer(0.18)
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		samples[i] = (sin(TAU * 150.0 * t) * 0.5 + randf_range(-0.5, 0.5) * exp(-t * 90.0)) * exp(-t * 45.0)
	return Sfx._to_wav(samples)


## A linha atravessando o pano: um raspar que sobe.
static func thread(seconds := 1.1) -> AudioStreamWAV:
	var samples := Sfx._buffer(seconds)
	var low := 0.0
	for i in samples.size():
		var t := float(i) / samples.size()
		low = lerpf(low, randf_range(-1.0, 1.0), 0.25 + 0.4 * t)
		var ridges := 0.55 + 0.45 * sin(TAU * (34.0 + 30.0 * t) * t * seconds)
		samples[i] = low * ridges * sin(PI * pow(t, 0.7)) * 0.42
	return Sfx._to_wav(samples)
