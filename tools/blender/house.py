"""Modela o que só a casa japonesa tem e exporta assets/furniture/*.glb.

Uso: blender --background --factory-startup --python tools/blender/house.py -- [pasta de fotos]

Mesmas regras de furniture.py, de onde vêm o Kit, as cores e a exportação. As medidas
da casa estão em tools/house_plan.gd.
"""
import math
import sys
from pathlib import Path

from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from furniture import main  # noqa: E402
from props import cloth, ring, shell  # noqa: E402

TAU = math.tau


def slat_door(kit):
    """Folha de correr do armário embutido, de 0,91 x 1,78 m. Origem embaixo, no meio.

    Ripas na medida e na altura das do guarda-roupa: é por elas que se espia.
    """
    top = 1.78
    for x in (-.43, .43):
        kit.box("Wood", (x, 0, top / 2), (.05, .028, top), .005)
    for z, tall in ((.022, .044), (top - .02, .04)):
        kit.box("Wood", (0, 0, z), (.82, .028, tall), .004)
    for i in range(13):
        lean = .22 + kit.rng.uniform(-.05, .05)
        slip = kit.rng.uniform(-.004, .004)
        roll = kit.rng.uniform(-.003, .003)
        if i == 4:  # uma ripa soltou de um lado
            roll = .015
        kit.box("Wood", (0, .002, .08 + i * .135 + slip), (.815, .012, .062), .004, (lean, roll, 0))
    # Puxador: uma cavidade de ferro no montante.
    kit.box("Iron", (-.43, -.0145, .92), (.030, .004, .085), .001)
    kit.box("Dark", (-.43, -.0165, .92), (.018, .002, .066), 0)


def ofuro_deep(kit):
    """Ofurô de 1,25 x 0,95 m por fora e borda em z=.50. A água fica em house_plan.gd."""
    long_side, deep, rim = .625, .475, .50

    def staves(center, length, axis):
        count = round(length / .115)
        for i in range(count):
            offset = -length / 2 + (i + .5) * length / count
            height = rim - .03
            spot = (center[0] + offset, center[1], height / 2) if axis == "X" else (center[0], center[1] + offset, height / 2)
            size = (length / count - .003, .042 + kit.rng.uniform(-.003, .003), height)
            kit.box("PaleWood", spot, size if axis == "X" else (size[1], size[0], height), .005)

    staves((0, -deep + .030), long_side * 2, "X")
    staves((0, deep - .026), long_side * 2, "X")
    staves((long_side - .030, 0), deep * 2 - .11, "Y")
    staves((-long_side + .026, 0), deep * 2 - .11, "Y")
    kit.box("PaleWood", (0, -deep + .035, rim - .015), (long_side * 2 + .01, .08, .03), .008)
    kit.box("PaleWood", (0, deep - .035, rim - .015), (long_side * 2, .075, .03), .008)
    for x in (long_side - .035, -long_side + .035):
        kit.box("PaleWood", (x, 0, rim - .0155), (.075, deep * 2 - .155, .029), .008)
    kit.box("Dark", (0, 0, .02), (long_side * 2 - .1, deep * 2 - .1, .02), 0)
    for z in (.11, .38):  # cintas de cobre escurecido
        kit.box("Iron", (0, -deep + .006, z), (long_side * 2 + .006, .006, .022), .001)
        for s in (-1, 1):
            kit.box("Iron", (s * (long_side - .006), 0, z), (.006, deep * 2, .022), .001)
    # Torneira na parede, pingando sobre a água.
    wall = .485
    kit.tube("Steel", [(-.28, wall, .80), (-.28, wall - .10, .805), (-.28, wall - .16, .795), (-.28, wall - .19, .76), (-.28, wall - .195, .725)], [.013, .013, .0125, .012, .0125], 12)
    for x in (-.36, -.20):
        kit.lathe("Steel", (x, wall, .80), [(.024, 0), (.022, .008), (.010, .012), (.010, .035), (.002, .036)], "Y", 18)
        kit.box("Steel", (x, wall - .05, .80), (.060, .012, .012), .004)
        kit.box("Steel", (x, wall - .05, .80), (.012, .012, .060), .004)
    # Tampas encostadas na parede, balde e banquinho.
    for i in range(3):
        kit.box("PaleWood", (.70 + i * .125, .425 - i * .004, .45), (.117, .022, .90), .005, (-.11, kit.rng.uniform(-.015, .015), 0))
        for z in (.15, .74):
            kit.box("PaleWood", (.70 + i * .125, .403 - i * .004 + (z - .45) * .11, z), (.105, .018, .035), .004, (-.11, 0, 0))
    kit.lathe("PaleWood", (.86, -.02, 0), [(.095, 0), (.112, .15), (.112, .155), (.103, .155), (.09, .02), (.002, .02)])
    for z, r in ((.03, .0985), (.115, .1085)):
        kit.lathe("Iron", (.86, -.02, z), [(r, 0), (r + .003, .002), (r + .004, .012), (r + .001, .014)])
    kit.box("PaleWood", (.85, -.36, .185), (.27, .19, .025), .006, (0, 0, .3))
    for s in (-1, 1):
        kit.box("PaleWood", (.85 + s * .095 * math.cos(.3), -.36 + s * .095 * math.sin(.3), .087), (.022, .17, .174), .005, (0, 0, .3))


def clothesline_small(kit):
    """Um varal de 1,72 m, de parede a parede: um lençol, um vestido e meias."""
    half = .86

    def rope(x):
        return 1.98 - .045 * (1 - (x / half) ** 2)

    def peg(x):
        z = rope(x)
        for s in (-1, 1):
            kit.box("PaleWood", (x, s * .008, z - .012), (.011, .007, .078), .002, (s * .10, 0, kit.rng.uniform(-.1, .1)))
        kit.tube("Steel", [(x - .007, 0, z + .004), (x + .007, 0, z + .004)], .006, 6)

    kit.tube("Linen", [(x / 10 * half, 0, rope(x / 10 * half)) for x in range(-10, 11)], .0045, 6)
    for s in (-1, 1):
        kit.lathe("Iron", (s * (half - .005), 0, 1.98), [(.022, -.006), (.022, .002), (.006, .004), (.006, .02), (.002, .02)], "X", 12)

    left, width, low = -.70, .56, .48
    pins = [left + width * t for t in (.04, .5, .96)]
    total = .30 + rope(left + width / 2) - low

    def sheet(u, v):
        x = left + u * width
        sag = min(abs(x - p) for p in pins) / width
        top = rope(x) + .005 - sag * .12
        run = v * total - .30  # atrás do varal, por cima e na frente
        drop = abs(run)
        fold = .5 + .5 * math.sin(u * 15 + 1 + .8 * math.sin(u * 5) + drop * .5)
        fine = .5 + .5 * math.sin(u * 33 + 3)
        out = min(drop / .10, 1) * .007 + min(drop, 1.2) * (.045 * fold + .010 * fine)
        side = 1 if run < 0 else -1
        return Vector((x - (u - .5) * .06 * drop, side * min(out, .06), top - drop + .025 * math.sin(u * 5) * v))
    cloth(kit, "Linen", sheet, 48, 26)
    for p in pins:
        peg(p)

    # Vestido de criança, na outra ponta.
    x, top = .63, rope(.63)
    loops = [ring(rx, ry, top - down, wave, 9, 48, x) for down, rx, ry, wave in ((.02, .115, .012, 0), (.06, .122, .020, 0), (.17, .110, .030, .02), (.30, .102, .032, .03), (.33, .105, .036, .05), (.45, .135, .046, .10), (.60, .165, .054, .14), (.72, .185, .060, .16))]
    shell(kit, "FadedRed", loops)
    for s in (-1, 1):
        shell(kit, "FadedRed", [[Vector((x + s * (.102 + t * .070), math.cos(k * TAU / 14) * (.020 + .012 * t), top - .062 - t * .085 + math.sin(k * TAU / 14) * (.045 + .014 * t))) for k in range(14)] for t in (0, .35, .7, 1)], .003)
        peg(x + s * .085)
    # Uma meia sozinha.
    sx, length = .30, .15
    z = rope(sx)
    kit.tube("Linen", [(sx, 0, z), (sx + .002, -.002, z - length * .6), (sx + .004, -.006, z - length), (sx + .01, -.03, z - length - .025), (sx + .012, -.075, z - length - .035), (sx + .012, -.09, z - length - .035)], [.021, .020, .020, .021, .017, .008], 10)
    peg(sx)


if __name__ == "__main__":
    main([slat_door, ofuro_deep, clothesline_small], {"slat_door": (2.6, .9), "ofuro_deep": (2.4, .35), "clothesline_small": (2.8, 1.2)})
