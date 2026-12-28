class_name HouseSounds
## A casa sozinha, à noite. Tudo baixo e nada que pareça aviso: a madeira estala uma
## vez e seca (batida são três, com corpo), o vento é grave (a TV é aguda) e nenhum
## som cai em ritmo de passo. Quem toca é HouseAmbience.


## A madeira se acomoda: um estalo, às vezes com um gemido curto.
static func settle() -> AudioStreamWAV:
	return Sfx.one_of("settle", 6, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(0.9)
		var pitch := Sfx.vary(1150.0, 0.3)
		Sfx.strike(samples, 0.0, [[pitch, 95.0, 0.7], [pitch * 1.61, 130.0, 0.45], [pitch * 2.47, 190.0, 0.25]])
		if Sfx.chance(0.5):
			Sfx.groan(samples, 0.09, Sfx.vary(0.5, 0.3), pitch * 0.62, 0.3, 30.0)
		return Sfx.finish(samples, 0.4, 0.001, 0.1))


## Vento no beiral e no jardim: rajadas lentas, só graves.
static func wind() -> AudioStreamWAV:
	return Sfx.one_of("wind", 1, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(13.0)
		Sfx.hiss(samples, 0.0, 13.0, 60.0, 260.0, 0.35, 0.0, 0.0)
		for gust in 4:
			Sfx.brush(samples, 0.2 + gust * 2.7 + Sfx.vary(0.5, 0.9), Sfx.vary(3.2, 0.2), 110.0, Sfx.vary(420.0, 0.25), Sfx.vary(0.6, 0.4), 0.55)
		return Sfx.loop(Sfx.seamless(samples, 1.2), 0.5))


## Relógio de parede cansado: o tique e o taque não caem bem no meio.
static func clock() -> AudioStreamWAV:
	return Sfx.one_of("clock", 1, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(4.0)
		for beat in 4:
			var is_tock := beat % 2 == 1
			tick(samples, 0.2 + beat + (0.045 if is_tock else 0.0), 0.86 if is_tock else 1.0, Sfx.vary(0.9, 0.1))
		return Sfx.loop(samples, 0.3))


## Um tique de relógio, com a caixa de madeira em volta.
static func tick(samples: PackedFloat32Array, at: float, size: float, gain: float) -> void:
	Sfx.strike(samples, at, [[2350.0, 260.0, 0.5 * gain], [1480.0, 210.0, 0.45 * gain], [610.0, 120.0, 0.3 * gain]], size)
	Sfx.strike(samples, at + 0.022, [[1900.0, 300.0, 0.2 * gain]], size)


## Motor da geladeira: rede elétrica, um chocalho solto e o gás passando.
static func fridge() -> AudioStreamWAV:
	return Sfx.one_of("fridge", 1, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(4.3)
		Sfx.hiss(samples, 0.0, 4.3, 150.0, 700.0, 0.22, 0.0, 0.0)
		samples = Sfx.seamless(samples, 0.3)
		for i in samples.size():
			var t := float(i) / Sfx.RATE
			var shake := 1.0 + 0.1 * sin(TAU * 6.5 * t) + 0.08 * sin(TAU * 0.5 * t)
			samples[i] += shake * (sin(TAU * 60.0 * t) + 0.6 * sin(TAU * 120.0 * t) + 0.3 * sin(TAU * 180.0 * t) + 0.12 * sin(TAU * 300.0 * t))
		return Sfx.loop(samples, 0.4))


## Um grilo só: alguns trinados e silêncio.
static func cricket() -> AudioStreamWAV:
	return Sfx.one_of("cricket", 4, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(2.4)
		var pitch := Sfx.vary(4350.0, 0.04)
		var at := 0.02
		while at < 1.9:
			for pulse in 3:
				_chirp(samples, at + pulse * 0.032, pitch, 0.6 + 0.2 * pulse)
			at += Sfx.vary(0.33, 0.12)
		return Sfx.finish(samples, 0.25, 0.002, 0.1))


static func _chirp(samples: PackedFloat32Array, at: float, pitch: float, gain: float) -> void:
	var start := int(at * Sfx.RATE)
	const LENGTH := 420
	for i in mini(LENGTH, samples.size() - start):
		samples[start + i] += sin(TAU * pitch * i / Sfx.RATE) * sin(PI * i / LENGTH) * gain
