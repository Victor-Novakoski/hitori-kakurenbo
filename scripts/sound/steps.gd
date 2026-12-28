class_name StepSounds
## Passos, pelo chão e por quem pisa. Os do jogador são de meia, curtos e baixos; os
## dela, descalços e molhados: o pé bate, gruda e descola. O chão diz onde ela está.

enum Floor { TATAMI, WOOD, TILE, EARTH }

const VERSIONS := 4


## O chão da casa em [param at], como em tools/build_scenes.gd.
static func floor_at(at: Vector3) -> Floor:
	var far := maxf(absf(at.x), absf(at.z))
	if far < 3.0:
		return Floor.EARTH
	if far < 4.3:
		return Floor.WOOD
	if at.z < -4.3 and absf(at.x) > 4.3:
		return Floor.TILE
	if (at.z < -4.3 and at.x > 0.0) or (at.z > 4.3 and at.x > 4.3):
		return Floor.WOOD
	return Floor.TATAMI


static func step(ground: Floor, is_hers := false) -> AudioStreamWAV:
	return Sfx.one_of("step_%d_%s" % [ground, is_hers], VERSIONS, _hers.bind(ground) if is_hers else _yours.bind(ground))


## Calcanhar e, logo depois, a ponta do pé.
static func _yours(ground: Floor) -> AudioStreamWAV:
	# Mais curto que o intervalo entre dois passos andando.
	var samples := Sfx._buffer(0.36)
	var size := Sfx.vary(1.0, 0.07)
	var toe := Sfx.vary(0.085, 0.15)
	match ground:
		Floor.TATAMI:
			Sfx.strike(samples, 0.0, [[78.0, 38.0, 0.7], [132.0, 50.0, 0.45], [215.0, 65.0, 0.2]], size)
			Sfx.hiss(samples, 0.0, 0.12, 110.0, 900.0, 0.8, 0.004, 34.0)
			Sfx.hiss(samples, toe, 0.12, 110.0, 1000.0, 0.4, 0.008, 34.0)
			# A palha cede.
			Sfx.brush(samples, 0.02, 0.24, 1100.0, 4200.0, 0.2, 0.3)
			return Sfx.finish(samples, 0.5, 0.002)
		Floor.WOOD:
			Sfx.strike(samples, 0.0, [[84.0, 30.0, 0.7], [168.0, 38.0, 0.65], [272.0, 52.0, 0.5], [455.0, 80.0, 0.3]], size)
			Sfx.strike(samples, toe, [[176.0, 45.0, 0.3], [310.0, 65.0, 0.2]], size)
			Sfx.hiss(samples, 0.0, 0.07, 200.0, 1800.0, 0.5, 0.002, 60.0)
			if Sfx.chance(0.35):
				Sfx.groan(samples, 0.06, 0.2, Sfx.vary(520.0, 0.15), 0.11, 60.0)
			return Sfx.finish(samples, 0.88, 0.001)
		Floor.TILE:
			Sfx.strike(samples, 0.0, [[104.0, 60.0, 0.6], [330.0, 80.0, 0.3], [910.0, 120.0, 0.14]], size)
			Sfx.hiss(samples, 0.0, 0.06, 350.0, 3000.0, 0.65, 0.001, 75.0)
			Sfx.hiss(samples, toe, 0.06, 500.0, 3400.0, 0.4, 0.002, 75.0)
			return Sfx.finish(samples, 0.58, 0.001)
	# Terra fofa: o peso afunda sem nota nenhuma, e a terra cede debaixo da sola.
	Sfx.hiss(samples, 0.0, 0.2, 50.0, 330.0 * size, 1.6, 0.008, 22.0)
	Sfx.brush(samples, 0.01, 0.2, 250.0, 1300.0 * size, 0.5, 0.25)
	Sfx.brush(samples, toe, 0.2, 350.0, 1900.0 * size, 0.32, 0.35)
	return Sfx.finish(samples, 0.55, 0.004)


static func _hers(ground: Floor) -> AudioStreamWAV:
	var samples := Sfx._buffer(0.55)
	var size := Sfx.vary(1.0, 0.06)
	var boom: Array = {
		Floor.TATAMI: [[66.0, 24.0, 0.9], [118.0, 34.0, 0.4]],
		Floor.WOOD: [[72.0, 19.0, 1.0], [143.0, 26.0, 0.6], [236.0, 36.0, 0.32], [390.0, 60.0, 0.16]],
		Floor.TILE: [[82.0, 34.0, 0.7], [290.0, 60.0, 0.25], [840.0, 90.0, 0.1]],
		Floor.EARTH: [[62.0, 34.0, 0.9]],
	}[ground]
	var slap: float = {Floor.TATAMI: 0.35, Floor.WOOD: 0.5, Floor.TILE: 0.55, Floor.EARTH: 0.3}[ground]
	Sfx.strike(samples, 0.0, boom, size)
	Sfx.hiss(samples, 0.0, 0.09, 250.0, 1900.0, slap, 0.002, 48.0)
	# A sola molhada descola, e uma gota cai.
	var peel := Sfx.vary(0.17, 0.12)
	Sfx.brush(samples, peel, 0.09, 700.0, 3200.0, slap * 0.34, 0.75)
	Sfx.drop(samples, peel + 0.08, Sfx.vary(620.0, 0.25), 0.09, 60.0)
	Sfx.drop(samples, peel + Sfx.vary(0.16, 0.2), Sfx.vary(840.0, 0.25), 0.05, 70.0)
	if ground == Floor.WOOD and Sfx.chance(0.5):
		Sfx.groan(samples, 0.1, 0.26, Sfx.vary(330.0, 0.12), 0.13, 42.0)
	return Sfx.finish(samples, 0.8, 0.001)
