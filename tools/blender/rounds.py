"""Modela o que só as rodadas usam e exporta assets/furniture/*.glb.

Uso: blender --background --factory-startup --python tools/blender/rounds.py -- [pasta de fotos]

Mesmas regras de furniture.py, de onde vêm o Kit, as cores e a exportação.
"""
import math
import sys
from pathlib import Path

from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from furniture import arc, main  # noqa: E402

TAU = math.tau


def salt_cup(kit):
    """Copo de chá sem alça. A água, que baixa a cada gole, é de scripts/rounds/water.gd."""
    outside = [(.020, 0), (.022, .001), (.0225, .006), (.029, .012), (.0345, .035), (.036, .062), (.0365, .084), (.0355, .0865)]
    inside = [(.0335, .085), (.0325, .062), (.030, .035), (.022, .014), (.002, .012)]
    kit.lathe("Ceramic", (0, 0, 0), outside + inside, sides=36)
    for z, r in ((.070, .0362), (.074, .0363)):
        kit.tube("BookBlue", [(math.cos(k * TAU / 36) * r, math.sin(k * TAU / 36) * r, z) for k in range(36)], .0007, 5, True)


def thread_seal(kit):
    """Linha vermelha passada na frente do armário, de um puxador ao outro."""
    ends = [((-.50, .52), (.50, 1.42)), ((-.50, 1.38), (.50, .60)), ((-.50, .98), (.50, 1.02)), ((-.50, 1.05), (.50, .80)), ((-.50, .74), (.50, 1.20))]
    for (x0, z0), (x1, z1) in ends:
        kit.tube("Red", arc((x0, -.384, z0), (x1, -.384, z1), kit.rng.uniform(.01, .05)), .0028, 6)
    for i in range(7):
        turn = kit.rng.uniform(0, TAU)
        ring = [Vector((math.cos(k * TAU / 14 + turn) * .020, -.392 + math.sin(k * TAU / 14 * 2 + i) * .006, .985 + math.sin(k * TAU / 14 + turn) * (.010 + i * .002))) for k in range(14)]
        kit.tube("Red", ring, .0028, 6, True)
    for x, length in ((-.012, .34), (.010, .22)):
        kit.tube("Red", [(x, -.392, .98), (x * 1.6, -.398, .98 - length * .5), (x * 2.4, -.394, .98 - length)], .0026, 6)


if __name__ == "__main__":
    main([salt_cup, thread_seal], {"salt_cup": (.3, .04), "thread_seal": (2.4, .95)})
