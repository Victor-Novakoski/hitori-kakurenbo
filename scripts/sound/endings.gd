class_name EndingSounds
## Sons do encerramento, gerados por código com as peças de Sfx.


## Uma batida do relógio de parede. Uma só versão: relógio bate sempre igual.
static func chime() -> AudioStreamWAV:
	return Sfx.one_of("chime", 1, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(3.2)
		Sfx.strike(samples, 0.0, [[311.0, 1.5, 1.0], [623.5, 2.6, 0.5], [934.0, 4.0, 0.35]])
		Sfx.hiss(samples, 0.0, 0.03, 500.0, 3000.0, 0.5, 0.001, 150.0)
		return Sfx.finish(samples, 0.55, 0.003, 0.5))


## Um pingo na banheira cheia: o mesmo da casa de antes.
static func drip() -> AudioStreamWAV:
	return DollEyesSound.drip()


## O dedo molhado riscando a madeira: o roçar e um guincho fino.
static func finger() -> AudioStreamWAV:
	return Sfx.one_of("finger", 4, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(0.3)
		Sfx.brush(samples, 0.0, 0.3, 200.0, 1800.0, 0.6, 0.5)
		Sfx.groan(samples, 0.02, 0.26, Sfx.vary(850.0, 0.15), 0.12, 70.0)
		return Sfx.finish(samples, Sfx.vary(0.33, 0.05), 0.003))


## O susto do pulso: a água se abre e uma nota grave fica. Diferente do armário, que
## é seco. Toca quase no volume cheio, então o pico fica abaixo do teto de Sfx.
static func grab() -> AudioStreamWAV:
	return Sfx.one_of("grab", 1, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(2.6)
		Sfx.strike(samples, 0.0, [[92.0, 5.0, 0.8], [71.0, 6.0, 0.5]])
		Sfx.strike(samples, 0.0, [[58.0, 1.4, 0.25], [61.5, 1.4, 0.25], [174.0, 2.4, 0.08]])
		Sfx.hiss(samples, 0.0, 0.9, 150.0, 3200.0, 1.0, 0.004, 5.0)
		for i in 26:
			Sfx.drop(samples, 0.03 + 0.8 * pow(Sfx.vary(0.5, 1.0), 1.5), Sfx.vary(800.0, 0.5), Sfx.vary(0.14, 0.7), 45.0)
		for i in samples.size():
			samples[i] = tanh(samples[i] * 1.3)
		return Sfx.finish(samples, 0.55, 0.004, 0.4))


## Fogo pequeno em pano (laço).
static func fire() -> AudioStreamWAV:
	return Sfx.one_of("fire", 1, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(3.3)
		Sfx.hiss(samples, 0.0, 3.3, 60.0, 420.0, 0.35, 0.0, 0.0)
		for i in 9:
			Sfx.brush(samples, i * 0.34, Sfx.vary(0.5, 0.3), 150.0, Sfx.vary(900.0, 0.3), Sfx.vary(0.25, 0.5))
		Sfx.grains(samples, 0.0, 3.2, 40, 900.0, 5000.0, 500.0, 0.9)
		return Sfx.loop(Sfx.seamless(samples, 0.3), 0.33))


## Um grão de arroz estourando no fogo.
static func rice_pop() -> AudioStreamWAV:
	return Sfx.one_of("rice_pop", 5, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(0.12)
		var size := Sfx.vary(1.0, 0.2)
		Sfx.strike(samples, 0.0, [[1250.0, 95.0, 0.6], [2900.0, 240.0, 0.3]], size)
		Sfx.hiss(samples, 0.0, 0.03, 1200.0, 5000.0, 0.6, 0.001, 250.0)
		return Sfx.finish(samples, 0.62, 0.001, 0.03))


## Pardais de manhã cedo (laço).
static func birds() -> AudioStreamWAV:
	return Sfx.one_of("birds", 1, func() -> AudioStreamWAV:
		const LENGTH := 1300
		var samples := Sfx._buffer(7.0)
		for bird in 5:
			var pitch := Sfx.vary(3900.0, 0.2)
			var at := Sfx.vary(1.0, 1.0)
			while at < 6.6:
				var start := int(at * Sfx.RATE)
				var loudness := Sfx.vary(0.065, 0.5)
				for i in LENGTH:
					var t := float(i) / LENGTH
					samples[(start + i) % samples.size()] += sin(TAU * (pitch + 700.0 * sin(PI * t)) * i / Sfx.RATE) * sin(PI * t) * loudness
				at += Sfx.vary(0.155, 0.3) if Sfx.chance(0.7) else Sfx.vary(1.25, 0.35)
		return Sfx.loop(samples, 0.17))


## O mundo ouvido debaixo da água (laço).
static func underwater() -> AudioStreamWAV:
	return Sfx.one_of("underwater", 1, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(4.4)
		Sfx.hiss(samples, 0.0, 4.4, 30.0, 170.0, 0.3, 0.0, 0.0)
		samples = Sfx.seamless(samples, 0.4)
		# Uma nota grave que incha devagar, fechada nos quatro segundos.
		for i in samples.size():
			var t := float(i) / samples.size()
			samples[i] += sin(TAU * 192.0 * t) * 0.14 * (0.7 + 0.3 * sin(TAU * 2.0 * t))
		return Sfx.loop(samples, 0.43))


## O sininho do altar, o mesmo de antes.
static func altar_bell() -> AudioStreamWAV:
	return DollEyesSound.altar_bell()
