class_name Sfx
## Sons de teste gerados por código. Serão trocados por gravações na arte final.

const RATE := 22050


static func tv_static() -> AudioStreamWAV:
	var samples := _buffer(2.0)
	for i in samples.size():
		samples[i] = randf_range(-0.35, 0.35)
	var stream := _to_wav(samples)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = samples.size()
	return stream


static func footstep() -> AudioStreamWAV:
	var samples := _buffer(0.45)
	var low := 0.0
	for i in samples.size():
		var t := float(i) / RATE
		low = lerpf(low, randf_range(-1.0, 1.0), 0.12)
		var thump := sin(TAU * 72.0 * t) * exp(-t * 26.0)
		var wet := low * exp(-t * 14.0) * 0.7
		var creak := sin(TAU * (310.0 + 60.0 * sin(t * 40.0)) * t) * exp(-absf(t - 0.16) * 30.0) * 0.12
		samples[i] = (thump + wet + creak) * 0.8
	return _to_wav(samples)


static func knock() -> AudioStreamWAV:
	var samples := _buffer(0.3)
	for i in samples.size():
		var t := float(i) / RATE
		var wood := sin(TAU * 190.0 * t) + 0.5 * sin(TAU * 410.0 * t)
		samples[i] = wood * exp(-t * 32.0) * 0.6 + randf_range(-0.3, 0.3) * exp(-t * 160.0)
	return _to_wav(samples)


static func rice() -> AudioStreamWAV:
	var samples := _buffer(1.1)
	for grain in 14:
		var start := int(randf_range(0.0, 0.85) * RATE)
		var pitch := randf_range(2200.0, 3800.0)
		for i in 500:
			var t := float(i) / RATE
			samples[start + i] += sin(TAU * pitch * t) * exp(-t * 420.0) * 0.3
	return _to_wav(samples)


static func breath() -> AudioStreamWAV:
	var samples := _buffer(3.6)
	var low := 0.0
	for i in samples.size():
		var t := float(i) / RATE
		low = lerpf(low, randf_range(-1.0, 1.0), 0.22)
		var inhale := exp(-pow((t - 0.8) * 2.6, 2.0))
		var exhale := exp(-pow((t - 2.3) * 2.0, 2.0)) * 0.7
		samples[i] = low * (inhale + exhale) * 0.35
	var stream := _to_wav(samples)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = samples.size()
	return stream


static func sting() -> AudioStreamWAV:
	var samples := _buffer(1.8)
	for i in samples.size():
		var t := float(i) / RATE
		var tone := 0.0
		for freq: float in [233.0, 247.0, 698.0, 741.0, 1109.0]:
			tone += sin(TAU * (freq - 18.0 * t) * t)
		var hit := randf_range(-1.0, 1.0) * exp(-t * 18.0)
		samples[i] = clampf(tone * 0.16 * exp(-t * 2.4) + hit * 0.5, -0.9, 0.9)
	return _to_wav(samples)


static func drone() -> AudioStreamWAV:
	var samples := _buffer(4.0)
	for i in samples.size():
		var t := float(i) / RATE
		samples[i] = (sin(TAU * 41.0 * t) + sin(TAU * 43.5 * t) + 0.4 * sin(TAU * 87.0 * t)) * 0.28
	var stream := _to_wav(samples)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = samples.size()
	return stream


static func key_click() -> AudioStreamWAV:
	var samples := _buffer(0.04)
	for i in samples.size():
		samples[i] = randf_range(-0.5, 0.5) * exp(-float(i) / RATE * 160.0)
	return _to_wav(samples)


static func ping() -> AudioStreamWAV:
	var samples := _buffer(1.2)
	for i in samples.size():
		var t := float(i) / RATE
		samples[i] = (sin(TAU * 880.0 * t) * exp(-t * 5.0) + sin(TAU * 660.0 * maxf(t - 0.14, 0.0)) * exp(-maxf(t - 0.14, 0.0) * 5.0)) * 0.3
	return _to_wav(samples)


## Lâmina entrando em pano cheio de arroz.
static func stab() -> AudioStreamWAV:
	var samples := _buffer(0.5)
	var low := 0.0
	for i in samples.size():
		var t := float(i) / RATE
		low = lerpf(low, randf_range(-1.0, 1.0), 0.35)
		var grit := randf_range(-1.0, 1.0) if randf() < 0.12 else 0.0
		samples[i] = low * exp(-t * 16.0) * 0.8 + grit * exp(-t * 9.0) * 0.35
	return _to_wav(samples)


static func _buffer(seconds: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(seconds * RATE))
	return samples


static func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	return stream
