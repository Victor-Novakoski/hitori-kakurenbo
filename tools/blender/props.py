"""Modela o resto da casa e exporta assets/furniture/*.glb.

Uso: blender --background --factory-startup --python tools/blender/props.py -- [pasta de fotos]

Mesmas regras de furniture.py, de onde vêm o Kit, as cores e a exportação.
"""
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector, noise

sys.path.insert(0, str(Path(__file__).resolve().parent))
from furniture import arc, image_material, main, outline  # noqa: E402

TAU = math.tau


def slab(cx, cy, half_width, half_depth, corner, z, steps=4):
    """Retângulo de cantos redondos deitado, para subir com loft."""
    return [Vector((p.x, p.z, z)) for p in outline(cx, cy, half_width, half_depth, corner, 0, steps)]


def ring(rx, ry, z, waves=0.0, count=7, sides=36, cx=0.0, cy=0.0):
    points = []
    for k in range(sides):
        angle = k * TAU / sides
        swell = 1 + waves * math.sin(angle * count + z * 5)
        points.append(Vector((cx + math.cos(angle) * rx * swell, cy + math.sin(angle) * ry * swell, z)))
    return points


def cloth(kit, material, place, columns, rows, thickness=.004):
    """Pano com espessura: place(u, v) devolve o ponto, com u e v de 0 a 1."""
    bm = bmesh.new()
    grid = [[bm.verts.new(place(i / columns, j / rows)) for j in range(rows + 1)] for i in range(columns + 1)]
    for a, b in zip(grid, grid[1:]):
        for j in range(rows):
            bm.faces.new((a[j], a[j + 1], b[j + 1], b[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=thickness)
    kit.absorb(bm, material, None, True)


def shell(kit, material, loops, thickness=.004):
    """Tubo de pano aberto nas pontas."""
    sides = len(loops[0])
    bm = bmesh.new()
    rings = [[bm.verts.new(p) for p in loop] for loop in loops]
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=thickness)
    kit.absorb(bm, material, None, True)


def lump(kit, material, center, size, rough=.25, detail=2, freq=1.6):
    """Bola irregular: pedra, trouxa de roupa."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=1)
    shift = Vector([kit.rng.uniform(-50, 50) for _ in range(3)])
    for v in bm.verts:
        v.co *= 1 + rough * noise.noise(v.co * freq + shift) + rough * .4 * noise.noise(v.co * freq * 2.7 + shift)
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    kit.absorb(bm, material, Matrix.Translation(center) @ Matrix.Rotation(kit.rng.uniform(0, TAU), 4, "Z"), True)


def pad(kit, material, center, size, corner, puff=1.0, turn=0.0):
    """Almofada: bordas finas e meio cheio. center é o meio da base."""
    place = Matrix.Translation(center) @ Matrix.Rotation(turn, 4, "Z")
    w, d, h = size[0] / 2, size[1] / 2, size[2]
    steps = ((.90, .0), (.98, .18), (1.0, .42), (.985, .62), (.90, .80), (.70, .93), (.40, 1.0), (.12, 1.0 + .02 * puff))
    kit.loft(material, [[place @ p for p in slab(0, 0, w * s, d * s, corner * s, h * z, 6)] for s, z in steps])


# --- Lavanderia ----------------------------------------------------------------

def clothesline(kit):
    """Dois varais de parede a parede. Origem no varal do fundo, 1,97 m para cada lado."""
    def rope(x, y):
        return 2.03 - .075 * (1 - (x / 1.97) ** 2)

    def peg(x, y):
        z = rope(x, y)
        for s in (-1, 1):
            kit.box("PaleWood", (x, y + s * .008, z - .012), (.011, .007, .078), .002, (s * .10, 0, kit.rng.uniform(-.1, .1)))
        kit.tube("Steel", [(x - .007, y, z + .004), (x + .007, y, z + .004)], .006, 6)

    for y in (0, -1.3):
        kit.tube("Linen", [(x / 10 * 1.97, y, rope(x / 10 * 1.97, y)) for x in range(-10, 11)], .0045, 6)
        for s in (-1, 1):
            kit.lathe("Iron", (s * 1.965, y, 2.03), [(.022, -.006), (.022, .002), (.006, .004), (.006, .02), (.002, .02)], "X", 12)

    def sheet(cx, y, width, low, seed):
        pins = [cx - width / 2 + width * t for t in (.03, .27, .5, .74, .97)]
        total = .34 + rope(cx, y) - low

        def place(u, v):
            x = cx + (u - .5) * width
            sag = min(abs(x - p) for p in pins) / width
            top = rope(x, y) + .005 - sag * .20
            run = v * total - .34  # atrás do varal, por cima e na frente
            drop = abs(run)
            fold = .5 + .5 * math.sin(u * 23 + seed + .8 * math.sin(u * 7 + seed) + drop * .5)
            fine = .5 + .5 * math.sin(u * 51 + seed * 3)
            out = min(drop / .10, 1) * .007 + min(drop, 1.3) * (.062 * fold + .012 * fine)
            side = 1 if run < 0 else -1
            uneven = .03 * math.sin(u * 5 + seed) * v
            swing = .02 * math.sin(u * 3 + drop * 2 + seed) * drop
            return Vector((x - (u - .5) * .10 * drop, y + side * out + (swing if side < 0 else 0), top - drop + uneven))
        cloth(kit, "Linen", place, 90, 26)
        for p in pins:
            peg(p, y)

    sheet(-.98, 0, 1.50, .42, 1.0)
    sheet(-1.02, -1.3, 1.42, .52, 4.0)

    # Vestido de criança, ao lado do guarda-roupa.
    x, top = .06, rope(.06, 0)
    loops = [ring(rx, ry, top - down, wave, 9, 48, x) for down, rx, ry, wave in ((.02, .125, .012, 0), (.06, .135, .020, 0), (.17, .122, .032, .02), (.30, .112, .034, .03), (.33, .116, .038, .05), (.45, .155, .050, .10), (.60, .195, .060, .14), (.72, .225, .070, .16))]
    shell(kit, "FadedRed", loops)
    for s in (-1, 1):
        shell(kit, "FadedRed", [[Vector((x + s * (.112 + t * .085), math.cos(k * TAU / 14) * (.020 + .012 * t), top - .062 - t * .085 + math.sin(k * TAU / 14) * (.045 + .014 * t))) for k in range(14)] for t in (0, .35, .7, 1)], .003)
        kit.tube("Linen", [(x + s * .02, -.040, top - .32), (x + s * .055, -.047, top - .30), (x + s * .05, -.047, top - .34), (x + s * .012, -.042, top - .325), (x + s * .03, -.056, top - .45)], .005, 6)
        peg(x + s * .095, 0)
    kit.tube("Linen", [(x + math.cos(a / 10 * math.pi) * .062, -.022, top - .020 - math.sin(a / 10 * math.pi) * .045) for a in range(11)], .008, 7)
    # Meias de criança: um par e uma sozinha.
    for sx, length in ((.36, .15), (.44, .15), (1.25, .16)):
        z = rope(sx, -1.3)
        kit.tube("Linen", [(sx, -1.3, z), (sx + .002, -1.302, z - length * .6), (sx + .004, -1.306, z - length), (sx + .01, -1.33, z - length - .025), (sx + .012, -1.375, z - length - .035), (sx + .012, -1.39, z - length - .035)], [.021, .020, .020, .021, .017, .008], 10)
        peg(sx, -1.3)


def washer(kit):
    """Máquina antiga de lavar, com rolos de torcer e manivela."""
    kit.loft("Enamel", [slab(0, 0, w, d, .07, z) for w, d, z in ((.235, .225, .13), (.250, .240, .145), (.255, .245, .30), (.250, .240, .74), (.240, .230, .765))])
    for x in (-.2, .2):
        for y in (-.19, .19):
            kit.tube("Iron", [(x, y, .15), (x * 1.06, y * 1.06, .05), (x * 1.06, y * 1.06, .012)], [.018, .013, .013], 8)
            kit.lathe("Dark", (x * 1.06, y * 1.06, 0), [(.022, 0), (.022, .02), (.012, .026)], sides=12)
    kit.loft("Zinc", [slab(0, 0, w, d, .06, z) for w, d, z in ((.245, .235, .757), (.245, .235, .785), (.215, .205, .785), (.205, .195, .70))], False, False)
    kit.box("Dark", (0, 0, .71), (.40, .38, .01), 0)
    kit.box("PaleWood", (-.05, .03, .792), (.31, .30, .014), .004, (0, 0, .13))  # tampa fora do lugar
    kit.lathe("Zinc", (0, -.244, .56), [(.052, 0), (.052, .004), (.046, .008), (.002, .008)], "Y", turn=(0, 0, math.pi))
    kit.lathe("BlackPlastic", (0, -.252, .56), [(.026, 0), (.022, .022), (.002, .024)], "Y", 16, (0, 0, math.pi))
    kit.box("Red", (0, -.277, .572), (.004, .004, .022), 0)
    kit.box("Zinc", (0, -.2455, .24), (.16, .004, .10), .002)
    for i in range(5):
        kit.box("Dark", (0, -.2485, .205 + i * .017), (.12, .002, .006), 0)
    # Rolos.
    for x in (-.175, .175):
        kit.box("Zinc", (x, .19, .93), (.026, .055, .31), .006)
    kit.box("Zinc", (0, .19, 1.085), (.40, .05, .022), .006)
    kit.lathe("Iron", (0, .19, 1.095), [(.010, 0), (.010, .05), (.032, .052), (.032, .062), (.004, .066)], sides=14)
    for z in (.935, .995):
        kit.lathe("Linen", (-.16, .19, z), [(.008, 0), (.029, .002), (.030, .16), (.029, .318), (.008, .32)], "X", 20)
    kit.tube("Iron", [(.16, .19, .995), (.235, .19, .995), (.24, .175, .985), (.245, .09, .90)], .008, 8)
    kit.lathe("PaleWood", (.245, .09, .90), [(.010, 0), (.015, .02), (.014, .07), (.006, .085)], "X", 12)
    # Toalha que ficou presa entre os rolos.
    cloth(kit, "Linen", lambda u, v: Vector(((u - .5) * (.20 + .05 * abs(v - .5)), .19 + (.5 - v) * .34 + (.012 * math.sin(u * 17) * abs(v - .5) * 2), .965 - max(0, abs(v - .5) - .12) ** 1.4 * .85 + .010 * math.sin(u * 14 + 2) * abs(v - .5) * 2)), 24, 20)
    # Mangueira e fio.
    kit.tube("BlackPlastic", [(.24, .12, .22), (.31, .12, .20), (.335, .14, .10), (.33, .05, .025), (.36, -.12, .018), (.46, -.18, .018)], .016, 10)
    kit.tube("Dark", [(-.2, .235, .3), (-.24, .262, .12), (-.30, .262, .01), (-.34, .268, .3), (-.34, .27, .52)], .004, 5)
    # Torneira e prateleira com o sabão em pó, na parede.
    kit.tube("Zinc", [(.36, .268, .0), (.36, .268, 1.12)], .011, 10)
    kit.tube("Steel", [(.36, .268, 1.12), (.36, .20, 1.125), (.36, .165, 1.10), (.36, .16, 1.06)], [.012, .012, .011, .012], 10)
    kit.box("Steel", (.36, .215, 1.155), (.055, .012, .010), .004)
    kit.box("Wood", (-.06, .185, 1.42), (.62, .19, .022), .005)
    for x in (-.30, .18):
        kit.box("Wood", (x, .20, 1.36), (.02, .15, .10), .004)
    kit.box("BookBlue", (-.22, .19, 1.54), (.15, .075, .215), .003, (0, 0, .15))
    kit.box("Wax", (-.226, .151, 1.56), (.10, .002, .075), 0, (0, 0, .15))
    kit.lathe("BeigeDark", (-.02, .19, 1.431), [(.042, 0), (.045, .01), (.045, .12), (.022, .15), (.020, .175), (.002, .176)], sides=20)
    kit.box("Wax", (.13, .16, 1.445), (.085, .05, .028), .010, (0, 0, -.3))


def washtub(kit):
    """Tina de zinco com a tábua de esfregar."""
    kit.lathe("Zinc", (0, 0, 0), [(.225, 0), (.228, .01), (.265, .20), (.278, .205), (.280, .216), (.270, .220), (.256, .210), (.220, .02), (.002, .02)], sides=40)
    for z, r in ((.07, .240), (.14, .2535)):
        kit.tube("Zinc", [(math.cos(k * TAU / 36) * r, math.sin(k * TAU / 36) * r, z) for k in range(36)], .004, 6, True)
    for s in (-1, 1):
        kit.tube("Iron", [(s * .262, -.05, .165), (s * .300, -.045, .16), (s * .306, 0, .155), (s * .300, .045, .16), (s * .262, .05, .165)], .006, 6)
    kit.lathe("Glass", (0, 0, .10), [(.236, 0), (.237, .004), (.002, .004)], sides=36)
    lean = Matrix.Translation((.03, .10, .30)) @ Matrix.Rotation(-.42, 4, "X")
    for x in (-.115, .115):
        kit.box("PaleWood", lean @ Vector((x, 0, 0)), (.026, .024, .62), .005, (-.42, 0, 0))
    kit.box("PaleWood", lean @ Vector((0, .004, .04)), (.21, .010, .50), .002, (-.42, 0, 0))
    kit.box("PaleWood", lean @ Vector((0, 0, .27)), (.21, .020, .055), .005, (-.42, 0, 0))
    for i in range(21):
        a = lean @ Vector((-.100, -.004, -.20 + i * .0215))
        kit.tube("PaleWood", [a, a + Vector((.2, 0, 0))], .0072, 6)
    lump(kit, "Linen", (-.07, -.09, .115), (.13, .10, .045), .5, 3, 2.2)


def laundry_basket(kit):
    """Cesto de vime com roupa que ninguém estendeu."""
    def radius(t):
        return .185 + .055 * t - .012 * math.sin(t * math.pi)
    for i in range(13):
        t = i / 12
        r = radius(t)
        kit.tube("Wicker", [(math.cos(k * TAU / 48) * (r + .005 * (-1) ** (k // 2 + i)), math.sin(k * TAU / 48) * (r + .005 * (-1) ** (k // 2 + i)), .014 + t * .27) for k in range(48)], .0115, 5, True)
    for k in range(24):
        angle = k * TAU / 24
        kit.tube("Wicker", [(math.cos(angle) * radius(t), math.sin(angle) * radius(t), .01 + t * .275) for t in (0, .35, .7, 1)], .007, 5)
    kit.tube("Wicker", [(math.cos(k * TAU / 36) * .245, math.sin(k * TAU / 36) * .245, .295 + .003 * math.sin(k * 2.1)) for k in range(36)], .015, 7, True)
    kit.lathe("Dark", (0, 0, .008), [(.18, 0), (.20, .16), (.002, .17)], sides=20)
    lump(kit, "Linen", (.03, .04, .25), (.17, .15, .085), .55, 4, 2.0)
    lump(kit, "FadedRed", (-.08, -.07, .265), (.10, .09, .065), .6, 3, 2.2)
    lump(kit, "Indigo", (.09, -.09, .255), (.09, .08, .06), .6, 3, 2.2)
    cloth(kit, "Linen", lambda u, v: Vector((.20 + v * .10 - (v ** 3) * .02 + .008 * math.sin(u * 12), .06 + (u - .5) * (.13 + v * .05), .31 - max(0, v - .25) ** 1.2 * .30 + .008 * math.sin(u * 9))), 16, 14)


# --- Costura -------------------------------------------------------------------

TORSO = ((.60, .105, .080), (.615, .128, .100), (.68, .138, .106), (.76, .130, .099), (.85, .114, .088), (.94, .121, .092), (1.02, .131, .095), (1.08, .134, .088), (1.125, .120, .072), (1.155, .088, .057), (1.175, .054, .046), (1.195, .040, .038), (1.245, .038, .037))


def torso_at(z, angle, out=0.0):
    for (z0, x0, y0), (z1, x1, y1) in zip(TORSO, TORSO[1:]):
        if z0 <= z <= z1:
            t = (z - z0) / (z1 - z0)
            return Vector((math.cos(angle) * (x0 + (x1 - x0) * t + out), math.sin(angle) * (y0 + (y1 - y0) * t + out), z))
    return Vector((0, 0, z))


def mannequin(kit):
    """Manequim de costura infantil, com uma roupa pela metade."""
    kit.loft("Linen", [ring(rx, ry, z) for z, rx, ry in TORSO])
    kit.lathe("Wood", (0, 0, 1.243), [(.041, 0), (.043, .006), (.038, .014), (.012, .020), (.010, .030), (.017, .040), (.018, .050), (.010, .060), (.002, .062)], sides=20)
    for s in (-1, 1):  # tampas dos ombros
        kit.lathe("Wood", (s * .122, 0, 1.075), [(.036, 0), (.036, s * .012), (.028, s * .018), (.002, s * .019)], "X", 20)
    for angle in (-math.pi / 2, math.pi / 2, -1.05, -2.09, 1.05, 2.09, 0, math.pi):  # costuras
        kit.tube("Dark", [torso_at(.62 + i * .0375, angle, .0002) for i in range(15)], .0014, 4)
    for z in (.70, .85, 1.03):  # fitas de medida do molde
        kit.tube("Dark", [torso_at(z, k * TAU / 40, .0002) for k in range(40)], .0013, 4, True)
    # Pé de madeira torneada e três garras.
    kit.lathe("Wood", (0, 0, .20), [(.020, 0), (.030, .02), (.022, .05), (.017, .10), (.017, .24), (.026, .27), (.016, .30), (.016, .39), (.034, .40), (.034, .41)], sides=18)
    for k in range(3):
        a = k * TAU / 3 + math.pi / 2
        kit.tube("Wood", [(math.cos(a) * r, math.sin(a) * r, z) for r, z in ((.01, .25), (.07, .24), (.13, .17), (.17, .08), (.205, .025), (.235, .020))], [.018, .020, .017, .014, .014, .017], 10)
    # A última roupa: só um lado, presa com alfinete e alinhavo.
    def half(u, v):
        angle = -2.05 + u * 2.7
        z = 1.115 - v * .60
        flare = max(0, .85 - z)
        if z >= .62:
            p = torso_at(z, angle, .006 + flare * .16)
        else:
            p = torso_at(.62, angle, .006 + flare * .16)
        wave = 1 + flare * .55 * math.sin(angle * 9)
        return Vector((p.x * wave, p.y * wave, z + .012 * math.sin(u * 19) * (v > .97)))
    cloth(kit, "FadedRed", half, 60, 30, -.003)
    for v in np.linspace(.03, .97, 20):  # alinhavo na borda aberta
        a, b = half(.035, v), half(.035, min(1, v + .025))
        out = Vector((a.x, a.y, 0)).normalized() * .005
        kit.tube("Wax", [a + out, b + out], .0014, 4)
    for u, v in ((.02, .08), (.02, .30), (.02, .52), (.98, .08), (.98, .32), (.5, .005)):
        p = half(u, v)
        out = Vector((p.x, p.y, .2 * p.x)).normalized()
        kit.tube("Steel", [p, p + out * .022], .0010, 4)
        kit.lathe("Red" if v < .3 else "Wax", p + out * .022, [(.001, -.004), (.0042, 0), (.001, .004)], sides=8)
    # Fita métrica no pescoço.
    tape = [(-.052, -.098, .90), (-.055, -.104, .98), (-.057, -.103, 1.06), (-.056, -.080, 1.125), (-.050, -.035, 1.176), (-.030, .040, 1.186), (.020, .048, 1.186), (.046, .0, 1.182), (.054, -.045, 1.172), (.060, -.085, 1.13), (.064, -.106, 1.05), (.064, -.106, .97), (.062, -.104, .86), (.066, -.112, .74)]
    kit.tube("Gold", tape, .0055, 6)


# --- Cozinha -------------------------------------------------------------------

def counter(kit):
    """Balcão de 2,8 m, tampo em z=.84. O arroz fica em x=-.7: ali o tampo é livre."""
    kit.box("Dark", (0, .02, .05), (2.74, .46, .10), 0)
    kit.box("Wood", (0, .01, .455), (2.78, .50, .71), .003)
    for i in range(6):
        x = -1.157 + i * .463
        kit.box("Wood", (x, -.250, .37), (.445, .020, .50), .005)
        kit.box("Wood", (x, -.262, .37), (.335, .008, .39), .004)
        kit.box("Wood", (x, -.250, .715), (.445, .020, .155), .005)
        kit.tube("Iron", [(x - .045, -.260, .715), (x - .04, -.283, .715), (x + .04, -.283, .715), (x + .045, -.260, .715)], .005, 6)
        side = .19 if i % 2 == 0 else -.19
        kit.lathe("Iron", (x + side, -.262, .52), [(.005, 0), (.005, -.012), (.013, -.016), (.013, -.024), (.002, -.026)], "Y", 14)
    # Tampo de tábuas com o vão da pia.
    kit.box("PaleWood", (-.35, 0, .823), (2.10, .57, .034), .006)
    kit.box("PaleWood", (1.31, 0, .823), (.18, .57, .034), .006)
    kit.box("PaleWood", (.96, -.232, .823), (.54, .106, .034), .006)
    kit.box("PaleWood", (.96, .222, .823), (.54, .126, .034), .006)
    kit.loft("Zinc", [slab(.96, -.01, w, d, r, z) for w, d, r, z in ((.285, .185, .03, .841), (.285, .185, .03, .846), (.262, .162, .04, .846), (.255, .155, .05, .83), (.245, .145, .05, .67), (.20, .10, .04, .66))], False, True)
    kit.lathe("Dark", (.96, -.01, .661), [(.024, 0), (.024, .003), (.002, .003)], sides=16)
    kit.box("Tile", (0, .268, 1.04), (2.8, .014, .40), .002)
    kit.box("Wood", (0, .262, 1.247), (2.8, .026, .020), .004)
    kit.tube("Steel", [(.96, .262, 1.02), (.96, .16, 1.03), (.96, .08, 1.02), (.96, .045, .985), (.96, .042, .955)], [.014, .013, .012, .012, .014], 12)
    kit.tube("Steel", [(.96, .19, 1.028), (.96, .19, 1.07)], .008, 8)
    for turn in (.3, .3 + math.pi / 2):
        kit.box("Steel", (.96, .19, 1.075), (.075, .012, .012), .005, (0, 0, turn))
    # Fogareiro de duas bocas e chaleira.
    kit.loft("Zinc", [slab(-1.09, 0, w, d, .02, z) for w, d, z in ((.235, .175, .85), (.245, .185, .86), (.245, .185, .915), (.235, .175, .925))])
    for x in (-1.205, -.975):
        kit.lathe("Iron", (x, .02, .925), [(.090, 0), (.088, .004), (.045, .003), (.045, .016), (.030, .020), (.002, .020)], sides=24)
        for k in range(4):
            a = k * TAU / 4 + .4
            kit.tube("Iron", [(x + math.cos(a) * .088, .02 + math.sin(a) * .088, .928), (x + math.cos(a) * .080, .02 + math.sin(a) * .080, .952), (x + math.cos(a) * .035, .02 + math.sin(a) * .035, .952)], .005, 6)
        kit.lathe("BlackPlastic", (x, -.186, .888), [(.020, 0), (.018, -.018), (.002, -.019)], "Y", 14)
    kit.lathe("Zinc", (-1.205, .02, .957), [(.070, 0), (.090, .008), (.098, .045), (.088, .085), (.055, .112), (.050, .115), (.048, .122), (.020, .130), (.002, .131)], sides=28)
    kit.lathe("BlackPlastic", (-1.205, .02, 1.086), [(.006, 0), (.006, .010), (.014, .016), (.012, .026), (.002, .028)], sides=12)
    kit.tube("Zinc", [(-1.125, .0, 1.0), (-1.08, -.012, 1.025), (-1.055, -.018, 1.068)], [.020, .014, .010], 10)
    kit.tube("BlackPlastic", [(-1.285, .035, 1.045), (-1.275, .032, 1.12), (-1.205, .02, 1.155), (-1.135, .006, 1.12), (-1.125, .004, 1.045)], .007, 8)
    # Tigelas: quatro empilhadas e uma fora, com os pauzinhos.
    bowl = [(.026, 0), (.028, .008), (.022, .010), (.048, .030), (.062, .058), (.059, .059), (.044, .032), (.002, .016)]
    for i in range(4):
        kit.lathe("Ceramic", (.42 + kit.rng.uniform(-.003, .003), .06, .84 + i * .019), bowl)
        if i in (1, 3):
            kit.tube("BookBlue", [(.42 + math.cos(k * TAU / 28) * .0615, .06 + math.sin(k * TAU / 28) * .0615, .892 + i * .019) for k in range(28)], .0018, 4, True)
    kit.lathe("Ceramic", (.22, -.06, .84), bowl)
    for s in (0, .012):
        kit.tube("Lacquer", [(.12, -.17 + s, .846), (.335, -.135 + s * 1.6, .844)], [.0036, .002], 6)
    kit.box("PaleWood", (-.27, .215, .985), (.34, .020, .24), .006, (-.16, 0, 0))
    # Ganchos na parede: concha, escumadeira, um gancho vazio.
    kit.box("Wood", (-.05, .270, 1.52), (.62, .018, .045), .005)
    for i, x in enumerate((-.27, -.12, .03, .18)):
        kit.tube("Iron", [(x, .262, 1.525), (x, .235, 1.52), (x, .230, 1.505), (x, .240, 1.497)], .003, 5)
        if i == 2:
            continue
        kit.tube("Zinc", [(x, .236, 1.512), (x, .243, 1.42), (x, .245, 1.26)], [.004, .005, .004], 7)
        if i == 0:
            kit.lathe("Zinc", (x, .225, 1.235), [(.002, -.024), (.024, -.018), (.036, .004), (.033, .004), (.020, -.013), (.002, -.018)], sides=20, turn=(.9, 0, 0))
        elif i == 1:
            kit.lathe("Zinc", (x, .240, 1.225), [(.042, 0), (.042, .004), (.002, .004)], "Y", 20)
        else:
            kit.box("PaleWood", (x, .244, 1.24), (.055, .008, .10), .004)


def fridge(kit):
    """Geladeira de cantos redondos. O desenho fica na porta de baixo."""
    c = (0, .87)
    kit.loft("Enamel", [outline(*c, w, h, r, y) for w, h, r, y in ((.285, .80, .05, .26), (.298, .815, .06, .24), (.298, .815, .06, -.18), (.290, .807, .055, -.19))])
    kit.box("Dark", (0, -.193, .87), (.55, .012, 1.58), 0)
    for z, h in ((.655, .595), (1.475, .205)):
        kit.loft("Enamel", [outline(0, z, .296 * w, h - (1 - w) * .3, .05, y) for w, y in ((.985, -.198), (1, -.205), (1, -.245), (.985, -.262), (.94, -.274), (.80, -.279))])
    for z, h in ((1.13, .16), (1.35, .10)):
        kit.tube("Steel", [(.235, -.268, z - h / 2), (.235, -.300, z - h / 2 + .015), (.235, -.304, z), (.235, -.300, z + h / 2 - .015), (.235, -.268, z + h / 2)], [.010, .011, .012, .011, .010], 10)
    kit.box("Steel", (-.13, -.281, 1.54), (.15, .004, .022), .002)
    for x in (-.24, .24):
        for y in (-.2, .2):
            kit.lathe("Dark", (x, y, 0), [(.022, 0), (.022, .05), (.018, .07)], sides=12)
    kit.box("Wax", (-.035, -.2815, 1.05), (.274, .001, .214), 0, (0, .05, 0))
    face = Matrix.Translation((-.035, -.2835, 1.05)) @ Matrix.Rotation(.05, 4, "Y")
    paste(kit, "FridgeDrawing", face, .27, .21)
    for x, material in ((-.13, "Red"), (.07, "BookBlue")):
        kit.lathe(material, (x, -.283, 1.142 - x * .05), [(.013, 0), (.013, -.005), (.008, -.009), (.001, -.010)], "Y", 14)


def paste(kit, material, place, width, height, columns=1, column=0):
    """Figura plana virada para -Y em qualquer posição."""
    index = kit.slot(material)
    corners = [(-1, -1, 0, 0), (1, -1, 1, 0), (1, 1, 1, 1), (-1, 1, 0, 1)]
    face = kit.bm.faces.new([kit.bm.verts.new(place @ Vector((x * width / 2, 0, z * height / 2))) for x, z, _, _ in corners])
    face.material_index = index
    for loop, (_, _, u, v) in zip(face.loops, corners):
        loop[kit.uv].uv = ((column + u) / columns, v)


# --- Quarto das crianças -------------------------------------------------------

def kids_desk(kit):
    """Mesa para dois, tampo em z=.70. O carretel fica no meio."""
    kit.box("PaleWood", (0, 0, .685), (1.02, .52, .030), .008)
    for x in (-.47, .47):
        for y in (-.21, .21):
            kit.loft("PaleWood", [slab(x, y, w, w, .008, z, 2) for w, z in ((.018, 0), (.026, .67))])
        kit.box("PaleWood", (x, 0, .13), (.020, .40, .035), .004)
    kit.box("PaleWood", (0, .20, .62), (.94, .018, .10), .003)
    for x in (-.235, .235):  # uma gaveta para cada
        pull = -.03 if x > 0 else 0
        kit.box("PaleWood", (x, -.232 + pull, .615), (.445, .020, .095), .005)
        kit.box("Dark", (x, -.10 + pull / 2, .575), (.42, .25, .004), 0)
        kit.lathe("Iron", (x, -.242 + pull, .615), [(.005, 0), (.005, -.010), (.012, -.014), (.012, -.021), (.002, -.023)], "Y", 14)
    kit.box("PaleWood", (0, 0, .60), (.02, .40, .11), .003)
    # Dois banquinhos iguais, um deles caído.
    for cx, cy, tilt in ((-.26, -.24, 0), (.38, -.42, 1)):
        spin = Matrix.Translation((cx, cy, .135 if tilt else 0)) @ (Matrix.Rotation(.5, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "X") @ Matrix.Translation((0, 0, -.17)) if tilt else Matrix.Rotation(.15, 4, "Z"))
        kit.loft("PaleWood", [[spin @ p for p in slab(0, 0, w, w, .03, z)] for w, z in ((.130, .335), (.135, .340), (.135, .358), (.130, .363))])
        for x in (-1, 1):
            for y in (-1, 1):
                kit.tube("PaleWood", [spin @ Vector((x * .125, y * .125, .004)), spin @ Vector((x * .095, y * .095, .338))], [.012, .015], 8)
            kit.tube("PaleWood", [spin @ Vector((x * .115, -.115, .12)), spin @ Vector((x * .115, .115, .12))], .008, 6)
    # Caderno aberto, lápis de cor e abajur.
    for s in (-1, 1):
        cloth(kit, "Wax", lambda u, v, s=s: Vector((-.27 + s * (.003 + u * .125) - v * .02, -.05 + (v - .5) * .19, .706 + .008 * math.sin(u * math.pi) + .003 * (1 - u))), 10, 4, .004)
    for i in range(7):
        kit.box("Ash", (-.335, -.115 + i * .021, .7165), (.085, .0015, .0008), 0)
    colors = ("Red", "BookBlue", "BookGreen", "Gold", "Indigo", "Red")
    for i, color in enumerate(colors):
        x, y, turn = kit.rng.uniform(-.14, .18), kit.rng.uniform(-.20, -.12), kit.rng.uniform(0, 3)
        step = Vector((math.cos(turn), math.sin(turn), 0)) * kit.rng.uniform(.02, .045)
        middle = Vector((x, y, .7045))
        kit.tube(color, [middle - step, middle + step, middle + step * 1.18], [.0042, .0042, .001], 7)
    kit.lathe("Zinc", (.13, .14, .70), [(.036, 0), (.036, .095), (.033, .095), (.032, .01), (.002, .01)], sides=20)
    for i in range(6):
        a = i * 1.05
        kit.tube(colors[i], [(.13 + math.cos(a) * .012, .14 + math.sin(a) * .012, .712), (.13 + math.cos(a) * .032, .14 + math.sin(a) * .032, .84 + .02 * (i % 3))], .0038, 6)
    kit.lathe("BookGreen", (.36, .12, .70), [(.065, 0), (.065, .010), (.020, .022), (.002, .023)], sides=24)
    kit.tube("Steel", [(.36, .12, .72), (.365, .14, .86), (.36, .13, .98), (.335, .07, 1.045), (.32, .03, 1.04)], .006, 8)
    kit.lathe("BookGreen", (.312, .008, 1.02), [(.018, .035), (.030, .025), (.075, -.040), (.078, -.052), (.073, -.050), (.026, .018), (.002, .022)], sides=24, turn=(-.25, 0, 0))
    # Mochila escolar vermelha.
    kit.loft("RedLeather", [outline(.70, .165, w, h, .05, y) for w, h, y in ((.115, .145, .19), (.125, .155, .18), (.125, .155, .03), (.118, .148, .02))])
    kit.loft("RedLeather", [[Vector((p.x, p.y + (.012 if p.z > .30 else 0), p.z)) for p in outline(.70, .185, w, h, .05, y)] for w, h, y in ((.132, .145, .20), (.134, .147, .19), (.134, .147, .006), (.130, .143, -.002), (.115, .128, -.004))])
    for s in (-1, 1):
        kit.tube("Leather", [(.70 + s * .075, .195, .29), (.70 + s * .085, .235, .24), (.70 + s * .09, .235, .10), (.70 + s * .08, .20, .035)], .010, 6)
        kit.box("Leather", (.70 + s * .07, -.007, .075), (.022, .006, .10), .002)
        kit.box("Steel", (.70 + s * .07, -.012, .055), (.028, .005, .018), .002)


def wall_drawings(kit):
    """Desenhos de criança presos com fita. O último caiu."""
    spots = ((-.50, 1.10, .04), (-.17, 1.16, -.05), (.17, 1.09, .02), (.50, 1.13, -.09))
    for i, (x, z, tilt) in enumerate(spots):
        place = Matrix.Translation((x, 0, z)) @ Matrix.Rotation(tilt, 4, "Y")
        kit.box("Wax", place @ Vector((0, .002, 0)), (.274, .002, .214), 0, (0, tilt, 0))
        paste(kit, "KidDrawings", place, .27, .21, 4, i)
        for s in (-1, 1):
            kit.box("Beige", place @ Vector((s * .115, -.0015, .098)), (.050, .001, .018), 0, (0, tilt + s * .6, 0))


def futon(kit):
    """Futon de criança que ninguém dobrou: a coberta jogada de lado."""
    pad(kit, "Linen", (0, 0, 0), (.92, 1.52, .085), .08, .5)

    def place(u, v):
        x = -.40 + u * .98 + .10 * v
        y = .22 - v * .92
        bump = noise.noise(Vector((x * 4.5, y * 4.5, 3))) * .055 + noise.noise(Vector((x * 11, y * 9, 7))) * .020
        ridge = .085 * math.exp(-((v - .06 - .05 * math.sin(u * 5)) / .07) ** 2) + .06 * math.exp(-((u - .55 - .2 * v) / .10) ** 2)
        edge = max(0, x - .44)
        return Vector((x, y, max(.012, .105 + abs(bump) + ridge - edge * .9)))
    cloth(kit, "Indigo", place, 46, 44, .022)
    pad(kit, "Linen", (-.05, .55, .075), (.42, .25, .085), .06, 1, .16)


def futon_folded(kit):
    """O mesmo futon, dobrado em três, com o travesseiro em cima."""
    for i, material in enumerate(("Linen", "Linen", "Indigo", "Indigo")):
        pad(kit, material, (kit.rng.uniform(-.008, .008), kit.rng.uniform(-.008, .008), i * .062), (.90 - i * .01, .58 - i * .008, .075), .06)
    pad(kit, "Linen", (0, .02, .25), (.42, .25, .085), .06)


def futon_double(kit):
    """Futon de casal arrumado, com dois travesseiros."""
    pad(kit, "Linen", (0, 0, 0), (1.42, 1.72, .08), .08, .4)

    def place(u, v):
        x, y = -.735 + u * 1.47, .42 - v * 1.33
        edge = max(0, abs(x) - .66) + max(0, -.80 - y)
        bump = noise.noise(Vector((x * 3, y * 3, 1))) * .025 + noise.noise(Vector((x * 9, y * 7, 5))) * .008
        quilted = .006 * abs(math.sin(x * 11)) * abs(math.sin(y * 9))
        roll = .035 * math.exp(-(v / .05) ** 2)
        return Vector((x, y, max(.012, .100 + bump + quilted + roll - edge * .85)))
    cloth(kit, "Indigo", place, 46, 44, .025)
    for s in (-1, 1):
        pad(kit, "Linen", (s * .33, .63, .070), (.46, .27, .09), .06, 1, s * .05)


# --- Sala, altar, escritório e depósito ----------------------------------------

def low_table(kit):
    kit.loft("Lacquer", [slab(0, 0, w, d, .05, z) for w, d, z in ((.435, .335, .365), (.45, .35, .372), (.45, .35, .392), (.442, .342, .400))])
    kit.box("Wood", (0, 0, .345), (.78, .58, .045), .005)
    for x in (-.36, .36):
        for y in (-.26, .26):
            kit.loft("Lacquer", [slab(x, y, w, w, .010, z, 3) for w, z in ((.022, 0), (.026, .06), (.032, .36))])
    kit.loft("Wood", [slab(-.06, .05, w, d, .03, z) for w, d, z in ((.17, .115, .400), (.18, .125, .404), (.18, .125, .418), (.172, .117, .418), (.170, .115, .409))])
    kit.lathe("Leather", (-.12, .06, .410), [(.035, 0), (.052, .012), (.060, .040), (.050, .070), (.028, .082), (.026, .086), (.010, .092), (.009, .100), (.002, .102)])
    kit.tube("Leather", [(-.075, .05, .445), (-.045, .043, .462), (-.030, .040, .485)], [.013, .009, .007], 8)
    kit.tube("Leather", [(-.125, .005, .455), (-.13, -.035, .462), (-.132, -.075, .468)], [.009, .009, .011], 8)
    cup = [(.016, 0), (.017, .006), (.027, .020), (.030, .058), (.028, .058), (.024, .020), (.002, .012)]
    kit.lathe("Ceramic", (.03, .09, .410), cup, sides=22)
    kit.lathe("Ceramic", (.055, -.005, .410), cup, sides=22)
    kit.lathe("Ceramic", (.27, -.13, .400), cup, sides=22)
    kit.box("BlackPlastic", (-.24, -.20, .409), (.052, .165, .018), .005, (0, 0, .35))
    for i in range(12):
        spot = Vector((-.012 + (i % 3) * .012, .05 - (i // 3) * .02, 0))
        spot.rotate(Matrix.Rotation(.35, 3, "Z").to_quaternion())
        kit.box("Red" if i == 0 else "BeigeDark", Vector((-.24, -.20, .4185)) + spot, (.007, .009, .003), 0, (0, 0, .35))


def cushion(kit):
    pad(kit, "Wine", (0, 0, 0), (.60, .60, .10), .06)
    kit.lathe("Gold", (0, 0, .099), [(.012, 0), (.009, .004), (.001, .005)], sides=10)
    for x in (-1, 1):
        for y in (-1, 1):
            for k in range(5):
                a = math.atan2(y, x) + (k - 2) * .16
                kit.tube("Gold", [(x * .275, y * .275, .035), (x * .275 + math.cos(a) * .035, y * .275 + math.sin(a) * .035, .018), (x * .275 + math.cos(a) * .065, y * .275 + math.sin(a) * .065, .004)], .0025, 4)


def bookshelf(kit):
    for x in (-.685, .685):
        kit.box("Wood", (x, 0, .95), (.03, .40, 1.90), .004)
    kit.box("Wood", (0, .188, .95), (1.36, .012, 1.88), 0)
    levels = (.06, .50, .92, 1.32, 1.70)
    for z in (*levels, 1.885):
        kit.box("Wood", (0, 0, z), (1.36, .39, .026), .004)
    kit.box("Wood", (0, -.185, .024), (1.36, .02, .048), .003)
    covers = ("BookBlue", "BookGreen", "BookBrown", "Wine", "Leather", "BookBrown", "Beige")
    for level, z in enumerate(levels[:4]):
        room = levels[level + 1] - z - .05
        x = -.655
        stop = (.64, .30, .62, .10)[level]
        while x < stop:
            thick = kit.rng.uniform(.018, .048)
            tall = min(kit.rng.uniform(.19, .29), room)
            deep = kit.rng.uniform(.13, .18)
            lean = 0
            if kit.rng.random() < .07:
                x += .03
                lean = -.16
            back = kit.rng.uniform(-.03, .0)
            kit.box(kit.rng.choice(covers), (x + thick / 2, back - .03, z + .014 + tall / 2), (thick, deep, tall), .003, (0, lean, 0))
            kit.box("Wax", (x + thick / 2, back - .03, z + .0145 + tall / 2), (thick * .72, deep * .94, tall + .002), 0, (0, lean, 0))
            x += thick + .002 + (.04 if lean else 0) + (kit.rng.uniform(.05, .12) if kit.rng.random() < .05 else 0)
    # Livros deitados, caixa de fitas e rádio de pilha.
    z = levels[1] + .013
    for i in range(5):
        kit.box(covers[i], (.49, -.02, z + .019 + i * .036), (.25 - i * .012, .18, .034), .003, (0, 0, kit.rng.uniform(-.12, .12)))
    kit.loft("BeigeDark", [outline(.40, levels[3] + .118, w, h, .015, y) for w, h, y in ((.175, .10, .05), (.18, .105, .045), (.18, .105, -.05), (.175, .10, -.055))])
    kit.lathe("Dark", (.31, -.055, levels[3] + .105), [(.062, 0), (.062, -.004), (.002, -.005)], "Y", 24)
    for i in range(6):
        kit.box("BeigeDark", (.31, -.061, levels[3] + .06 + i * .018), (.115, .003, .005), 0)
    kit.box("Wax", (.475, -.057, levels[3] + .165), (.15, .004, .035), .001)
    for x in (.43, .52):
        kit.lathe("Steel", (x, -.055, levels[3] + .085), [(.018, 0), (.016, -.014), (.002, -.015)], "Y", 14)
    kit.tube("Steel", [(.55, .02, levels[3] + .22), (.62, .03, levels[3] + .33)], .0025, 5)
    kit.box("Cardboard", (.36, 0, 1.70 + .013 + .06), (.40, .28, .12), .004)
    kit.box("Cardboard", (-.30, .01, 1.70 + .013 + .055), (.55, .30, .11), .004, (0, 0, .05))


def crate(kit):
    """Caixa de madeira de ripas, 50 cm."""
    kit.box("Dark", (0, 0, .25), (.45, .45, .47), 0)
    for i in range(4):
        z = .062 + i * .125
        for s in (-1, 1):
            wobble = kit.rng.uniform(-.006, .006)
            kit.box("PaleWood", (0, s * .240, z), (.496, .014, .108), .003, (0, wobble, 0))
            kit.box("PaleWood", (s * .240, 0, z), (.014, .466, .108), .003, (wobble, 0, 0))
        kit.box("PaleWood", (0, -.186 + i * .124, .490), (.496, .108, .016), .003, (0, 0, kit.rng.uniform(-.01, .01)))
    for x in (-.225, .225):
        for y in (-.249, .249):
            kit.box("PaleWood", (x, y, .245), (.05, .012, .49), .003)
            for z in (.06, .19, .31, .44):
                kit.lathe("Iron", (x, y + math.copysign(.006, y), z), [(.005, -.001), (.005, .001), (.001, .0015)], "Y", 8)


def carton(kit):
    """Caixa de papelão com fita, uma aba levantada."""
    kit.loft("Cardboard", [slab(0, 0, w, w, .008, z, 2) for w, z in ((.246, 0), (.249, .02), (.252, .25), (.246, .46))])
    kit.box("Cardboard", (.125, 0, .467), (.246, .49, .006), .001, (0, -.05, 0))
    kit.box("Cardboard", (-.128, 0, .470), (.246, .49, .006), .001, (0, .035, 0))
    kit.box("Beige", (0, 0, .4745), (.055, .50, .002), 0)
    for y in (-.2475, .2475):
        kit.box("Beige", (0, y, .40), (.055, .010, .15), .001)
    kit.box("Dark", (-.10, -.2535, .27), (.13, .002, .008), 0, (0, .1, 0))
    kit.box("Dark", (-.12, -.2530, .24), (.08, .002, .008), 0, (0, .1, 0))


# --- Entrada -------------------------------------------------------------------

def shoe(kit, material, cx, cy, length, width, style, turn=0.0, sole="Dark"):
    """Um sapato com o bico para -Y. style: man, woman ou child."""
    inner = -1 if cx > 0 else 1
    place = Matrix.Translation((cx, cy, 0)) @ Matrix.Rotation(turn, 4, "Z")
    plan = ((0, .30, 0), (.03, .62, 0), (.12, .90, .02), (.28, 1.0, .03), (.45, .90, .02), (.60, .78, 0), (.80, .74, 0), (.94, .64, 0), (1, .36, 0))
    high = {"man": (.30, .55, .62, .70, .88, .95, 1.0, 1.05, .95), "woman": (.35, .62, .72, .74, .70, .72, .85, 1.0, .92), "child": (.40, .75, .86, .82, .72, .72, .86, 1.0, .92)}[style]
    top = {"man": .075, "woman": .055, "child": .048}[style]

    def section(i, grow, low, tall, roof=None):
        t, w, shift = plan[i]
        half = w * width / 2 * grow
        y = (t - .5) * length * (1 + (grow - 1) * .6)
        x0 = inner * shift * width * -1.2
        points = []
        for k in range(16):
            a = k * TAU / 16
            c, s = math.cos(a), math.sin(a)
            x = x0 + half * math.copysign(abs(c) ** .75, c)
            z = low + (max(0, s) ** .8) * (tall - low)
            points.append(place @ Vector((x, y, z)))
        return points
    heel = .022 if style == "woman" else .012
    kit.loft(sole, [section(i, 1.05, 0, .010 + (heel - .010) * (plan[i][0] > .6)) for i in range(9)])
    kit.loft(material, [section(i, 1, .008, .012 + top * high[i]) for i in range(9)])
    # A boca do sapato: escura, logo acima do couro.
    first = 4 if style == "man" else 3
    mouth = []
    for i in range(first, 9):
        t, w, shift = plan[i]
        half = w * width / 2 * (.62 if i not in (first, 8) else .25)
        z = .0135 + top * high[i]
        y = (t - .5) * length * (.95 if i == 8 else 1)
        x0 = inner * shift * width * -1.2
        mouth.append([place @ Vector((x0 + sx * half, y, z - dz)) for sx, dz in ((-1, .004), (-.5, 0), (.5, 0), (1, .004), (1, .012), (-1, .012))])
    kit.loft("Shadow", mouth)
    if style == "child":  # tira com botão
        y = (.52 - .5) * length
        kit.tube(material, [place @ Vector((s * width * .42, y, .010 + top * z)) for s, z in ((-1, .42), (-.7, .78), (0, .98), (.7, .78), (1, .42))], .0055, 6)
        kit.lathe("Steel", place @ Vector((-inner * width * .40, y - .004, .012 + top * .62)), [(.004, -.003), (.005, 0), (.001, .004)], sides=8)
    if style == "man":
        for i in range(4):
            y = (.33 + i * .035 - .5) * length
            kit.tube("Dark", [place @ Vector((-.016, y, .016 + top * (.76 + i * .055))), place @ Vector((.016, y + .004, .016 + top * (.76 + i * .055)))], .0022, 5)


def shoes_man(kit):
    shoe(kit, "Leather", -.058, 0, .285, .100, "man", .04)
    shoe(kit, "Leather", .058, .012, .285, .100, "man", -.07)


def shoes_woman(kit):
    shoe(kit, "BookBrown", -.048, 0, .240, .082, "woman", .03)
    shoe(kit, "BookBrown", .048, -.008, .240, .082, "woman", -.02)


def shoes_child(kit):
    shoe(kit, "RedLeather", -.040, 0, .175, .068, "child", .02)
    shoe(kit, "RedLeather", .040, 0, .175, .068, "child", -.02)


def front_door(kit):
    """Porta de correr de ripas e vidro fosco, 1,6 x 2,0 m."""
    kit.box("Wood", (0, 0, 1.985), (1.64, .075, .04), .005)
    kit.box("Wood", (0, 0, .012), (1.64, .075, .024), .004)
    for x in (-.805, .805):
        kit.box("Wood", (x, 0, 1.0), (.035, .075, 2.0), .005)
    for cx, y in ((-.385, -.018), (.385, .014)):
        kit.box("Frosted", (cx, y + .008, 1.10), (.74, .004, 1.66), 0)
        for x in (-.37, .37):
            kit.box("Wood", (cx + x, y, 1.0), (.055, .026, 1.93), .004)
        for z, h in ((.075, .11), (.33, .05), (1.925, .08), (1.18, .035)):
            kit.box("Wood", (cx, y, z), (.70, .024, h), .004)
        kit.box("Wood", (cx, y + .004, .20), (.70, .012, .24), .002)
        for i in range(12):
            kit.box("Wood", (cx - .315 + i * .0573, y - .004, 1.12), (.014, .016, 1.56), .002)
    for x in (-.035, .73):
        y = -.034 if x < 0 else -.002
        kit.box("Iron", (x, y, 1.0), (.030, .006, .11), .002)
        kit.box("Dark", (x, y - .003, 1.0), (.016, .002, .085), 0)
    kit.box("Iron", (.012, -.036, 1.12), (.045, .012, .05), .003)


def lamp_frame(kit):
    """Armação de madeira em volta do papel da luminária (.26 x .26 x .20)."""
    for z, half in ((-.104, .150), (.104, .138)):
        for s in (-1, 1):
            kit.box("Wood", (0, s * half, z), (half * 2 + .016, .016, .016), .003)
            kit.box("Wood", (s * half, 0, z), (.016, half * 2 - .016, .016), .003)
    for x in (-1, 1):
        for y in (-1, 1):
            kit.tube("Wood", [(x * .150, y * .150, -.104), (x * .138, y * .138, .104)], .008, 6)
    for s in (-1, 1):
        for x in (-.05, .05):
            kit.box("Wood", (x, s * .1445, 0), (.007, .007, .20), 0, (s * .058, 0, 0))
            kit.box("Wood", (s * .1445, x, 0), (.007, .007, .20), 0, (0, -s * .058, 0))
        kit.box("Wood", (0, s * .1445, 0), (.28, .007, .007), 0)
        kit.box("Wood", (s * .1445, 0, 0), (.007, .28, .007), 0)
    for turn in (0, math.pi / 2):
        kit.box("Wood", (0, 0, .108), (.27, .014, .010), .002, (0, 0, turn))
    kit.lathe("BlackPlastic", (0, 0, .10), [(.030, 0), (.028, .025), (.008, .040), (.006, .14)], sides=16)
    kit.tube("Linen", [(.03, 0, -.10), (.031, 0, -.205)], .0016, 5)
    kit.lathe("PaleWood", (.031, 0, -.238), [(.003, .036), (.008, .026), (.009, .006), (.002, 0)], sides=10)


def calendar(kit):
    """Folhinha parada em abril de 2007, .32 x .42."""
    kit.box("Wax", (0, .004, 0), (.324, .006, .424), .001)
    kit.box("Iron", (0, -.001, .203), (.32, .010, .016), .002)
    paste(kit, "Calendar", Matrix.Translation((0, -.0004, -.005)), .32, .40)
    kit.tube("Iron", [(0, .004, .235), (.012, 0, .222), (0, 0, .210), (-.012, 0, .222), (0, .004, .235)], .0015, 5)


def knife(kit):
    """Faca de cozinha deitada, lâmina para -Y."""
    kit.loft("Steel", [[Vector((x, y, z)) for x, z in ((-.019 * w - b, .0002), (-.019 * w - b, .0006), (.020, .0022), (.020, -.0006))] for y, w, b in ((.012, .7, 0), (.010, 1, 0), (-.08, 1, 0), (-.13, .45, 0), (-.165, -.35, 0), (-.180, -.98, 0))], smooth=False)
    kit.loft("PaleWood", [[Vector((.006 + math.cos(k * TAU / 14) * r, y, .001 + math.sin(k * TAU / 14) * r * .78)) for k in range(14)] for y, r in ((.005, .009), (.012, .0115), (.07, .0110), (.118, .0125), (.124, .008))])
    kit.lathe("Dark", (.006, .008, .001), [(.0118, 0), (.0122, .010), (.0118, .012)], "Y", 14)


# --- Jardim --------------------------------------------------------------------

def garden(kit):
    """Lago, pedras, caminho e capim seco. Origem no meio do jardim."""
    pond = Vector((-1.5, -.9, 0))

    def shore(angle, grow=1.0):
        r = 1 + .10 * math.sin(angle * 2 + 1) + .06 * math.sin(angle * 3 + 2)
        return pond + Vector((math.cos(angle) * .80 * r * grow, math.sin(angle) * .74 * r * grow, 0))
    kit.loft("Water", [[shore(k * TAU / 40, 1.04) + Vector((0, 0, z)) for k in range(40)] for z in (-.03, .006)])
    angle = 0
    while angle < TAU - .12:
        size = kit.rng.uniform(.08, .19)
        lump(kit, "Stone", shore(angle, 1.10) + Vector((0, 0, size * .15)), (size * 1.15, size * .9, size * .62), .5)
        angle += size * 1.75
    for i in range(6):
        x, y = .12 * (i % 2), 2.5 - i
        bm_shift = kit.rng.uniform(0, 9)
        loops = [[Vector((x + math.cos(k * TAU / 22) * .29 * g * (1 + .13 * math.sin(k * TAU / 22 * 3 + bm_shift) + .06 * math.sin(k * TAU / 22 * 5 + bm_shift * 2)), y + math.sin(k * TAU / 22) * .23 * g * (1 + .10 * math.sin(k * TAU / 22 * 2 + bm_shift)), z)) for k in range(22)] for g, z in ((1.02, -.02), (1.0, .012), (.93, .026), (.5, .029))]
        kit.loft("Stone", loops)
    for x, y, s in ((1.05, 1.95, .24), (2.25, .85, .30), (2.45, 1.25, .17), (-2.3, 1.9, .34), (-1.75, 2.2, .20), (2.35, -2.3, .26), (-.55, -2.35, .16)):
        lump(kit, "Stone", (x, y, s * .22), (s, s * .8, s * .75), .55, 3)
    for x, y, count, tall in ((-2.35, -.35, 30, .55), (-2.2, -1.6, 24, .45), (-.65, -1.45, 14, .35), (2.1, 1.0, 20, .38), (-2.05, 2.1, 24, .42), (2.6, -2.1, 18, .40), (1.35, 1.3, 14, .25)):
        for _ in range(count):
            base = Vector((x + kit.rng.gauss(0, .09), y + kit.rng.gauss(0, .09), 0))
            a, h = kit.rng.uniform(0, TAU), tall * kit.rng.uniform(.5, 1.1)
            lean = Vector((math.cos(a), math.sin(a), 0)) * h * kit.rng.uniform(.15, .65)
            kit.tube("DryGrass", [base, base + lean * .25 + Vector((0, 0, h * .6)), base + lean + Vector((0, 0, h * kit.rng.uniform(.65, 1)))], [.0045, .0035, .0008], 3)


def tree(kit):
    """Árvore seca e torta."""
    def grow(start, way, length, thick, depth):
        points, radii = [start], [thick]
        here, steps = start.copy(), 5 if depth > 1 else 3
        for i in range(steps):
            way = (way + Vector([kit.rng.uniform(-1, 1) for _ in range(3)]) * .30 + Vector((0, 0, .05))).normalized()
            here = here + way * length / steps
            points.append(here.copy())
            radii.append(thick * (1 - .42 * (i + 1) / steps))
        if depth == 0:
            radii[-1] = .0015
        kit.tube("Bark", points, radii, {4: 12, 3: 8, 2: 6}.get(depth, 4))
        if depth == 0:
            return
        for k in range(3 if depth > 2 else kit.rng.choice((2, 3))):
            root = points[-1] if k == 0 else points[kit.rng.randint(2, len(points) - 1)]
            a = kit.rng.uniform(0, TAU)
            out = Vector((math.cos(a), math.sin(a), kit.rng.uniform(-.1, .5)))
            grow(root, (way * .55 + out * .75).normalized(), length * kit.rng.uniform(.55, .78), radii[-1] * (.95 if k == 0 else .7) if depth > 1 else radii[-1] * .7, depth - 1)
    grow(Vector((0, 0, -.05)), Vector((.12, -.08, 1)), 1.45, .105, 4)
    for k in range(5):  # raízes
        a = k * TAU / 5 + .4
        kit.tube("Bark", [(math.cos(a) * r, math.sin(a) * r, z) for r, z in ((.02, .20), (.11, .08), (.24, .015), (.38, -.03))], [.06, .05, .032, .012], 7)


def stone_lantern(kit):
    """Lanterna de pedra. A luz fica em z=.88, dentro da câmara."""
    def tier(profile, sides=6):
        kit.lathe("Stone", (0, 0, 0), profile, sides=sides, turn=(0, 0, .2))
    tier([(.23, 0), (.23, .06), (.19, .10), (.13, .13)])
    tier([(.090, .12), (.085, .30), (.105, .345), (.105, .375), (.085, .40), (.090, .58)], 16)
    tier([(.12, .57), (.20, .64), (.225, .665), (.225, .705), (.19, .72)])
    for k in range(6):
        a = k * TAU / 6 + .2
        kit.box("Stone", (math.cos(a) * .145, math.sin(a) * .145, .87), (.042, .055, .31), .006, (0, 0, a))
    for z in (.735, 1.005):
        tier([(.165, z - .02), (.165, z + .02)])
    tier([(.18, 1.01), (.335, 1.035), (.345, 1.065), (.24, 1.11), (.13, 1.17), (.07, 1.215)])
    for k in range(6):  # pontas viradas do telhado
        a = k * TAU / 6 + .2
        lump(kit, "Stone", (math.cos(a) * .325, math.sin(a) * .325, 1.075), (.035, .035, .032), .3)
    tier([(.060, 1.20), (.085, 1.225), (.050, 1.245), (.068, 1.29), (.050, 1.335), (.006, 1.375)], 14)


# --- Corredor e reflexo --------------------------------------------------------

def arm_end(kit):
    """O que sobra no ombro arrancado: pano rasgado, linha solta e arroz.
    Origem no ombro; o braço sai para -Z e o chão fica em y=.03."""
    for k in range(9):  # tiras do pano
        a = k * TAU / 9
        rim = Vector((math.cos(a) * .021, math.sin(a) * .021, .012))
        end = rim * 1.25 + Vector((0, 0, kit.rng.uniform(.012, .034)))
        kit.tube("Cloth", [rim * .9 - Vector((0, 0, .02)), rim, end], [.008, .008, .002], 5)
    floor = .024
    line = [Vector((.004, 0, .0)), Vector((.012, .010, .035)), Vector((.02, floor, .07))]
    for i in range(34):  # caracol frouxo no chão
        a = i * .42
        line.append(Vector((.02 + .045 * math.sin(a) + i * .0035, floor, .085 + i * .0072 + .035 * math.cos(a))))
    kit.tube("Red", line, .0016, 5)
    kit.tube("Red", [(-.012, .004, .0), (-.022, .015, .03), (-.045, floor, .06), (-.075, floor, .055), (-.085, floor, .09), (-.12, floor, .10)], .0016, 5)
    for _ in range(46):
        r = abs(kit.rng.gauss(0, .055))
        a = kit.rng.uniform(-.6, math.pi + .6)
        grain(kit, Vector((math.cos(a) * r, floor + .0005, .02 + math.sin(a) * r * 1.3)))


def wet_foot(kit, side):
    """Pegada molhada de criança descalça, dedos para -Y. side: 1 direito, -1 esquerdo."""
    def puddle(cx, cy, rx, ry, sides=18):
        kit.loft("Water", [[Vector((side * cx + math.cos(k * TAU / sides) * rx * g, cy + math.sin(k * TAU / sides) * ry * g, z)) for k in range(sides)] for g, z in ((1, 0), (.96, .0016), (.7, .0024))])
    plan = ((.082, .012, 0), (.074, .021, 0), (.055, .025, 0), (.030, .020, -.006), (.005, .017, -.010), (-.020, .022, -.006), (-.042, .031, 0), (-.058, .031, .002), (-.070, .020, .004))
    outer = [(-w - c, y) for y, w, c in plan] + [(w - c * .2, y) for y, w, c in reversed(plan)]
    kit.loft("Water", [[Vector((side * -x * g, y * g, z)) for x, y in outer] for g, z in ((1, 0), (.97, .0016), (.8, .0024))])
    for cx, cy, r in ((-.024, -.087, .0105), (-.006, -.092, .0075), (.008, -.088, .0070), (.020, -.081, .0065), (.030, -.071, .0060)):
        puddle(cx, cy, r, r * 1.2, 12)
    for _ in range(5):
        r = kit.rng.uniform(.002, .006)
        puddle(kit.rng.uniform(-.07, .07), kit.rng.uniform(-.12, .11), r, r, 10)


def wet_foot_right(kit):
    wet_foot(kit, 1)


def wet_foot_left(kit):
    wet_foot(kit, -1)


def grain(kit, spot):
    a = kit.rng.uniform(0, math.pi)
    along = Vector((math.cos(a), 0, math.sin(a))) * .0034
    kit.tube("Wax", [spot - along, spot - along * .5, spot + along * .5, spot + along], [.0004, .0014, .0014, .0004], 5)


def you(kit):
    """Quem está na cadeira: só o vulto. Olhos em z=1.13."""
    body = ((.42, .165, .115, .02), (.55, .155, .105, .015), (.70, .165, .108, .01), (.82, .185, .105, .0), (.885, .195, .092, .0), (.925, .165, .075, .0), (.948, .105, .060, .0), (.965, .060, .052, -.004), (1.0, .050, .050, -.010), (1.03, .050, .052, -.016))
    kit.loft("Silhouette", [ring(rx, ry, z, cy=cy) for z, rx, ry, cy in body])
    head = ((1.005, .028, .030, -.050), (1.018, .043, .050, -.038), (1.045, .058, .073, -.026), (1.085, .068, .084, -.018), (1.13, .073, .090, -.012), (1.17, .075, .093, -.006), (1.205, .070, .086, .0), (1.235, .052, .064, .004), (1.250, .022, .028, .006))
    kit.loft("Silhouette", [ring(rx, ry, z, cy=cy) for z, rx, ry, cy in head])
    kit.loft("Silhouette", [[Vector((x * w, -.095 - d, z)) for x, d in ((-1, -.012), (-.4, .4 * o), (0, o), (.4, .4 * o), (1, -.012))] for z, w, o in ((1.085, .017, .014), (1.095, .016, .022), (1.12, .010, .010), (1.14, .009, .002))])
    for s in (-1, 1):
        kit.lathe("Silhouette", (s * .072, .0, 1.115), [(.010, 0), (.020, s * .004), (.019, s * .010), (.004, s * .012)], "X", 12)
        kit.tube("Silhouette", [(s * .07, .0, .905), (s * .135, .0, .895), (s * .180, -.002, .868), (s * .208, -.012, .80), (s * .222, -.03, .72), (s * .205, -.10, .65), (s * .15, -.26, .72), (s * .11, -.36, .745), (s * .10, -.42, .745)], [.030, .050, .058, .058, .053, .047, .036, .030, .020], 18)
    for z, r in ((.955, .066), (.972, .064)):  # gola
        kit.tube("Silhouette", [(math.cos(k * TAU / 24) * r, math.sin(k * TAU / 24) * r - .004 - .010 * (math.sin(k * TAU / 24) < 0), z) for k in range(24)], .011, 6, True)
    lump(kit, "Silhouette", (0, .020, 1.168), (.081, .098, .098), .10, 4, 3)
    for i in range(150):  # cabelo curto, desarrumado
        a = kit.rng.uniform(0, TAU)
        t = kit.rng.uniform(.0, 1)
        z = 1.15 + .10 * t
        r = math.sqrt(max(.02, 1 - (t * .92) ** 2))
        root = Vector((math.cos(a) * .080 * r, math.sin(a) * .096 * r + .016, z))
        if root.y < -.04 and z < 1.20:
            continue
        down = Vector((math.cos(a) * .012, math.sin(a) * .012 - .006, -.055 * (1 - t * .7)))
        kit.tube("Silhouette", [root * 1.0, root + down * .5 + Vector((0, 0, .008)), root + down], [.010, .008, .001], 5)


# --- Desenhos ------------------------------------------------------------------

class Page:
    """Papel onde se risca com lápis de cor. x e y de 0 a 1, y para cima."""

    def __init__(self, width, height, seed, paper=(.62, .58, .48)):
        self.rng = np.random.default_rng(seed)
        self.w, self.h = width, height
        y, x = np.mgrid[0:height, 0:width]
        self.x, self.y = x / height, y / height  # mesma escala nos dois eixos
        self.wide = width / height
        blot = sum(np.sin(self.x * f + p) * np.sin(self.y * f * 1.3 + p * 2) for f, p in ((3, 1), (7, 2), (13, 4))) / 3
        self.pixels = np.array(paper)[None, None] * (1 + .06 * blot + self.rng.normal(0, .015, (height, width)))[..., None]
        self.tooth = self.rng.random((height, width))

    def line(self, points, color, width=.012, strength=.9):
        points = [(x * self.wide, y) for x, y in points]
        near = np.full(self.x.shape, 9.0)
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            dx, dy = bx - ax, by - ay
            t = np.clip(((self.x - ax) * dx + (self.y - ay) * dy) / max(dx * dx + dy * dy, 1e-9), 0, 1)
            near = np.minimum(near, np.hypot(self.x - ax - t * dx, self.y - ay - t * dy))
        mask = np.clip((width / 2 - near) / .004 + .5, 0, 1) * (self.tooth > .22) * strength
        self.pixels = self.pixels * (1 - mask[..., None]) + np.array(color) * mask[..., None]

    def shaky(self, points, color, width=.012):
        self.line([(x + self.rng.normal(0, .004), y + self.rng.normal(0, .004)) for x, y in points], color, width)

    def circle(self, x, y, r, color, width=.012, ry=None):
        self.shaky([(x + math.cos(k * TAU / 16) * r / self.wide, y + math.sin(k * TAU / 16) * (ry or r)) for k in range(17)], color, width)

    def scribble(self, x0, x1, y0, y1, color, lines=9, width=.014):
        points = []
        for i in range(lines):
            y = y0 + (y1 - y0) * i / (lines - 1)
            points += [(x0, y), (x1, y + (y1 - y0) / lines / 2)]
        self.shaky(points, color, width)

    def person(self, x, foot, tall, color, dress=False, hair=None, hands=(None, None), face=True):
        dark = (.05, .04, .05)
        head = foot + tall * .82
        r = tall * .16
        if hair:
            for k in range(9):
                a = math.pi * k / 8
                self.shaky([(x + math.cos(a) * r / self.wide, head + math.sin(a) * r), (x + math.cos(a) * r * 1.35 / self.wide, head + math.sin(a) * r * .4 - tall * (.16 if dress else 0))], hair, .014)
        self.circle(x, head, r, dark)
        if face:
            for s in (-1, 1):
                self.circle(x + s * r * .4 / self.wide, head + r * .15, r * .06, dark, .010)
            self.shaky([(x - r * .45 / self.wide, head - r * .3), (x, head - r * .5), (x + r * .45 / self.wide, head - r * .3)], dark, .009)
        hip, neck = foot + tall * .30, foot + tall * .64
        half = tall * (.17 if dress else .09) / self.wide
        self.shaky([(x, neck), (x - half, hip), (x + half, hip), (x, neck)], color)
        self.scribble(x - half * .7, x + half * .7, hip, neck - tall * .08, color, 8)
        for s in (-1, 1):
            self.shaky([(x + s * half * .5, hip), (x + s * half * .6, foot)], dark)
            hand = hands[0 if s < 0 else 1] or (x + s * tall * .24 / self.wide, foot + tall * .38)
            self.shaky([(x, neck - tall * .05), hand], dark)

    def image(self, name, sheets=None):
        pixels = np.concatenate([s.pixels for s in sheets or [self]], axis=1)
        height, width = pixels.shape[:2]
        rgba = np.ones((height, width, 4), dtype=np.float32)
        rgba[..., :3] = np.clip(pixels, 0, 1)
        image = bpy.data.images.new(name, width, height)
        image.pixels.foreach_set(rgba.ravel())
        image.pack()
        return image


RED, BLUE, GREEN, BLACK, BROWN, YELLOW, GREY = (.55, .06, .05), (.10, .18, .45), (.12, .32, .14), (.05, .04, .05), (.28, .15, .07), (.66, .50, .10), (.36, .34, .32)


def fridge_drawing():
    """Duas crianças e um boneco, de mãos dadas."""
    page = Page(360, 280, 1)
    page.scribble(.03, .97, .05, .12, GREEN, 6)
    page.circle(.88, .86, .08, YELLOW, .02)
    left, right = (.36, .35), (.64, .35)
    page.person(.22, .11, .62, BLUE, False, BLACK, (None, left))
    page.person(.78, .11, .56, RED, True, BLACK, (right, None))
    page.person(.50, .11, .40, GREY, False, None, (left, right), False)
    page.circle(.485, .445, .014, BLACK, .016)
    for i in range(4):
        page.shaky([(.488, .24 + i * .035), (.512, .25 + i * .035)], RED, .009)
    return page.image("fridge_drawing")


def kid_drawings():
    """Casa, as duas brincando, o boneco no banho e alguém dentro do armário."""
    house, play, bath, closet = (Page(270, 210, 10 + i) for i in range(4))
    house.scribble(.03, .97, .04, .12, GREEN, 6)
    house.shaky([(.2, .12), (.2, .5), (.8, .5), (.8, .12)], BROWN, .018)
    house.shaky([(.1, .5), (.5, .82), (.9, .5), (.1, .5)], BLACK, .02)
    house.scribble(.44, .56, .13, .36, RED, 8)
    for x in (.3, .7):
        house.shaky([(x - .06, .28), (x + .06, .28), (x + .06, .42), (x - .06, .42), (x - .06, .28)], BLUE)
    play.scribble(.03, .97, .04, .10, YELLOW, 5)
    play.person(.28, .10, .62, RED, True, BLACK)
    play.person(.72, .10, .68, BLUE, False, BLACK)
    bath.shaky([(.12, .5), (.16, .12), (.84, .12), (.88, .5)], BROWN, .02)
    bath.scribble(.17, .83, .15, .42, BLUE, 13)
    bath.person(.5, .30, .52, GREY, False, None, face=False)
    bath.circle(.485, .74, .016, BLACK, .018)
    closet.shaky([(.28, .05), (.28, .92), (.72, .92), (.72, .05), (.28, .05)], BROWN, .02)
    closet.person(.5, .10, .60, BLUE, False, BLACK)
    for i in range(12):
        closet.shaky([(.30, .10 + i * .068), (.70, .11 + i * .068)], BROWN, .020)
    return house.image("kid_drawings", [house, play, bath, closet])


GLYPHS = {"0": (7, 5, 5, 5, 7), "1": (2, 6, 2, 2, 7), "2": (7, 1, 7, 4, 7), "3": (7, 1, 7, 1, 7), "4": (5, 5, 7, 1, 1), "5": (7, 4, 7, 1, 7), "6": (7, 4, 7, 5, 7), "7": (7, 1, 1, 1, 1), "8": (7, 5, 7, 5, 7), "9": (7, 5, 7, 1, 7)}


def calendar_page():
    """Abril de 2007: o dia 1 caiu num domingo."""
    page = Page(256, 320, 30, (.60, .57, .48))

    def write(text, x, y, size, color):
        for n, char in enumerate(text):
            for row, bits in enumerate(GLYPHS[char]):
                for column in range(3):
                    if bits >> (2 - column) & 1:
                        left = int((x + (n * 4 + column) * size) * page.w)
                        low = int((y - (row + 1) * size * page.w / page.h) * page.h)
                        step = max(1, round(size * page.w))
                        page.pixels[low:low + step, left:left + step] = color
    write("4", .44, .93, .034, RED)
    write("2007", .66, .885, .016, BLACK)
    page.line([(.05, .74), (.95, .74)], BLACK, .006, 1)
    for day in range(1, 31):
        row, column = divmod(day - 1, 7)
        write(str(day), .065 + column * .131, .70 - row * .135, .0125, RED if column == 0 else BLACK)
    return page.image("calendar")


def pictures():
    return {"FridgeDrawing": image_material("FridgeDrawing", fridge_drawing(), .9), "KidDrawings": image_material("KidDrawings", kid_drawings(), .9), "Calendar": image_material("Calendar", calendar_page(), .9)}


if __name__ == "__main__":
    main([clothesline, washer, washtub, laundry_basket, mannequin, counter, fridge, kids_desk, wall_drawings, futon, futon_folded, futon_double,
          low_table, cushion, bookshelf, crate, carton, shoes_man, shoes_woman, shoes_child, front_door, lamp_frame, calendar, knife,
          garden, tree, stone_lantern, arm_end, you, wet_foot_right, wet_foot_left],
         {"mannequin": (1.6, .65), "washer": (1.6, .6), "fridge": (2.2, .85), "shoes_child": (.5, .02), "shoes_man": (.6, .03), "arm_end": (.5, .0), "you": (1.5, .8), "tree": (5, 1.4), "knife": (.4, 0)},
         pictures)
