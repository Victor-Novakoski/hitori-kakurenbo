class_name RitualSfx
## Sons da costura, gerados por código com as peças de Sfx.


## Arroz caindo no pano, sem parar (laço).
static func pour() -> AudioStreamWAV:
	return Sfx.one_of("pour", 1, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(3.2)
		Sfx.hiss(samples, 0.0, 3.2, 900.0, 4200.0, 0.10, 0.0, 0.0)
		Sfx.hiss(samples, 0.0, 3.2, 120.0, 500.0, 0.07, 0.0, 0.0)
		Sfx.grains(samples, 0.0, 3.18, 900, 1400.0, 4600.0, 560.0, 0.5)
		return Sfx.loop(Sfx.seamless(samples, 0.2), 0.32))


## Pano se ajeitando, ou sendo desdobrado.
static func rustle(seconds := 0.9) -> AudioStreamWAV:
	return Sfx.one_of("rustle_%.1f" % seconds, 4, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(seconds)
		folds(samples, 0.0, seconds, 0.5)
		return Sfx.finish(samples, 0.19))


## Dobras de pano: roçados que se cobrem, cada um de um jeito.
static func folds(samples: PackedFloat32Array, at: float, seconds: float, gain: float) -> void:
	var count := maxi(int(seconds * 6.0), 3)
	for i in count:
		var length := seconds / count * Sfx.vary(1.7, 0.25)
		var start := minf(at + seconds * i / count * Sfx.vary(1.0, 0.1), at + seconds - length)
		Sfx.brush(samples, maxf(start, 0.0), length, Sfx.vary(320.0, 0.4), Sfx.vary(2300.0, 0.35), Sfx.vary(gain, 0.4), Sfx.vary(0.35, 0.4))
	Sfx.brush(samples, at, seconds * 0.8, 90.0, 380.0, gain * 0.35)


## As lâminas se encontram e a unha estala.
static func snip() -> AudioStreamWAV:
	return Sfx.one_of("snip", 3, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(0.5)
		Sfx.brush(samples, 0.0, 0.12, 1800.0, 5000.0, 0.28, 0.85)
		Sfx.strike(samples, 0.11, [[2900.0, 38.0, 0.22], [4730.0, 55.0, 0.12]])
		Sfx.strike(samples, 0.112, [[1250.0, 170.0, 0.8], [2150.0, 260.0, 0.6], [480.0, 90.0, 0.35]])
		Sfx.hiss(samples, 0.112, 0.03, 900.0, 5000.0, 0.7, 0.0006, 240.0)
		return Sfx.finish(samples, 0.62))


## A agulha passa pelo pano: um roçar curto e seco.
static func pierce() -> AudioStreamWAV:
	return Sfx.one_of("pierce", 5, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(0.24)
		# Só sopro, sem nota: qualquer tom grave aqui vira tambor.
		Sfx.hiss(samples, 0.0, 0.09, 700.0, Sfx.vary(3200.0, 0.15), 0.8, 0.007, 48.0)
		Sfx.brush(samples, 0.02, 0.2, 350.0, Sfx.vary(1700.0, 0.2), 0.45, 0.3)
		return Sfx.finish(samples, 0.3, 0.003))


## A linha atravessando o pano: um raspar que sobe.
static func thread(seconds := 1.1) -> AudioStreamWAV:
	return Sfx.one_of("thread_%.1f" % seconds, 3, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(seconds)
		zip(samples, 0.0, seconds, 0.5)
		return Sfx.finish(samples, 0.3))


## A linha corre pela trama: roçados de pano que se cobrem, um pouco mais agudos no
## fim. Nada de golpes soltos, que soam como contas caindo.
static func zip(samples: PackedFloat32Array, at: float, seconds: float, gain: float) -> void:
	Sfx.brush(samples, at, seconds, 300.0, 1500.0, gain * 0.7, 0.5)
	Sfx.brush(samples, at, seconds, 1300.0, 3800.0, gain * 0.35, 0.65)
	var count := maxi(int(seconds * 7.0), 3)
	for i in count:
		var t := float(i) / count
		var length := seconds / count * 1.9
		var low := Sfx.vary(500.0 + 500.0 * t, 0.2)
		Sfx.brush(samples, at + minf(seconds * t, seconds - length), length, low, low * 3.5, gain * Sfx.vary(0.5, 0.4), 0.45)
