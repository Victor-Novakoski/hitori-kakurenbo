"""Modela a rua diante da casa e exporta assets/furniture/ending_street.glb.

Uso: blender --background --factory-startup --python tools/blender/street.py -- [pasta de fotos]

Mesmas regras de furniture.py: x corre pela rua, as casas ficam em y=7, de frente para -Y.
É a rua da noite de 2007 (scripts/night_2007/past.gd) e a do final em que amanhece
(scripts/endings/outside.gd), que troca o material "Window" pelo do chuvisco. O UV das
janelas diz qual é cada uma: a parte inteira, igual nas duas folhas.
"""
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from furniture import ARGS, PALETTE, Kit, arc, main  # noqa: E402
from props import cloth, lump  # noqa: E402

TAU = math.tau
FLOOR = 2.75
PALETTE.update({
    "Window": ((.10, .12, .15), .2, 0), "Stain": ((.05, .045, .04), 1, 0), "Asphalt": ((.05, .052, .056), .95, 0),
    "WallCream": ((.44, .39, .31), .95, 0), "WallGrey": ((.33, .34, .33), .95, 0), "WallBrown": ((.24, .17, .12), .9, 0),
    "Siding": ((.36, .37, .35), .8, 0), "Blocks": ((.34, .34, .32), .95, 0), "Sash": ((.17, .15, .13), .45, 0), "Silver": ((.45, .46, .47), .4, 0),
    "Gutter": ((.20, .15, .12), .5, 0), "Leaf": ((.045, .085, .03), .7, 0), "LeafDark": ((.012, .022, .01), .9, 0), "Terracotta": ((.33, .14, .08), .8, 0),
    "White": ((.6, .6, .57), .6, 0), "Yellow": ((.55, .38, .03), .6, 0),
})


def pierced(kit, material, x0, x1, z0, z1, y, depth, holes):
    """Parede com vãos: holes são (x0, x1, z0, z1). A frente fica em y."""
    levels = sorted({z0, z1, *(z for h in holes for z in h[2:] if z0 < z < z1)})
    for low, high in zip(levels, levels[1:]):
        middle, x = (low + high) / 2, x0
        for a, b in [*sorted((h[0], h[1]) for h in holes if h[2] < middle < h[3]), (x1, x1)]:
            if a - x > .001:
                kit.box(material, ((x + a) / 2, y + depth / 2, middle), (a - x, depth, high - low), 0)
            x = b


def stain(kit, x, y, top, width, height):
    """Escorrido de chuva, um fio à frente da parede."""
    kit.picture("Stain", (x, y - .006, top - height / 2), width, height, 0, 1, int(kit.rng.uniform(0, 90)))


def window(kit, x, y, z, w, h, number, sash, tall=False):
    """Janela de correr no fundo do vão: duas folhas em trilhos diferentes, peitoril e,
    fora das portas de varanda, um escorrido em cada canto."""
    for s in (-1, 1):
        kit.box(sash, (x + s * (w / 2 - .02), y + .075, z), (.04, .13, h), 0)
        kit.box(sash, (x, y + .075, z + s * (h / 2 - .02)), (w, .13, .04), 0)
    for s in (-1, 1):  # a folha de fora cobre um pouco a de dentro
        deep = y + (.075 if s < 0 else .105)
        cx, wide = x + s * (w / 4 - .02), w / 2 - .005
        kit.picture("Window", (cx, deep + .010, z), wide - .06, h - .13, 0, 2, number * 2 + (s > 0))
        for k in (-1, 1):
            kit.box(sash, (cx + k * (wide / 2 - .018), deep, z), (.036, .026, h - .07), 0)
            kit.box(sash, (cx, deep, z + k * (h / 2 - .06)), (wide, .026, .05 if k < 0 else .036), 0)
    if tall:
        return
    kit.box(sash, (x, y - .025, z - h / 2 - .012), (w + .08, .10, .026), .004)
    for s in (-1, 1):
        stain(kit, x + s * (w / 2 - .02), y, z - h / 2 - .02, .22, kit.rng.uniform(.5, .95))


def shutter_box(kit, x, y, z, h, sash):
    """Caixa onde se recolhem as folhas de correr contra tufão."""
    kit.box(sash, (x, y - .06, z), (.52, .12, h + .10), .008)
    for i in range(5):
        kit.box(sash, (x - .20 + i * .10, y - .124, z), (.022, .012, h), 0)


def awning(kit, x, y, z, w, reach=.42):
    """Beiralzinho de chapa em cima da janela."""
    side = [Vector((0, y, z + .13)), Vector((0, y - reach, z + .02)), Vector((0, y - reach, z - .02)), Vector((0, y, z + .02))]
    kit.loft("Zinc", [[p + Vector((x + s * w / 2, 0, 0)) for p in side] for s in (-1, 1)], smooth=False)
    for i in range(int(w / .3) + 1):
        a = x - w / 2 + .02 + i * (w - .04) / int(w / .3)
        kit.tube("Zinc", [(a, y - .01, z + .135), (a, y - reach, z + .026)], .010, 4)


def rail(kit, x, y, z, w, sash):
    """Grade baixa na janela de cima."""
    for height in (0, .16, .32):
        kit.box(sash, (x, y - .16, z + height), (w + .14, .022, .022), 0)
    for i in range(int(w / .32) + 2):
        kit.box(sash, (x - w / 2 - .05 + i * (w + .10) / (int(w / .32) + 1), y - .16, z + .15), (.018, .016, .36), 0)
    for s in (-1, 1):
        kit.box(sash, (x + s * (w / 2 + .05), y - .08, z + .03), (.022, .16, .022), 0)


def cooler(kit, x, y, z):
    """Condensador do ar-condicionado, com a mangueira que entra na parede debaixo da janela."""
    front = y - .52
    kit.box("White", (x, front + .15, z + .31), (.78, .28, .54), .015)
    kit.box("Dark", (x - .10, front + .008, z + .31), (.47, .012, .47), 0)
    for r in (.045, .10, .155, .21):
        kit.tube("White", [(x - .10 + math.cos(k * TAU / 20) * r, front, z + .31 + math.sin(k * TAU / 20) * r) for k in range(20)], .0045, 4, True)
    for k in range(4):
        a = k * TAU / 8
        d = Vector((math.cos(a), 0, math.sin(a))) * .225
        c = Vector((x - .10, front, z + .31))
        kit.tube("White", [c - d, c + d], .004, 4)
    for s in (-1, 1):
        kit.box("Blocks", (x + s * .28, front + .15, z + .02), (.12, .34, .05), .004)
    kit.tube("Beige", [(x + .36, front + .20, z + .22), (x + .47, front + .24, z + .20), (x + .52, y - .06, z + .34), (x + .52, y - .045, z + .54), (x + .52, y + .04, z + .60)], .032, 8)


def meter(kit, x, y):
    """Relógio de luz, com o eletroduto que desce do beiral."""
    kit.box("Beige", (x, y - .02, 1.72), (.24, .04, .40), .004)
    kit.box("White", (x, y - .08, 1.74), (.17, .09, .24), .012)
    kit.lathe("Glass", (x, y - .125, 1.77), [(.070, 0), (.066, .020), (.045, .034), (.002, .038)], "Y", 18)
    kit.tube("Beige", [(x, y - .035, 1.92), (x, y - .035, 2.62)], .016, 6)
    kit.tube("Beige", [(x - .05, y - .035, 1.54), (x - .05, y - .035, .15)], .014, 6)


def gas(kit, x, y):
    """Dois botijões altos, presos por corrente."""
    for dx in (-.19, .19):
        kit.lathe("Silver", (x + dx, y - .24, .03), [(.15, 0), (.165, .03), (.165, 1.02), (.13, 1.13), (.05, 1.17), (.05, 1.24), (.001, 1.24)], sides=18)
    kit.tube("Iron", arc((x - .38, y - .02, .85), (x + .38, y - .02, .85), 0, 2), .006, 4)
    kit.tube("Iron", [(x - .36, y - .02, .82), (x - .30, y - .36, .80), (x, y - .415, .79), (x + .30, y - .36, .80), (x + .36, y - .02, .82)], .006, 4)
    kit.box("Beige", (x, y - .06, 1.45), (.26, .12, .17), .01)
    kit.tube("Iron", [(x - .19, y - .24, 1.27), (x - .16, y - .12, 1.38), (x, y - .07, 1.38)], .008, 5)


def foliage(kit, center, size, count, leaf=.055):
    """Arbusto: folhas soltas em volta de um miolo escuro."""
    center = Vector(center)
    lump(kit, "LeafDark", center, tuple(s * .80 for s in size), .35, 2, 2.2)
    index = kit.slot("Leaf")
    for _ in range(count):
        way = Vector([kit.rng.gauss(0, 1) for _ in range(3)]).normalized()
        spot = center + Vector(way[k] * size[k] for k in range(3)) * kit.rng.uniform(.78, 1.10)
        along = (way * .5 + Vector([kit.rng.uniform(-1, 1) for _ in range(3)])).normalized()
        side = along.cross(way + Vector((0, 0, .3))).normalized()
        n = leaf * kit.rng.uniform(.7, 1.3)
        face = kit.bm.faces.new([kit.bm.verts.new(p) for p in (spot - along * n, spot + side * n * .42, spot + along * n, spot - side * n * .42)])
        face.material_index = index


def hedge(kit, x0, x1, y, high):
    """Cerca viva aparada."""
    long = x1 - x0
    kit.box("LeafDark", ((x0 + x1) / 2, y, high / 2), (long - .08, .34, high - .08), .03)
    index = kit.slot("Leaf")
    for _ in range(int(long * 620)):
        top = kit.rng.random() < .22
        spot = Vector((kit.rng.uniform(x0, x1), y + (kit.rng.uniform(-.24, .24) if top else -.21 + kit.rng.gauss(0, .022)), high + kit.rng.gauss(0, .02) if top else kit.rng.uniform(.04, high)))
        way = Vector((kit.rng.uniform(-1, 1), kit.rng.uniform(-.9, .1), kit.rng.uniform(-.6, 1))).normalized()
        side = way.cross(Vector((kit.rng.uniform(-.5, .5), -1, .4))).normalized()
        n = kit.rng.uniform(.030, .050)
        face = kit.bm.faces.new([kit.bm.verts.new(p) for p in (spot - way * n, spot + side * n * .5, spot + way * n, spot - side * n * .5)])
        face.material_index = index


def pot(kit, x, y, size, count=70):
    kit.lathe(kit.rng.choice(["Terracotta", "Terracotta", "White", "Iron"]), (x, y, 0), [(.07 * size, 0), (.10 * size, .16 * size), (.112 * size, .165 * size), (.112 * size, .19 * size), (.09 * size, .185 * size), (.002, .17 * size)], sides=14)
    foliage(kit, (x, y, .34 * size), (.14 * size, .14 * size, .18 * size), count, .036)


def shirt(kit, material, x, y, top, wide, drop):
    """Camisa no cabide, solta para baixo."""
    phase = kit.rng.uniform(0, 9)

    half = wide / 2

    def body(u, v):
        a = u * 2 - 1
        neck = .035 * max(0, 1 - abs(a) / .28)
        return Vector((x + a * half * (1 + .06 * v), y + math.sin(u * 13 + phase) * .013 * v - .03 * (1 - a * a) * v, top - .055 * abs(a) - neck * (1 - v) - drop * v))
    cloth(kit, material, body, 12, 6, .006)
    for s in (-1, 1):  # mangas curtas, caídas do ombro
        def sleeve(u, v, s=s):
            out, down = Vector((s * .60, 0, -.80)), Vector((-s * .80, 0, -.60))
            return Vector((x + s * (half - .01), y - .008, top - .055)) + out * .20 * v + down * (.15 - .02 * v) * u + Vector((0, math.sin(u * 5 + phase) * .008 * v, 0))
        cloth(kit, material, sleeve, 4, 3, .006)
    kit.tube("Iron", [(x, y, top + .11), (x, y, top + .02)], .003, 4)


def towel(kit, material, x, y, top, wide, drop):
    phase = kit.rng.uniform(0, 9)
    cloth(kit, material, lambda u, v: Vector((x + (u - .5) * wide, y - .012 + math.sin(u * 9 + phase) * .016 * v, top - drop * v)), 10, 4, .006)


def balcony(kit, x, y, z, w, sash):
    """Varanda de ferro com o varal: a vara, camisas e toalhas da noite."""
    deep = .95
    kit.box("Silver", (x, y - deep / 2, z - .06), (w, deep, .10), .006)
    kit.box("Silver", (x, y - deep, z - .10), (w + .02, .05, .20), .006)
    for s in (-1, 1):
        kit.tube(sash, [(x + s * (w / 2 - .08), y - deep + .06, z - .10), (x + s * (w / 2 - .08), y, z - .75)], .022, 6)
        kit.box(sash, (x + s * w / 2, y - deep / 2, z + 1.05), (.045, deep, .045), .004)
        for i in range(7):
            kit.box(sash, (x + s * w / 2, y - deep + .06 + i * .14, z + .52), (.018, .018, 1.04), 0)
        kit.box(sash, (x + s * (w / 2 - .16), y - deep + .02, z + 1.35), (.025, .025, .62), 0)
        kit.box(sash, (x + s * (w / 2 - .16), y - deep + .16, z + 1.62), (.022, .34, .022), 0)
    kit.box(sash, (x, y - deep, z + 1.05), (w + .045, .055, .045), .004)
    kit.box(sash, (x, y - deep, z + .10), (w, .03, .03), 0)
    count = int(w / .115)
    for i in range(count + 1):
        kit.box(sash, (x - w / 2 + i * w / count, y - deep, z + .56), (.018, .018, .95), 0)
    line = y - deep + .16
    kit.tube("Silver", [(x - w / 2 - .05, line, z + 1.65), (x + w / 2 + .05, line, z + 1.65)], .015, 8)
    spot = x - w / 2 + .42
    for kind, material in (("shirt", "White"), ("shirt", "Indigo"), ("towel", "Linen"), ("shirt", "Cloth"), ("towel", "FadedRed")):
        if spot > x + w / 2 - .30:
            break
        if kind == "shirt":
            shirt(kit, material, spot, line, z + 1.55, .40, .56)
        else:
            towel(kit, material, spot, line, z + 1.67, .34, .72)
        spot += kit.rng.uniform(.52, .62)


def entrance(kit, x, y, sash):
    """Porta de correr de vidro, degrau, beiral da entrada, lâmpada, campainha e correio."""
    w, h = 1.62, 2.05
    for s in (-1, 1):
        kit.box(sash, (x + s * w / 2, y + .08, h / 2 + .12), (.06, .16, h), 0)
    kit.box(sash, (x, y + .08, h + .10), (w + .06, .16, .06), 0)
    for s in (-1, 1):
        cx, deep = x + s * w / 4, y + (.08 if s < 0 else .115)
        kit.box("Frosted", (cx, deep + .012, 1.24), (w / 2 - .06, .006, 1.72), 0)
        kit.box(sash, (cx, deep, .26), (w / 2, .032, .28), 0)
        for k in range(8):
            kit.box(sash, (cx - w / 4 + .03 + k * (w / 2 - .06) / 7, deep, 1.24), (.040 if k in (0, 7) else .014, .030, 1.72), 0)
        kit.box(sash, (cx, deep, 2.09), (w / 2, .032, .06), 0)
    kit.box("Stone", (x, y - .30, .05), (w + .5, .72, .14), .012)
    awning(kit, x, y, h + .32, w + .7, .85)
    for s in (-1, 1):
        kit.tube("Wood", [(x + s * (w / 2 + .25), y - .70, h + .32), (x + s * (w / 2 + .25), y, h - .22)], .026, 6)
    kit.lathe("White", (x + w / 2 + .20, y - .02, 1.92), [(.05, 0), (.075, .03), (.075, .10), (.03, .14), (.001, .145)], "Y", 14)
    kit.box("Iron", (x + w / 2 + .20, y - .012, 1.36), (.09, .024, .13), .004)


def roof(kit, x, y, width, depth, tall):
    """Duas águas de telha, com caibros, testeira, calha e descida."""
    rise, over, wing = 1.45, .62, .42
    half, top, low = width / 2 + wing, tall + rise, tall - .16

    def slab(material, x0, x1, lift, thick, more):
        front, back = y - over - more, y + depth + over + more
        kit.loft(material, [[Vector((a, front, low + lift)), Vector((a, y + depth / 2, top + lift)), Vector((a, back, low + lift)), Vector((a, back, low + lift - thick)), Vector((a, y + depth / 2, top + lift - thick)), Vector((a, front, low + lift - thick))] for a in (x0, x1)], smooth=False)
    slab("Wood", x - half + .03, x + half - .03, 0, .10, 0)
    slab("RoofTile", x - half, x + half, .07, .07, .06)
    kit.loft(kit.wall, [[Vector((x + s * width / 2, y + .02, tall - .02)), Vector((x + s * width / 2, y + depth / 2, top - .08)), Vector((x + s * width / 2, y + depth - .02, tall - .02))] for s in (-1, 1)], smooth=False)
    count = round(2 * half / .27)
    slope = (Vector((0, y + depth / 2, top + .085)), Vector((0, y - over - .07, low + .085)))
    for i in range(count + 1):
        a = Vector((x - half + .05 + i * (2 * half - .10) / count, 0, 0))
        kit.tube("RoofTile", [a + slope[0], a + slope[1]], .048, 6)
    for i in range(1, 9):  # fiadas
        spot = slope[1].lerp(slope[0], i / 9)
        kit.box("RoofTile", (x, spot.y, spot.z - .012), (2 * half - .02, .05, .030), 0, (math.atan2(rise + .16, depth / 2 + over), 0, 0))
    for h, w in ((.10, .30), (.19, .24), (.27, .17)):
        kit.box("RoofTile", (x, y + depth / 2, top + h), (2 * half + .04, w, .08), .01)
    for s in (-1, 1):
        kit.box("RoofTile", (x + s * (half + .03), y + depth / 2, top + .20), (.08, .36, .42), .03)
        for front in (y - over, y + depth + over):  # tábua da empena
            a, b = Vector((x + s * (half - .02), front, low - .09)), Vector((x + s * (half - .02), y + depth / 2, top - .09))
            mid, long = (a + b) / 2, (b - a).length
            kit.box("Wood", mid, (.035, long, .20), 0, (math.atan2(b.z - a.z, b.y - a.y), 0, 0))
    for i in range(int(2 * half / .455) + 1):
        a = x - half + .08 + i * .455
        kit.box("Wood", (a, y - over / 2, low + .02), (.045, over + .10, .07), 0, (math.atan2(rise + .16, depth / 2 + over), 0, 0))
    kit.box("Wood", (x, y - over - .012, low - .055), (2 * half - .04, .026, .15), 0)
    gutter = [Vector((0, -over - .08 + math.cos(a) * .062, math.sin(a) * .062)) for a in (math.pi * (1 + k / 6) for k in range(7))]
    gutter += [p + Vector((0, 0, .004)) + (Vector((0, -over - .08, 0)) - p).normalized() * .007 for p in reversed(gutter)]
    kit.loft("Gutter", [[p + Vector((x + s * (half + .02), y, low - .02)) for p in gutter] for s in (-1, 1)], smooth=False)
    for i in range(int(2 * half / .8) + 1):
        kit.box("Gutter", (x - half + .15 + i * .8, y - over - .02, low - .035), (.018, .13, .014), 0)
    side = 1 if kit.rng.random() < .5 else -1
    pipe = x + side * (width / 2 - .10)
    kit.tube("Gutter", [(pipe, y - over - .08, low - .08), (pipe, y - over - .08, low - .18), (pipe, y - .06, low - .46), (pipe, y - .055, low - .60), (pipe, y - .055, .10)], .030, 8)
    for z in range(1, int(low)):
        kit.box("Gutter", (pipe, y - .035, z + .3), (.09, .07, .022), 0)
    return pipe


def antenna(kit, x, y, z):
    """Antena de TV, daquelas de espinha de peixe."""
    turn = kit.rng.uniform(-.5, .5)
    way, side = Vector((math.cos(turn), math.sin(turn), 0)), Vector((-math.sin(turn), math.cos(turn), 0))
    kit.tube("Silver", [(x, y, z), (x, y, z + 1.7)], .016, 5)
    for high, long, count, reach in ((1.65, 1.1, 9, .16), (1.25, .9, 5, .42)):
        base = Vector((x, y, z + high))
        kit.tube("Silver", [base - way * long / 2, base + way * long / 2], .010, 4)
        for i in range(count):
            spot = base + way * (i / (count - 1) - .5) * long
            kit.tube("Silver", [spot - side * reach, spot + side * reach], .005, 3)
    for k in range(3):
        a = k * TAU / 3 + .4
        kit.tube("Iron", [(x, y, z + 1.0), (x + math.cos(a) * .9, y + math.sin(a) * .7, z - .35)], .003, 3)


WALLS = ("WallCream", "Siding", "WallGrey", "WallBrown", "WallCream", "WallGrey")


def house(kit, number, x, width, floors, y, near):
    """Uma casa inteira. Devolve o x da entrada. near: perto de quem olha, com mais coisas."""
    rng, depth, tall = kit.rng, 6.4, FLOOR * floors + .10
    kit.wall = WALLS[number % len(WALLS)]
    sash = ("Sash", "Silver", "Sash")[number % 3]
    left, right = x - width / 2, x + width / 2
    door = right - 1.35 if number % 2 else left + 1.35
    holes, items = [(door - .81, door + .81, .12, 2.17)], []
    # Embaixo, uma janela grande ao lado da entrada; em cima, duas, ou a varanda.
    room = (left + .5, door - 1.35) if number % 2 else (door + 1.35, right - .5)
    middle, space = (room[0] + room[1]) / 2, room[1] - room[0]
    w = min(1.75, space - .15)
    identity = 100 + number * 10
    items.append((middle, 1.42, w, 1.25, identity, "awning"))
    if floors == 2:
        if width > 5.2 and number % 3 != 1:
            items.append((x - width * .19, FLOOR + 1.12, 1.75, 1.90, identity + 1, "balcony"))
            items.append((x + width * .29, FLOOR + 1.50, 1.05, 1.0, identity + 2, "rail"))
        else:
            for i, s in enumerate((-1, 1)):
                items.append((x + s * width * .245, FLOOR + 1.45, rng.choice([1.35, 1.5]) if width > 5 else 1.1, 1.10, identity + 1 + i, "rail" if s < 0 else "awning"))
    for wx, wz, w, h, *_ in items:
        holes.append((wx - w / 2, wx + w / 2, wz - h / 2, wz + h / 2))
    pierced(kit, kit.wall, left, right, 0, tall, y, .18, holes)
    kit.box(kit.wall, (x, y + .18 + (depth - .18) / 2, tall / 2), (width, depth - .18, tall), 0)
    kit.box("Stone", (x, y + depth / 2, .14), (width + .05, depth + .05, .28), 0)
    if floors == 2:  # faixa entre os andares, com pingadeira
        kit.box("Sash", (x, y - .02, FLOOR + .02), (width + .04, .07, .16), .006)
        kit.box("Zinc", (x, y - .045, FLOOR + .11), (width + .06, .12, .022), 0)
    for s in (-1, 1):  # cantoneiras
        kit.box("Sash", (x + s * (width / 2 - .03), y - .008, tall / 2), (.09, .035, tall - .30), 0)
    for wx, wz, w, h, name, extra in items:
        window(kit, wx, y, wz, w, h, name, sash, extra == "balcony")
        if extra == "awning":
            awning(kit, wx, y, wz + h / 2 + .10, w + .35)
            if wx + w / 2 + .58 < right - .15 and abs(wx + w / 2 + .32 - door) > 1.2:
                shutter_box(kit, wx + w / 2 + .30, y, wz, h, sash)
        elif extra == "rail":
            rail(kit, wx, y, wz - h / 2 + .04, w, sash)
        else:
            balcony(kit, wx, y, FLOOR + .16, min(2.9, width * .56), sash)
    entrance(kit, door, y, sash)
    pipe = roof(kit, x, y, width, depth, tall)
    stain(kit, pipe, y, tall - .35, .5, 1.5)
    for _ in range(3):
        stain(kit, rng.uniform(left + .4, right - .4), y, tall - .22, rng.uniform(.4, .9), rng.uniform(.6, 1.2))
    inside = 1 if number % 2 else -1  # o lado da janela grande
    if near or number % 2:
        cooler(kit, middle - inside * .15, y, 0)
        meter(kit, door - inside * 1.12 if space > 2.2 else door + inside * 1.08, y)
    if near and number % 2 == 0:
        gas(kit, right - .55, y)
    if number % 3 != 2:
        antenna(kit, x + rng.uniform(-1.2, 1.2), y + depth / 2, tall + 1.65)
    for _ in range(3 if near else 1):
        px = rng.uniform(room[0], room[1])
        foliage(kit, (px, y - .95, .42), (.36, .30, .46), 420 if near else 160, .05)
    return door


def fence(kit, number, x0, x1, y, gate, near):
    """O que separa o quintal da rua: muro de blocos, cerca viva ou grade, com portão."""
    rng, style = kit.rng, number % 3
    for a, b in ((x0, gate - .62), (gate + .62, x1)):
        long, middle = b - a, (a + b) / 2
        if long < .3:
            continue
        if style == 0:
            kit.box("Blocks", (middle, y, .50), (long, .12, 1.0), 0)
            kit.box("Blocks", (middle, y, 1.22), (long, .12, .04), 0)  # fiada vazada
            for i in range(int(long / .40) + 1):
                cell = a + i * .40
                kit.box("Blocks", (min(cell + .03, b - .03), y, 1.10), (.06, .12, .20), 0)
                if cell + .36 < b:
                    for s in (-1, 1):
                        kit.box("Blocks", (cell + .21, y, 1.10), (.036, .10, .26), 0, (0, s * .88, 0))
            kit.box("Stone", (middle, y, 1.265), (long + .04, .18, .05), .006)
            for _ in range(int(long)):
                stain(kit, rng.uniform(a + .3, b - .3), y - .06, 1.0, rng.uniform(.3, .7), rng.uniform(.4, .8))
        elif style == 1:
            kit.box("Blocks", (middle, y, .20), (long, .12, .40), 0)
            hedge(kit, a + .05, b - .05, y + .10, 1.25)
        else:
            kit.box("Blocks", (middle, y, .30), (long, .12, .60), 0)
            kit.box("Stone", (middle, y, .62), (long + .02, .16, .04), .004)
            for z in (.74, 1.16):
                kit.box("Sash", (middle, y, z), (long, .035, .035), 0)
            for i in range(int(long / .11) + 1):
                kit.box("Sash", (a + .02 + i * (long - .04) / int(long / .11), y, .95), (.016, .016, .56), 0)
    for s in (-1, 1):
        kit.box("Blocks" if style else "Stone", (gate + s * .74, y, .70), (.26, .26, 1.40), .012)
        kit.box("Stone", (gate + s * .74, y, 1.42), (.31, .31, .05), .010)
    kit.box("Wood", (gate - .74, y - .137, 1.14), (.09, .014, .20), .003)  # nome da família
    kit.box("RedLeather" if number % 2 else "Silver", (gate + .74, y - .20, 1.08), (.24, .16, .30), .02)  # correio
    kit.box("Dark", (gate + .74, y - .284, 1.16), (.17, .006, .022), 0)
    # Portão de duas folhas baixas, uma encostada.
    for s, turn in ((-1, 0), (1, rng.uniform(.3, .9))):
        hinge = Matrix.Translation((gate + s * .59, y, 0)) @ Matrix.Rotation(-s * turn, 4, "Z")
        for z in (.16, 1.08):
            kit.box("Sash", hinge @ Vector((-s * .28, 0, z)), (.56, .03, .035), 0, (0, 0, -s * turn))
        for i in range(7):
            kit.box("Sash", hinge @ Vector((-s * (.02 + i * .087), 0, .62)), (.018, .018, .92), 0, (0, 0, -s * turn))
    if near:
        for _ in range(4):
            pot(kit, rng.choice([-1, 1]) * rng.uniform(.98, 2.0) + gate, y - .24, rng.uniform(.8, 1.35))


def bicycle(kit, x, y, lean=.10):
    """Bicicleta de cesta, encostada no muro, com a frente para +x."""
    before = len(kit.bm.verts)
    r = .315
    for cx in (-.54, .54):
        rim = [(cx + math.cos(k * TAU / 28) * r, 0, r + .02 + math.sin(k * TAU / 28) * r) for k in range(28)]
        kit.tube("BlackPlastic", rim, .017, 6, True)
        kit.tube("Silver", [(cx + (p[0] - cx) * .93, 0, r + .02 + (p[2] - r - .02) * .93) for p in rim], .008, 4, True)
        kit.tube("Silver", [(cx, -.045, r + .02), (cx, .045, r + .02)], .020, 8)
        for k in range(14):
            a = k * TAU / 14
            kit.tube("Silver", [(cx, .02 * (-1) ** k, r + .02), (cx + math.cos(a) * r * .93, 0, r + .02 + math.sin(a) * r * .93)], .0016, 3)
        kit.tube("Silver", [(cx + math.cos(a) * (r + .035), 0, r + .02 + math.sin(a) * (r + .035)) for a in (.35 + k * .22 for k in range(13))], .016, 5)
    hub, seat, head, crank = (-.54, 0, .335), (-.20, 0, .74), (.36, 0, .80), (-.06, 0, .29)
    for a, b, thick in ((crank, seat, .015), (crank, (.40, 0, .66), .019), ((-.17, 0, .56), head, .014), (crank, hub, .010), (seat, hub, .009), (head, (.42, 0, .60), .019)):
        kit.tube("Indigo2", [a, b], thick, 8)
    for s in (-1, 1):
        kit.tube("Indigo2", [(.42, s * .045, .60), (.54, s * .045, .335)], .011, 6)
    kit.tube("Silver", [seat, (-.225, 0, .86)], .013, 6)
    lump(kit, "BlackPlastic", (-.24, 0, .89), (.13, .085, .035), .05)
    kit.tube("Silver", [head, (.335, 0, .98)], .012, 6)
    kit.tube("Silver", [(.13, -.27, 1.00), (.24, -.27, 1.02), (.34, -.12, .99), (.34, .12, .99), (.24, .27, 1.02), (.13, .27, 1.00)], .011, 6)
    for s in (-1, 1):
        kit.tube("BlackPlastic", [(.12, s * .27, 1.0), (.22, s * .27, 1.017)], .016, 6)
    for z, w, d in ((.98, .19, .15), (.90, .18, .14), (.82, .165, .13), (.74, .15, .12)):  # cesta
        kit.tube("Silver", [(.55 + sx * w, sy * d, z) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))], .005, 4, True)
    for k in range(20):
        side, t = k // 5, (k % 5) / 5 * 2 - 1
        sx, sy = ((t, -1), (1, t), (-t, 1), (-1, -t))[side]
        kit.tube("Silver", [(.55 + sx * .19, sy * .15, .98), (.55 + sx * .15, sy * .12, .74)], .003, 3)
    for s in (-1, 1):  # bagageiro
        kit.tube("Silver", [(-.28, s * .05, .70), (-.78, s * .06, .70), (hub[0], s * .05, .335)], .006, 4)
    for i in range(4):
        kit.tube("Silver", [(-.36 - i * .12, -.055, .70), (-.36 - i * .12, .055, .70)], .005, 4)
    kit.lathe("Iron", (-.06, -.03, .29), [(.085, 0), (.085, .006), (.02, .008)], "Y", 18)
    kit.tube("Iron", [(-.06, -.05, .29), (.05, -.05, .17)], .009, 5)
    kit.box("BlackPlastic", (.05, -.10, .165), (.09, .09, .02), .004)
    kit.box("Red", (-.80, 0, .62), (.02, .05, .035), .004)
    kit.bm.verts.ensure_lookup_table()
    place = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(-lean, 4, "X")
    bmesh.ops.transform(kit.bm, matrix=place, verts=kit.bm.verts[before:])


def pole(kit, x, near):
    """Poste de concreto, com cruzetas, isoladores, transformador e luminária."""
    y = 5.0
    kit.lathe("Stone", (x, y, 0), [(.16, 0), (.105, 7.6), (.001, 7.62)], sides=14)
    kit.lathe("Yellow", (x, y, .35), [(.1575, 0), (.1610, .01), (.1555, 1.25), (.152, 1.26)], sides=14)
    for i in range(4):
        kit.lathe("Iron", (x, y, .45 + i * .30), [(.1595, 0), (.1625, .01), (.1610, .13), (.158, .14)], sides=14)
    for i in range(9):
        s = -1 if i % 2 else 1
        kit.tube("Iron", [(x + s * .10, y, 2.2 + i * .42), (x + s * .27, y, 2.2 + i * .42)], .010, 5)
    for z in (6.95, 6.40):
        kit.box("Iron", (x, y, z), (.075, 1.6, .075), 0)
        for dy in (-.65, -.35, .35, .65):
            kit.lathe("White", (x, y + dy, z + .04), [(.028, 0), (.045, .02), (.030, .05), (.042, .07), (.018, .11)], sides=8)
    kit.lathe("Zinc", (x + .34, y, 5.15), [(.02, 0), (.21, .03), (.21, .66), (.23, .68), (.05, .76)], sides=16)
    for z in (5.3, 5.65):
        kit.box("Iron", (x + .12, y, z), (.24, .08, .05), 0)
    for k in range(10):
        a = k * TAU / 10
        kit.box("Zinc", (x + .34 + math.cos(a) * .23, y + math.sin(a) * .23, 5.47), (.05, .012, .46), 0, (0, 0, a))
    kit.tube("Iron", [(x, y - .10, 4.45), (x, y - .55, 4.70), (x, y - 1.0, 4.74)], .024, 6)
    kit.box("White", (x, y - 1.12, 4.70), (.15, .46, .09), .02)
    kit.box("White", (x + .02, y - .15, 2.35), (.24, .02, .62), .004)  # placa apagada de anúncio
    kit.box("Indigo2", (x + .02, y - .163, 2.52), (.20, .004, .20), 0)


def ending_street(kit):
    """A rua diante do portão, com a largura que se vê dali."""
    kit.box("Asphalt", (0, 2.45, -.06), (60, 5.1, .1), 0)
    kit.box("White", (0, 4.52, -.0085), (60, .13, .004), 0)
    for i in range(60):  # tampas de concreto da sarjeta
        kit.box("Stone", (-29.5 + i, 5.16, -.028), (.985, .42, .07), .008)
    for x, y in ((-3.4, 2.7), (9.0, 3.3)):
        kit.lathe("Zinc", (x, y, -.012), [(.31, 0), (.31, .006), (.28, .008), (.001, .008)], sides=28)
    kit.box("Earth", (0, 9.8, -.07), (60, 8.8, .08), 0)
    x, number, doors = -27.0, 0, []
    while x < 26:
        width = kit.rng.uniform(5.0, 7.2)
        middle, y = x + width / 2, 7.3 + kit.rng.uniform(-.2, .35)
        near = abs(middle + 2) < 10
        door = house(kit, number, middle, width, 1 if number % 4 == 1 else 2, y, near)
        end = x + width + 1.0
        fence(kit, number, x - .42, end - .50, 5.62, door, near)
        kit.box("Stone", (door, (5.6 + y) / 2, -.02), (1.0, y - 5.7, .06), .006)
        doors.append((middle, width, y))
        x, number = end, number + 1
    poles = (-18, -6.5, 5, 16.5)
    for x in poles:
        pole(kit, x, abs(x) < 10)
    for a, b in zip([-30, *poles], [*poles, 28]):
        for dy, z, sag, r in ((-.65, 7.08, .45, .010), (-.35, 7.08, .50, .010), (.35, 7.08, .55, .010), (.65, 7.08, .42, .010), (-.35, 6.53, .55, .012), (.35, 6.53, .6, .012), (0, 5.95, .5, .020), (.10, 5.80, .62, .016)):
            kit.tube("Iron", arc((a, 5 + dy, z), (b, 5 + dy, z), sag, 12), r, 4)
    for middle, width, y in doors:  # a descida da luz para cada casa
        x = min(poles, key=lambda p: abs(p - middle))
        kit.tube("Iron", arc((x, 5.35, 6.5), (middle + math.copysign(width * .3, x - middle), y - .05, 2.95), .5, 10), .009, 4)
    bicycle(kit, -4.6, 5.33)
    bicycle(kit, 7.4, 5.33)


if __name__ == "__main__":
    PALETTE.update({"Indigo2": ((.05, .09, .16), .35, .2), "Earth": ((.17, .145, .115), 1, 0)})
    main([None, None, ending_street], {"ending_street": (9, 2.6)})
