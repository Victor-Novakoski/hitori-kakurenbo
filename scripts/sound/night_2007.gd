extends RefCounted
## Sons da casa em 2007, gerados por código com as peças de Sfx: o que faz barulho
## numa casa com gente e vai parando, um por um.


static func clock() -> AudioStreamWAV:
	return Sfx.one_of("2007_clock", 1, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(4.0)
		for beat in 4:
			HouseSounds.tick(samples, 0.2 + beat, 1.0 if beat % 2 == 0 else 0.8, Sfx.vary(0.95, 0.05))
		return Sfx.loop(samples, 0.48))


## Motor da geladeira: grave, com um chocalho leve.
static func fridge() -> AudioStreamWAV:
	return HouseSounds.fridge()


## Sapos do arrozal, ao longe. É abril.
static func frogs() -> AudioStreamWAV:
	return Sfx.one_of("2007_frogs", 2, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(8.0)
		for frog in 9:
			var pitch := Sfx.vary(1250.0, 0.3)
			var at := Sfx.vary(3.0, 1.0)
			var loudness := Sfx.vary(0.1, 0.5)
			for call_number in 6 + frog % 4:
				var start := int(at * Sfx.RATE)
				at += Sfx.vary(0.36, 0.12)
				for i in 3000:
					var t := float(i) / Sfx.RATE
					var pulse := 0.5 + 0.5 * sin(TAU * 42.0 * t)
					var croak := sin(TAU * pitch * t) + 0.3 * sin(TAU * pitch * 1.5 * t)
					samples[(start + i) % samples.size()] += croak * pulse * sin(PI * i / 3000.0) * loudness
		return Sfx.loop(samples, 0.26))


## Sapatinho de sola dura correndo na madeira.
static func small_shoe() -> AudioStreamWAV:
	return Sfx.one_of("2007_shoe", 5, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(0.26)
		var size := Sfx.vary(1.0, 0.06)
		Sfx.strike(samples, 0.0, [[128.0, 36.0, 0.4], [242.0, 42.0, 0.6], [523.0, 60.0, 0.5], [1130.0, 130.0, 0.2]], size)
		Sfx.hiss(samples, 0.0, 0.03, 700.0, 4000.0, 0.4, 0.0008, 180.0)
		Sfx.strike(samples, 0.055, [[250.0, 50.0, 0.22], [540.0, 75.0, 0.18]], size)
		return Sfx.finish(samples, 0.74))


static func cloth() -> AudioStreamWAV:
	return Sfx.one_of("2007_cloth", 4, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(0.6)
		RitualSfx.folds(samples, 0.0, 0.6, 0.5)
		return Sfx.finish(samples, 0.24))


## Linha passando pelo pano: a agulha fura e puxa.
static func thread() -> AudioStreamWAV:
	return Sfx.one_of("2007_thread", 4, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(0.8)
		# A agulha entra no pano: só sopro, como em RitualSfx.pierce().
		Sfx.hiss(samples, 0.0, 0.08, 700.0, Sfx.vary(3000.0, 0.15), 0.5, 0.007, 48.0)
		RitualSfx.zip(samples, 0.07, 0.7, 0.45)
		return Sfx.finish(samples, 0.36, 0.003))


## Água mexida na banheira: o corpo da água e as bolhas que sobem.
static func water() -> AudioStreamWAV:
	return Sfx.one_of("2007_water", 3, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(1.9)
		Sfx.brush(samples, 0.0, 1.0, 180.0, 1100.0, 0.30, 0.25)
		Sfx.brush(samples, 0.5, 1.3, 140.0, 800.0, 0.16, 0.35)
		for i in 34:
			var t := pow(Sfx.vary(0.5, 1.0), 1.6)
			Sfx.drop(samples, 0.03 + 1.5 * t, Sfx.vary(620.0, 0.55), Sfx.vary(0.2, 0.7) * (1.0 - 0.6 * t), Sfx.vary(38.0, 0.3))
		return Sfx.finish(samples, 0.36, 0.004, 0.1))


## Porta de correr: custa a sair do lugar, rola pelo trilho e perde força.
## [param shut] acrescenta a batida no batente, que ainda volta um pouco.
static func sliding_door(seconds: float, shut: bool) -> AudioStreamWAV:
	return Sfx.one_of("2007_door_%.1f_%s" % [seconds, shut], 1, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(seconds + 0.5)
		Sfx.strike(samples, 0.0, [[135.0, 34.0, 0.35], [280.0, 50.0, 0.2]])
		Sfx.brush(samples, 0.0, seconds, 70.0, 520.0, 0.8, 0.35)
		Sfx.brush(samples, 0.0, seconds, 500.0, 2400.0, 0.2, 0.4)
		# As rodinhas passam pelas emendas do trilho.
		var at := 0.06
		while at < seconds - 0.05:
			var force := sin(PI * at / seconds)
			Sfx.strike(samples, at, [[Sfx.vary(210.0, 0.1), 60.0, 0.3 * force], [Sfx.vary(640.0, 0.15), 110.0, 0.13 * force]])
			at += Sfx.vary(0.085, 0.3) / (0.4 + 0.8 * force)
		if shut:
			for bump: Array in [[seconds, 1.0], [seconds + 0.1, 0.22]]:
				Sfx.strike(samples, bump[0], [[98.0, 20.0, 1.1 * bump[1]], [205.0, 28.0, 0.7 * bump[1]], [352.0, 42.0, 0.35 * bump[1]], [760.0, 85.0, 0.15 * bump[1]]])
				Sfx.hiss(samples, bump[0], 0.06, 300.0, 2600.0, 0.4 * bump[1], 0.001, 90.0)
		return Sfx.finish(samples, 0.62 if shut else 0.34, 0.002, 0.06))


## Telefone chamando do outro lado.
static func ringback() -> AudioStreamWAV:
	return Sfx.one_of("2007_ringback", 1, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(6.0)
		for i in samples.size():
			var t := float(i) / Sfx.RATE
			var turn := fmod(t, 3.0)
			var on := smoothstep(0.0, 0.012, turn) * (1.0 - smoothstep(0.985, 1.0, turn))
			samples[i] = (sin(TAU * 400.0 * t) + 0.08 * sin(TAU * 800.0 * t)) * (0.6 + 0.4 * sin(TAU * 16.0 * t)) * on
		return Sfx.finish(samples, 0.16))
