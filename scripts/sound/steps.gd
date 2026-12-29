class_name StepSounds
## Passos, pelo chão e por quem pisa. Os do jogador são de meia, curtos e baixos; os
## dela, descalços e molhados. O chão diz onde ela está.
##
## São gravações, em assets/steps/: origem, licença e tratamento em assets/steps/origem.md.

enum Floor { TATAMI, WOOD, TILE, EARTH }

const VERSIONS := 8
const NAMES := {Floor.TATAMI: "tatami", Floor.WOOD: "wood", Floor.TILE: "tile", Floor.EARTH: "earth"}


static func step(ground: Floor, is_hers := false) -> AudioStreamWAV:
	var name := "%s_%s" % ["hers" if is_hers else "yours", NAMES[ground]]
	return Sfx.recorded("step_" + name, VERSIONS, "res://assets/steps/%s_%%d.wav" % name)
