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


def house_roof(kit):
    """Telhado de quatro águas da casa toda, já no lugar: a origem é a da casa.

    Telha de barro em fileiras, cumeeira alta e caibros à vista embaixo do beiral. O
    forro do beiral, que faz sombra, é de house_plan.gd.
    """
    ku, pitch, low, over = .91, .42, 2.53, .95
    west, east, north, south = -2 * ku - over, 14 * ku + over - .2, 6 * ku + over, -5 * ku - over
    run = (north - south) / 2
    middle, high = (north + south) / 2, low + run * pitch
    corners = [(west, south), (east, south), (east, north), (west, north)]
    ridge = [(west + run, middle), (east - run, middle)]

    top = [Vector((*ridge[0], high)), Vector((*ridge[1], high)), Vector((*ridge[1], high)), Vector((*ridge[0], high))]
    kit.loft("RoofTile", [[Vector((x, y, low)) for x, y in corners], top], smooth=False)
    kit.loft("Wood", [[Vector((x, y, z)) for x, y in corners] for z in (low - .10, low + .005)], smooth=False)

    def column(start, way, length):
        """Uma fileira de telhas, do beiral para cima."""
        if length < .15:
            return
        a = Vector((start[0], start[1], low + .015))
        b = Vector((start[0] + way[0] * length, start[1] + way[1] * length, low + length * pitch + .015))
        kit.tube("RoofTile", [a - Vector((way[0], way[1], 0)) * .03, b], .058, 6)
    step = .28
    for i in range(1, int((east - west) / step) + 1):
        x = west + i * step
        length = min(x - west, east - x, run)
        column((x, south), (0, 1), length)
        column((x, north), (0, -1), length)
    for i in range(1, int((north - south) / step) + 1):
        y = south + i * step
        length = min(y - south, north - y)
        column((west, y), (1, 0), length)
        column((east, y), (-1, 0), length)
    # O degrau de cada fiada.
    lean = math.atan(pitch)
    rows = int(run / .34)
    for k in range(1, rows):
        d = k * run / rows
        z = low + d * pitch + .012
        wide, deep = east - west - 2 * d, north - south - 2 * d
        for s, y in ((1, south + d), (-1, north - d)):
            kit.box("RoofTile", ((west + east) / 2, y, z), (wide, .05, .035), 0, (s * lean, 0, 0))
        for s, x in ((-1, west + d), (1, east - d)):
            kit.box("RoofTile", (x, middle, z), (.05, deep, .035), 0, (0, s * lean, 0))
    # Cumeeira e espigões, com a peça grande na ponta.
    for tall, thick in ((.05, .30), (.15, .22), (.25, .16)):
        kit.box("RoofTile", ((ridge[0][0] + ridge[1][0]) / 2, middle, high + tall), (ridge[1][0] - ridge[0][0] + .3, thick, .09), .01)
    kit.tube("RoofTile", [(ridge[0][0] - .16, middle, high + .33), (ridge[1][0] + .16, middle, high + .33)], .075, 8)
    for i, (x, y) in enumerate(corners):
        end = ridge[0] if x == west else ridge[1]
        kit.tube("RoofTile", [(x, y, low + .07), (*end, high + .08)], .10, 8)
        kit.lathe("RoofTile", (x, y, low + .02), [(.10, 0), (.13, .08), (.10, .20), (.03, .27)], sides=10)
    for x, s in ((ridge[0][0] - .2, -1), (ridge[1][0] + .2, 1)):
        kit.box("RoofTile", (x, middle, high + .22), (.09, .36, .46), .03)
        kit.tube("RoofTile", [(x, middle, high + .40), (x + s * .05, middle, high + .58), (x + s * .14, middle, high + .68)], [.06, .04, .012], 6)
    # Caibros, só onde se passa por baixo.
    for i in range(int((east - west) / .455)):
        x = west + .25 + i * .455
        kit.box("Wood", (x, south + over / 2 + .03, low - .15), (.05, over - .05, .07), 0)
        kit.box("Wood", (x, north - over / 2 - .03, low - .15), (.05, over - .05, .07), 0)
    # Os dois sanitários: um puxado cada um, com a telha correndo para fora.
    for x0, x1, y0, y1 in ((14 * ku + .3, 15.6 * ku + .3, -3 * ku - .3, -2 * ku + .3), (-2.5 * ku - .3, -1 * ku - .2, -6.5 * ku - .3, -5 * ku - .4)):
        z0, z1 = 2.50, 2.50 + .22
        if x0 > 0:
            kit.loft("RoofTile", [[Vector((x0, y, z1)), Vector((x1, y, z0)), Vector((x1, y, z0 - .06)), Vector((x0, y, z0 - .06))] for y in (y0, y1)], smooth=False)
            for i in range(int((y1 - y0) / step)):
                y = y0 + .14 + i * step
                kit.tube("RoofTile", [(x0, y, z1 + .01), (x1 + .03, y, z0 + .01)], .055, 6)
        else:
            kit.loft("RoofTile", [[Vector((x, y1, z1)), Vector((x, y0, z0)), Vector((x, y0, z0 - .06)), Vector((x, y1, z0 - .06))] for x in (x0, x1)], smooth=False)
            for i in range(int((x1 - x0) / step)):
                x = x0 + .14 + i * step
                kit.tube("RoofTile", [(x, y1, z1 + .01), (x, y0 - .03, z0 + .01)], .055, 6)


if __name__ == "__main__":
    main([slat_door, ofuro_deep, clothesline_small, house_roof], {"house_roof": (26, 2),"slat_door": (2.6, .9), "ofuro_deep": (2.4, .35), "clothesline_small": (2.8, 1.2)})
