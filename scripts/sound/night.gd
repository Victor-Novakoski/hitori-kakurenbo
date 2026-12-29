class_name NightSounds
## A madrugada de abril em volta da casa: é primavera. Tudo vem de longe, por cima do
## muro, menos a paquinha, que canta enterrada no jardim. Quem toca é HouseAmbience.


## Paquinha (kera): um zumbido só, de dentro da terra. Dizia-se que era a minhoca cantando.
static func mole_cricket() -> AudioStreamWAV:
	return Sfx.one_of("mole_cricket", 5, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(Sfx.vary(6.5, 0.2))
		var pitch := Sfx.vary(1650.0, 0.05)
		var beat := Sfx.vary(52.0, 0.08)
		for i in samples.size():
			var t := float(i) / Sfx.RATE
			var pulse := pow(0.5 + 0.5 * sin(TAU * beat * t), 1.6)
			var swell := 0.85 + 0.15 * sin(TAU * 0.4 * t)
			samples[i] = (sin(TAU * pitch * t) + 0.22 * sin(TAU * pitch * 2.0 * t)) * pulse * swell
		return Sfx.finish(samples, 0.25, 0.7, 0.5))


## Tordo-dourado (toratsugumi): um assobio fino e triste, e outro mais grave em resposta.
## É a voz que se atribuía ao nue, o monstro da noite.
static func night_bird() -> AudioStreamWAV:
	return Sfx.one_of("night_bird", 5, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(8.0)
		var pitch := Sfx.vary(2350.0, 0.08)
		_whistle(samples, 0.05, Sfx.vary(1.2, 0.15), pitch, pitch * 1.012, 0.8, 0.0)
		_whistle(samples, Sfx.vary(4.3, 0.12), Sfx.vary(1.3, 0.15), pitch * 0.8, pitch * 0.79, 0.65, 0.0)
		_far_away(samples)
		return Sfx.finish(samples, 0.3, 0.002, 0.4))


## Coruja (fukurou): duas notas, espera, e a frase comprida.
static func owl() -> AudioStreamWAV:
	return Sfx.one_of("owl", 5, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(6.6)
		var pitch := Sfx.vary(390.0, 0.05)
		# [quando, quanto dura, altura, força]
		for note: Array in [[0.05, 0.34, 1.0, 0.8], [0.52, 0.42, 0.97, 0.9], [3.1, 0.13, 0.94, 0.5], [3.3, 0.12, 1.0, 0.55], [3.48, 0.16, 1.05, 0.7], [3.86, 0.3, 1.02, 0.9], [4.3, 0.55, 0.96, 1.0]]:
			_whistle(samples, note[0], note[1], pitch * note[2] * 1.03, pitch * note[2] * 0.97, note[3], 0.16)
		_far_away(samples)
		return Sfx.finish(samples, 0.45, 0.002, 0.4))


## Trem de carga ao longe: cresce, passa e some. Sem batida de trilho, que lembraria passo.
static func train() -> AudioStreamWAV:
	return Sfx.one_of("night_train", 1, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(14.0)
		Sfx.brush(samples, 0.0, 14.0, 90.0, 420.0, 1.0, 0.45)
		Sfx.brush(samples, 2.5, 9.0, 350.0, 900.0, 0.22, 0.5)
		for i in samples.size():
			var t := float(i) / Sfx.RATE
			samples[i] *= 0.82 + 0.18 * sin(TAU * 2.7 * t + 1.5 * sin(TAU * 0.31 * t))
		return Sfx.finish(samples, 0.5, 0.5, 1.0))


## Nota de pássaro, que escorrega de [param from] a [param to] e entra e sai macia.
static func _whistle(samples: PackedFloat32Array, at: float, seconds: float, from: float, to: float, gain: float, second: float) -> void:
	var start := int(at * Sfx.RATE)
	var count := int(seconds * Sfx.RATE)
	var phase := 0.0
	for i in mini(count, samples.size() - start):
		var t := float(i) / count
		phase += TAU * lerpf(from, to, t) * (1.0 + 0.0015 * sin(TAU * 5.5 * t * seconds)) / Sfx.RATE
		var shape := smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(0.55, 1.0, t))
		samples[start + i] += (sin(phase) + second * sin(phase * 2.0)) * shape * gain


## A volta do som nas casas e nas árvores: é o que o põe longe.
static func _far_away(samples: PackedFloat32Array) -> void:
	for echo: Array in [[0.13, 0.3], [0.29, 0.22], [0.47, 0.13]]:
		var shift := int(echo[0] * Sfx.RATE)
		for i in range(samples.size() - 1, shift - 1, -1):
			samples[i] += samples[i - shift] * echo[1]
