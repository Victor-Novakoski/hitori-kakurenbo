class_name DollEyesSound
## Os sons do capítulo 5, gerados por código com as peças de Sfx: o passo de pano, a
## vida dos pais ouvida de longe e o tempo lá fora. O que a casa já tem (porta,
## madeira, vento) vem dela.

const Night := preload("res://scripts/sound/night_2007.gd")


## Os passos de pano, sorteados a cada um: nunca o mesmo duas vezes seguidas.
static func cloth_steps() -> AudioStreamRandomizer:
	var steps := AudioStreamRandomizer.new()
	for i in 4:
		steps.add_stream(-1, cloth_step())
	return steps


## Pé de pano cheio de arroz: abafado, sem salto e sem madeira.
static func cloth_step() -> AudioStreamWAV:
	return Sfx.one_of("c5_step", 4, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(0.32)
		Sfx.strike(samples, 0.0, [[58.0, 38.0, 0.5], [115.0, 55.0, 0.2]], Sfx.vary(1.0, 0.08))
		Sfx.hiss(samples, 0.0, 0.2, 60.0, 700.0, 0.6, 0.004, 20.0)
		Sfx.grains(samples, 0.05, 0.1, 25, 700.0, 3000.0, 500.0, 0.2)
		return Sfx.finish(samples, 0.55, 0.002))


## Máquina de costura de pedal: a agulha bate e a correia gira.
static func sewing_machine() -> AudioStreamWAV:
	return Sfx.one_of("sewing_machine", 1, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(2.7)
		Sfx.hiss(samples, 0.0, 2.7, 80.0, 1200.0, 0.06, 0.0, 0.0)
		samples = Sfx.seamless(samples, 0.3)
		# Vinte pontos e duas pedaladas fecham o laço.
		for stitch in 20:
			var pedal := 0.6 + 0.4 * sin(TAU * stitch / 10.0)
			Sfx.strike(samples, stitch * 0.12, [[520.0, 95.0, 0.5 * pedal], [1330.0, 110.0, 0.3 * pedal], [170.0, 70.0, 0.3 * pedal]])
		for i in samples.size():
			samples[i] += 0.04 * sin(TAU * 50.0 * i / Sfx.RATE)
		return Sfx.loop(samples, 0.48))


## Porta de correr no trilho, com a batida no fim.
static func sliding_door() -> AudioStreamWAV:
	return Night.sliding_door(0.9, true)


## O sino do altar: um toque só, comprido. Senos exatos, para o batimento ser lento.
static func altar_bell() -> AudioStreamWAV:
	return Sfx.one_of("altar_bell", 1, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(4.5)
		for part: Array in [[1046.0, 0.22, 0.9], [1049.0, 0.18, 0.9], [2790.0, 0.10, 2.4], [5200.0, 0.05, 6.0]]:
			for i in samples.size():
				var t := float(i) / Sfx.RATE
				samples[i] += sin(TAU * part[0] * t) * part[1] * exp(-t * part[2])
		return Sfx.finish(samples, 0.45, 0.003, 0.5))


## Xícara no assoalho: a batida e os cacos que ainda andam.
static func cup_break() -> AudioStreamWAV:
	return Sfx.one_of("cup_break", 1, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(1.2)
		Sfx.hiss(samples, 0.0, 0.05, 900.0, 5000.0, 0.5, 0.001, 110.0)
		for hit in 9:
			var at := 0.0 if hit == 0 else Sfx.vary(0.29, 0.9)
			var pitch := Sfx.vary(3000.0, 0.35)
			var loud := 1.0 if hit == 0 else Sfx.vary(0.26, 0.5)
			Sfx.strike(samples, at, [[pitch, 45.0, loud], [pitch * 1.63, 60.0, loud * 0.5]])
		return Sfx.finish(samples, 0.7, 0.001))


## Madeira que estala, como porta de armário que alguém encostou.
static func wood_creak() -> AudioStreamWAV:
	return RoundSounds.creak()


## Fita soltando da parede, e o papel que vem junto.
static func tape() -> AudioStreamWAV:
	return Sfx.one_of("tape", 3, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(0.7)
		Sfx.brush(samples, 0.0, 0.38, 600.0, 3500.0, 0.25, 0.6)
		# A cola solta aos trancos.
		Sfx.grains(samples, 0.01, 0.33, 110, 1200.0, 4800.0, 650.0, 0.8)
		Sfx.brush(samples, 0.2, 0.5, 300.0, 1600.0, 0.15, 0.3)
		return Sfx.finish(samples, 0.65, 0.003))


## Pingo na água da banheira.
static func drip() -> AudioStreamWAV:
	return Sfx.one_of("drip", 4, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(0.4)
		Sfx.drop(samples, 0.0, Sfx.vary(640.0, 0.2), 1.0, 24.0)
		return Sfx.finish(samples, 0.4, 0.001))


## Noite de abril: dois grilos longe, um de cada vez.
static func crickets() -> AudioStreamWAV:
	return Sfx.one_of("crickets", 1, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(4.0)
		for beat in 4:
			for pulse in 7:
				HouseSounds._chirp(samples, beat + pulse / 14.0, 4200.0, 0.10)
		for beat in 2:
			for pulse in 8:
				HouseSounds._chirp(samples, 1.4 + 2.0 * beat + pulse / 11.0, 3650.0, 0.07)
		return Sfx.loop(samples, 0.16))


## Verão: cigarras, uma parede de som que incha e murcha.
static func cicadas() -> AudioStreamWAV:
	return Sfx.one_of("cicadas", 1, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(4.4)
		Sfx.hiss(samples, 0.0, 4.4, 3500.0, 8000.0, 0.15, 0.0, 0.0)
		samples = Sfx.seamless(samples, 0.4)
		for i in samples.size():
			var t := float(i) / samples.size()
			var saw := 0.5 + 0.5 * sin(TAU * 248.0 * t)
			samples[i] = (samples[i] + 0.09 * sin(TAU * 15600.0 * t)) * saw * (0.55 + 0.45 * sin(TAU * t))
		return Sfx.loop(samples, 0.22))


## Outono: chuva no jardim.
static func rain() -> AudioStreamWAV:
	return Sfx.one_of("rain", 1, func() -> AudioStreamWAV:
		var samples := Sfx._buffer(4.4)
		Sfx.hiss(samples, 0.0, 4.4, 300.0, 2200.0, 0.09, 0.0, 0.0)
		Sfx.grains(samples, 0.0, 4.38, 700, 800.0, 3500.0, 420.0, 0.45)
		return Sfx.loop(Sfx.seamless(samples, 0.4), 0.33))


## Inverno e depois: o vento da casa.
static func wind() -> AudioStreamWAV:
	return HouseSounds.wind()
