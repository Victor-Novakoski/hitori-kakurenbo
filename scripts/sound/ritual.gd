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


## A agulha fura o pano esticado.
static func pierce() -> AudioStreamWAV:
	return Sfx.one_of("pierce", 5, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(0.24)
		Sfx.strike(samples, 0.0, [[150.0, 48.0, 0.7], [310.0, 75.0, 0.4], [820.0, 160.0, 0.2]], Sfx.vary(1.0, 0.1))
		Sfx.hiss(samples, 0.0, 0.05, 500.0, 3500.0, 0.9, 0.001, 90.0)
		Sfx.brush(samples, 0.03, 0.18, 900.0, 3800.0, 0.10, 0.25)
		return Sfx.finish(samples, 0.62, 0.001))


## A linha atravessando o pano: um raspar que sobe.
static func thread(seconds := 1.1) -> AudioStreamWAV:
	return Sfx.one_of("thread_%.1f" % seconds, 3, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(seconds)
		zip(samples, 0.0, seconds, 0.5)
		return Sfx.finish(samples, 0.3))


## A linha arranha fio por fio da trama, cada vez mais depressa. Os fios são golpes
## bem curtos e desiguais, e por baixo o pano corre junto.
static func zip(samples: PackedFloat32Array, at: float, seconds: float, gain: float) -> void:
	var time := 0.0
	while time < seconds * 0.96:
		var t := time / seconds
		var force := gain * sin(PI * pow(t, 0.7))
		Sfx.strike(samples, at + time, [[Sfx.vary(1500.0 + 1500.0 * t, 0.25), 420.0, force * Sfx.vary(0.7, 0.4)]])
		time += Sfx.vary(1.0 / (70.0 + 110.0 * t), 0.3)
	Sfx.brush(samples, at, seconds, 1000.0, 3600.0, gain * 0.4, 0.6)
	Sfx.brush(samples, at, seconds, 200.0, 800.0, gain * 0.25, 0.5)
