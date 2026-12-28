extends RefCounted
## Sons da casa em 2007, gerados por código como os de Sfx: o que faz barulho numa
## casa com gente e vai parando, um por um.


static func clock() -> AudioStreamWAV:
	var samples := Sfx._buffer(2.0)
	for beat in 2:
		var start := beat * Sfx.RATE
		var pitch := 1900.0 if beat == 0 else 1500.0
		for i in 1200:
			var t := float(i) / Sfx.RATE
			samples[start + i] = (sin(TAU * pitch * t) * 0.35 + randf_range(-0.2, 0.2)) * exp(-t * 190.0)
	return _loop(samples)


## Motor da geladeira: grave, com um chocalho leve.
static func fridge() -> AudioStreamWAV:
	var samples := Sfx._buffer(2.0)
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		samples[i] = (sin(TAU * 60.0 * t) + 0.5 * sin(TAU * 120.0 * t) + 0.18 * sin(TAU * 180.0 * t)) * (0.2 + 0.02 * sin(TAU * 7.0 * t))
	return _loop(samples)


## Sapos do arrozal, ao longe. É abril.
static func frogs() -> AudioStreamWAV:
	var samples := Sfx._buffer(6.0)
	for frog in 7:
		var pitch := randf_range(900.0, 1700.0)
		var from := randf_range(0.0, 2.5)
		var loudness := randf_range(0.05, 0.16)
		for call_number in randi_range(5, 9):
			var start := int((from + call_number * randf_range(0.30, 0.36)) * Sfx.RATE)
			for i in 3000:
				var t := float(i) / Sfx.RATE
				var pulse := 0.5 + 0.5 * sin(TAU * 42.0 * t)
				samples[(start + i) % samples.size()] += sin(TAU * pitch * t) * pulse * sin(PI * i / 3000.0) * loudness
	return _loop(samples)


## Sapatinho de sola dura correndo na madeira.
static func small_shoe() -> AudioStreamWAV:
	var samples := Sfx._buffer(0.16)
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		samples[i] = (sin(TAU * 520.0 * t) * 0.4 + sin(TAU * 240.0 * t) * 0.4) * exp(-t * 55.0) + randf_range(-0.25, 0.25) * exp(-t * 200.0)
	return Sfx._to_wav(samples)


static func cloth() -> AudioStreamWAV:
	var samples := Sfx._buffer(0.5)
	var low := 0.0
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		low = lerpf(low, randf_range(-1.0, 1.0), 0.4)
		samples[i] = low * sin(PI * t / 0.5) * (0.5 + 0.5 * sin(TAU * 9.0 * t)) * 0.35
	return Sfx._to_wav(samples)


## Linha passando pelo pano.
static func thread() -> AudioStreamWAV:
	var samples := Sfx._buffer(0.7)
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		var rasp := randf_range(-1.0, 1.0) * (0.4 + 0.6 * absf(sin(TAU * (22.0 + 26.0 * t) * t)))
		samples[i] = rasp * sin(PI * t / 0.7) * 0.16 + sin(TAU * 130.0 * t) * exp(-t * 60.0) * 0.4
	return Sfx._to_wav(samples)


static func water() -> AudioStreamWAV:
	var samples := Sfx._buffer(1.6)
	for drop in 26:
		var start := int(pow(randf(), 1.6) * 1.35 * Sfx.RATE)
		var pitch := randf_range(320.0, 950.0)
		var loudness := randf_range(0.05, 0.2)
		for i in 3500:
			var t := float(i) / Sfx.RATE
			samples[start + i] += sin(TAU * (pitch + 900.0 * t) * t) * exp(-t * 32.0) * loudness
	return Sfx._to_wav(samples)


## Porta de correr. [param shut] acrescenta a batida no batente.
static func sliding_door(seconds: float, shut: bool) -> AudioStreamWAV:
	var samples := Sfx._buffer(seconds + 0.4)
	var low := 0.0
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		low = lerpf(low, randf_range(-1.0, 1.0), 0.09)
		if t < seconds:
			samples[i] = low * (0.75 + 0.25 * sin(TAU * 13.0 * t)) * minf(t * 8.0, 1.0) * 0.8
		elif shut:
			var after := t - seconds
			samples[i] = (sin(TAU * 105.0 * after) + 0.4 * sin(TAU * 260.0 * after)) * exp(-after * 24.0) * 0.6
	return Sfx._to_wav(samples)


## Telefone chamando do outro lado.
static func ringback() -> AudioStreamWAV:
	var samples := Sfx._buffer(6.0)
	for i in samples.size():
		var t := float(i) / Sfx.RATE
		var on := 1.0 if fmod(t, 3.0) < 1.0 else 0.0
		samples[i] = sin(TAU * 400.0 * t) * (0.6 + 0.4 * sin(TAU * 16.0 * t)) * on * 0.16
	return Sfx._to_wav(samples)


static func _loop(samples: PackedFloat32Array) -> AudioStreamWAV:
	var stream := Sfx._to_wav(samples)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = samples.size()
	return stream
