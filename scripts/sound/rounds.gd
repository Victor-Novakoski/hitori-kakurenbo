class_name RoundSounds
## Sons das rodadas 2 e 3, gerados por código como os de Sfx.


## Um gole: a água entra na boca.
static func gulp() -> AudioStreamWAV:
	var samples := Sfx._buffer(0.5)
	var phase := 0.0
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		phase += TAU * (190.0 + 260.0 * t + 60.0 * sin(t * 70.0)) / Sfx.RATE
		samples[i] = sin(phase) * exp(-pow((t - 0.17) * 9.0, 2.0)) * 0.35 + randf_range(-0.05, 0.05) * exp(-t * 9.0)
	return Sfx._to_wav(samples)


## Água jogada num pano, ou derramada no chão.
static func splash() -> AudioStreamWAV:
	var samples := Sfx._buffer(1.1)
	var low := 0.0
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		low = lerpf(low, randf_range(-1.0, 1.0), 0.45 * exp(-t * 3.0) + 0.04)
		samples[i] = low * exp(-t * 7.0) * 0.8
	for drop in 9:
		var start := int(randf_range(0.18, 0.95) * Sfx.RATE)
		var pitch := randf_range(700.0, 1500.0)
		for i in mini(900, samples.size() - start):
			var t := float(i) / Sfx.RATE
			samples[start + i] += sin(TAU * pitch * (1.0 + t * 6.0) * t) * exp(-t * 120.0) * 0.16
	return Sfx._to_wav(samples)


## Uma batida do coração.
static func heart() -> AudioStreamWAV:
	var samples := Sfx._buffer(0.4)
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		var second := maxf(t - 0.16, 0.0)
		samples[i] = sin(TAU * 52.0 * t) * exp(-t * 22.0) * 0.8 + sin(TAU * 46.0 * second) * exp(-second * 24.0) * 0.55
	return Sfx._to_wav(samples)


## Madeira velha do armário.
static func creak() -> AudioStreamWAV:
	var samples := Sfx._buffer(0.9)
	var phase := 0.0
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		phase += TAU * (34.0 + 26.0 * sin(t * 5.0)) / Sfx.RATE
		var grip := pow(maxf(sin(phase), 0.0), 18.0)
		samples[i] = grip * sin(TAU * 540.0 * t) * sin(PI * t / 0.9) * 0.5
	return Sfx._to_wav(samples)


## O susto do armário: um golpe grave e curto, com pano e arroz, sem grito.
## O teto está aqui: nenhum ponto passa de 0.7.
static func beside_you() -> AudioStreamWAV:
	var samples := Sfx._buffer(1.6)
	var low := 0.0
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		low = lerpf(low, randf_range(-1.0, 1.0), 0.3)
		var hit := sin(TAU * (64.0 - 14.0 * t) * t) * exp(-t * 3.2)
		var scrape := low * exp(-t * 6.5) * 1.3
		var strings := (sin(TAU * 311.0 * t) + sin(TAU * 329.0 * t) + sin(TAU * 466.0 * t)) * 0.12 * exp(-t * 3.0)
		samples[i] = clampf(hit + scrape + strings, -0.7, 0.7)
	return Sfx._to_wav(samples)
