class_name DiarySound
## Papel e luminária, gerados por código com as peças de Sfx.


## Folha sendo pega ou virada: um chiado que incha, com estalinhos de fibra.
static func paper(seconds := 0.5) -> AudioStreamWAV:
	return Sfx.one_of("paper_%.1f" % seconds, 5, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(seconds)
		Sfx.brush(samples, 0.0, seconds * 0.7, 700.0, 3000.0, 0.5, 0.45)
		Sfx.brush(samples, seconds * 0.35, seconds * 0.62, 500.0, 2400.0, 0.35, 0.3)
		Sfx.grains(samples, 0.02, seconds * 0.8, int(70 * seconds), 1500.0, 5200.0, 700.0, 0.8)
		return Sfx.finish(samples, 0.36))


## Interruptor pequeno: dois cliques secos.
static func lamp_switch() -> AudioStreamWAV:
	return Sfx.one_of("lamp_switch", 2, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(0.16)
		for at: float in [0.0, 0.055]:
			Sfx.strike(samples, at, [[1700.0, 230.0, 0.5], [2900.0, 330.0, 0.3], [520.0, 130.0, 0.35]])
			Sfx.hiss(samples, at, 0.02, 1000.0, 4500.0, 0.5, 0.0006, 260.0)
		return Sfx.finish(samples, 0.5))
