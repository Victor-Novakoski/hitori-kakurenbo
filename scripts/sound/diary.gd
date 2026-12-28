class_name DiarySound
## Papel e luminária, gerados por código como em Sfx.


## Folha sendo pega ou virada: um chiado que incha e estala.
static func paper(seconds := 0.5) -> AudioStreamWAV:
	var samples := Sfx._buffer(seconds)
	var low := 0.0
	var crackle := 0.0
	for i in samples.size():
		var t := float(i) / samples.size()
		var noise := randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.5)
		crackle = randf_range(0.5, 1.0) if randf() < 0.004 else crackle * 0.985
		samples[i] = (noise - low) * sin(PI * t) * (0.10 + 0.45 * crackle)
	return Sfx._to_wav(samples)


## Interruptor pequeno: dois cliques secos.
static func lamp_switch() -> AudioStreamWAV:
	var samples := Sfx._buffer(0.12)
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		for at: float in [0.0, 0.055]:
			if t >= at:
				samples[i] += (sin(TAU * 1700.0 * t) * 0.3 + randf_range(-0.3, 0.3)) * exp(-(t - at) * 260.0)
	return Sfx._to_wav(samples)
