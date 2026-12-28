class_name RoundSounds
## Sons das rodadas 2 e 3, gerados por código com as peças de Sfx.


## Um gole: a água entra na boca.
static func gulp() -> AudioStreamWAV:
	return Sfx.one_of("gulp", 4, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(0.5)
		var pitch := Sfx.vary(190.0, 0.08)
		var phase := 0.0
		for i in samples.size():
			var t := float(i) / Sfx.RATE
			phase += TAU * (pitch + 260.0 * t + 60.0 * sin(t * 70.0)) / Sfx.RATE
			samples[i] = (sin(phase) + 0.3 * sin(phase * 2.0)) * exp(-pow((t - 0.17) * 9.0, 2.0))
		Sfx.drop(samples, 0.05, pitch * 2.6, 0.25)
		Sfx.drop(samples, 0.24, pitch * 3.4, 0.18)
		Sfx.brush(samples, 0.0, 0.3, 300.0, 1600.0, 0.12)
		return Sfx.finish(samples, 0.36, 0.004))


## Água jogada num pano, ou derramada no chão.
static func splash() -> AudioStreamWAV:
	return Sfx.one_of("splash", 4, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(1.2)
		Sfx.hiss(samples, 0.0, 0.5, 200.0, 3200.0, 0.7, 0.006, 13.0)
		Sfx.hiss(samples, 0.03, 0.8, 500.0, 1800.0, 0.3, 0.03, 6.0)
		Sfx.strike(samples, 0.0, [[105.0, 30.0, 0.5]])
		for i in 22:
			Sfx.drop(samples, 0.05 + 0.95 * pow(Sfx.vary(0.5, 1.0), 1.5), Sfx.vary(1000.0, 0.5), Sfx.vary(0.12, 0.7), 60.0)
		return Sfx.finish(samples, 0.56, 0.003))


## Um copo que encosta em outro, sozinho.
static func glass() -> AudioStreamWAV:
	return Sfx.one_of("glass", 3, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(1.1)
		var size := Sfx.vary(1.0, 0.04)
		Sfx.strike(samples, 0.0, [[1870.0, 7.0, 0.5], [3110.0, 11.0, 0.3], [4720.0, 18.0, 0.14]], size)
		Sfx.strike(samples, 0.13, [[1870.0, 9.0, 0.22], [3110.0, 14.0, 0.12]], size)
		return Sfx.finish(samples, 0.3, 0.001, 0.2))


## Uma batida do coração. O segundo harmônico é o que sai em caixa pequena.
static func heart() -> AudioStreamWAV:
	return Sfx.one_of("heart", 1, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(0.45)
		Sfx.strike(samples, 0.0, [[52.0, 20.0, 0.8], [104.0, 26.0, 0.4], [156.0, 36.0, 0.16]])
		Sfx.strike(samples, 0.16, [[46.0, 22.0, 0.55], [94.0, 28.0, 0.26], [141.0, 40.0, 0.1]])
		return Sfx.finish(samples, 0.7, 0.006))


## Madeira velha do armário.
static func creak() -> AudioStreamWAV:
	return Sfx.one_of("creak", 4, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(1.0)
		Sfx.groan(samples, 0.0, Sfx.vary(0.75, 0.15), Sfx.vary(520.0, 0.1), 0.5)
		Sfx.brush(samples, 0.0, 0.9, 150.0, 700.0, 0.06)
		return Sfx.finish(samples, 0.32))


## O susto do armário: um golpe grave e curto, com pano e arroz, sem grito. Sobe em
## 4 ms, que assusta sem estalar, e o teto está em Sfx.
static func beside_you() -> AudioStreamWAV:
	return Sfx.one_of("beside_you", 1, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(1.7)
		Sfx.strike(samples, 0.0, [[58.0, 3.4, 0.9], [116.0, 5.0, 0.4], [187.0, 9.0, 0.35]])
		Sfx.strike(samples, 0.0, [[311.0, 3.2, 0.11], [329.0, 3.2, 0.11], [466.0, 3.6, 0.1], [494.0, 3.6, 0.07]])
		Sfx.hiss(samples, 0.0, 0.7, 180.0, 2600.0, 1.0, 0.004, 9.0)
		Sfx.grains(samples, 0.03, 0.6, 45, 1800.0, 4200.0, 500.0, 0.22)
		for i in samples.size():
			samples[i] = tanh(samples[i] * 1.3)
		return Sfx.finish(samples, Sfx.SCARE_CEILING, 0.004, 0.3))
