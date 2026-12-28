"""Modela os móveis da casa e exporta assets/furniture/*.glb.

Uso: blender --background --factory-startup --python tools/blender/furniture.py -- [pasta de fotos]

Origem no chão, frente em -Y (vira +Z no Godot), medidas em metros. As telas da
TV e do computador, a água e as colisões ficam em tools/build_scenes.gd.
As cores daqui valem para as fotos; no jogo, scripts/furniture_import.gd troca
os materiais pelo nome. Nenhum material de terceiros.
"""
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

OUT = Path(__file__).resolve().parents[2] / "assets" / "furniture"
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

# nome: (cor, aspereza, metal)
PALETTE = {
    "Wood": ((.2, .115, .07), .65, 0), "PaleWood": ((.33, .22, .13), .55, 0), "Lacquer": ((.018, .012, .011), .22, 0),
    "BlackPlastic": ((.03, .03, .032), .45, 0), "Beige": ((.42, .37, .26), .6, 0), "BeigeDark": ((.24, .21, .15), .6, 0),
    "Glass": ((.006, .009, .009), .06, 0), "Iron": ((.022, .021, .021), .4, .4), "Steel": ((.4, .4, .4), .35, .9),
    "Gold": ((.55, .36, .1), .38, .8), "Cloth": ((.4, .36, .29), 1, 0), "Red": ((.3, .015, .015), .6, 0),
    "Ash": ((.3, .29, .27), 1, 0), "Wax": ((.6, .55, .42), .6, 0), "Dark": ((.004, .004, .004), 1, 0),
    "Linen": ((.52, .49, .42), 1, 0), "FadedRed": ((.30, .11, .09), 1, 0), "Indigo": ((.10, .13, .22), 1, 0), "Wine": ((.20, .04, .06), 1, 0),
    "Enamel": ((.50, .49, .43), .4, 0), "Zinc": ((.30, .32, .33), .5, 0), "RedLeather": ((.34, .03, .025), .45, 0), "Leather": ((.06, .04, .03), .5, 0),
    "Cardboard": ((.34, .24, .14), .95, 0), "Wicker": ((.36, .25, .13), .8, 0), "Tile": ((.4, .48, .48), .3, 0), "Ceramic": ((.45, .47, .47), .3, 0),
    "BookBlue": ((.07, .10, .16), .8, 0), "BookGreen": ((.07, .12, .08), .8, 0), "BookBrown": ((.20, .12, .07), .8, 0),
    "Stone": ((.34, .35, .35), .95, 0), "Bark": ((.13, .10, .08), 1, 0), "DryGrass": ((.24, .21, .12), 1, 0), "Water": ((.01, .02, .03), .03, 0),
    "Frosted": ((.10, .13, .17), .5, 0), "Shadow": ((.03, .03, .035), .9, 0), "Silhouette": ((.02, .02, .023), 1, 0),
}
ROUND = 28


class Kit:
    """Junta peças de vários materiais numa malha só."""

    def __init__(self, seed):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.names = []
        self.rng = random.Random(seed)

    def slot(self, name):
        if name not in self.names:
            self.names.append(name)
        return self.names.index(name)

    def absorb(self, bm, material, matrix=None, smooth=False):
        if matrix:
            bmesh.ops.transform(bm, matrix=matrix, verts=bm.verts)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        index = self.slot(material)
        copy = {v: self.bm.verts.new(v.co) for v in bm.verts}
        for face in bm.faces:
            made = self.bm.faces.new([copy[v] for v in face.verts])
            made.material_index, made.smooth = index, smooth
        bm.free()

    def box(self, material, center, size, bevel=.004, turn=(0, 0, 0)):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        bmesh.ops.scale(bm, vec=size, verts=bm.verts)
        if bevel:
            bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(bevel, min(size) * .4), segments=2, profile=.5, affect="EDGES")
        self.absorb(bm, material, Matrix.Translation(center) @ Euler(turn).to_matrix().to_4x4())

    def loft(self, material, loops, start=True, end=True, smooth=True):
        """Pele entre contornos com o mesmo número de pontos."""
        bm = bmesh.new()
        rings = [[bm.verts.new(p) for p in loop] for loop in loops]
        for a, b in zip(rings, rings[1:]):
            for k in range(len(a)):
                bm.faces.new((a[k], a[(k + 1) % len(a)], b[(k + 1) % len(a)], b[k]))
        if start:
            bm.faces.new(rings[0])
        if end:
            bm.faces.new(rings[-1])
        self.absorb(bm, material, None, smooth)

    def lathe(self, material, center, profile, axis="Z", sides=ROUND, turn=None):
        """Torno: profile é uma lista de (raio, altura)."""
        spin = {"Z": Matrix.Identity(4), "X": Matrix.Rotation(math.pi / 2, 4, "Y"), "Y": Matrix.Rotation(math.pi / 2, 4, "X")}[axis]
        place = Matrix.Translation(center) @ (Euler(turn).to_matrix().to_4x4() if turn else Matrix.Identity(4)) @ spin
        loops = [[place @ Vector((math.cos(k * math.tau / sides) * r, math.sin(k * math.tau / sides) * r, h)) for k in range(sides)] for r, h in profile]
        self.loft(material, loops)

    def tube(self, material, points, radius, sides=8, closed=False, flat=1.0):
        points = [Vector(p) for p in points]
        radii = radius if isinstance(radius, list) else [radius] * len(points)
        loops, side = [], None
        for i, point in enumerate(points):
            before = points[i - 1] if i or closed else point
            after = points[(i + 1) % len(points)] if i + 1 < len(points) or closed else point
            along = (after - before).normalized()
            side = along.orthogonal().normalized() if side is None else (side - along * side.dot(along)).normalized()
            up = along.cross(side)
            loops.append([point + (side * math.cos(k * math.tau / sides) + up * math.sin(k * math.tau / sides)) * radii[i] for k in range(sides)])
        if flat != 1.0:  # achatado contra a mesa
            loops = [[Vector((p.x, p.y, points[i].z + (p.z - points[i].z) * flat)) for p in loop] for i, loop in enumerate(loops)]
        if closed:
            loops.append(loops[0])
        self.loft(material, loops, not closed, not closed)

    def picture(self, material, center, width, height, tilt, columns, column):
        bm_index = self.slot(material)
        place = Matrix.Translation(center) @ Matrix.Rotation(tilt, 4, "X")
        corners = [(-1, -1, 0, 0), (1, -1, 1, 0), (1, 1, 1, 1), (-1, 1, 0, 1)]
        face = self.bm.faces.new([self.bm.verts.new(place @ Vector((x * width / 2, 0, z * height / 2))) for x, z, _, _ in corners])
        face.material_index = bm_index
        for loop, (_, _, u, v) in zip(face.loops, corners):
            loop[self.uv].uv = ((column + u) / columns, v)

    def finish(self, name, materials):
        mesh = bpy.data.meshes.new(name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        for material in self.names:
            mesh.materials.append(materials[material])
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        return obj


def outline(cx, cz, half_width, half_height, corner, y, steps=5):
    """Retângulo de cantos redondos no plano da frente."""
    points = []
    for quarter, (sx, sz) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        for i in range(steps + 1):
            angle = (quarter + i / steps) * math.pi / 2
            points.append(Vector((cx + sx * (half_width - corner) + math.cos(angle) * corner, y, cz + sz * (half_height - corner) + math.sin(angle) * corner)))
    return points


def arc(a, b, sag, count=10):
    """Curva de a até b que desce [sag] no meio."""
    a, b = Vector(a), Vector(b)
    return [a.lerp(b, i / count) - Vector((0, 0, sag * math.sin(i / count * math.pi))) for i in range(count + 1)]


# --- Móveis ------------------------------------------------------------------

def tv(kit):
    """Tela de .54 x .40 com o centro em z=.70 e y=-.235."""
    # Rack baixo, com fitas de vídeo dentro.
    kit.box("Wood", (0, 0, .385), (.94, .54, .03), .006)
    kit.box("Wood", (0, 0, .045), (.90, .50, .03))
    for x in (-.435, .435):
        kit.box("Wood", (x, 0, .21), (.03, .50, .33))
    kit.box("Wood", (0, .235, .21), (.86, .02, .33))
    kit.box("Wood", (.10, 0, .21), (.02, .48, .32))
    for x in (-.4, .4):
        for y in (-.2, .2):
            kit.box("Wood", (x, y, .015), (.05, .05, .03))
    kit.box("Wood", (.265, -.235, .21), (.31, .018, .30))  # porta
    kit.lathe("Steel", (.14, -.246, .21), [(.004, 0), (.011, .006), (.011, .012), (.002, .014)], "Y")
    kit.box("BlackPlastic", (-.17, -.02, .105), (.38, .36, .085), .006)  # videocassete
    kit.box("Glass", (-.23, -.201, .118), (.18, .004, .026), 0)
    kit.box("Steel", (-.06, -.202, .10), (.05, .004, .012), 0)
    x = -.40
    while x < .04:
        kit.box("BlackPlastic", (x, -.10 + kit.rng.uniform(-.02, .02), .243), (.024, .19, .19 - .02 * (kit.rng.random() < .2)), .002, (0, kit.rng.uniform(-.03, .03), 0))
        kit.box("Ash", (x, -.197, .25), (.016, .004, .10), 0)
        x += .0275
    # Gabinete do tubo.
    c, o = (0, .68), (0, .70)
    kit.loft("BlackPlastic", [outline(*c, .325, .262, .03, -.235), outline(*c, .34, .28, .035, -.225), outline(*c, .34, .28, .035, -.02), outline(*c, .315, .255, .04, .04), outline(0, .66, .20, .17, .05, .20), outline(0, .66, .17, .14, .05, .215)], False)
    kit.loft("BlackPlastic", [outline(*c, .325, .262, .03, -.235), outline(*c, .322, .259, .03, -.268), outline(*c, .314, .251, .03, -.274), outline(*o, .280, .211, .045, -.274), outline(*o, .262, .192, .045, -.243), outline(*o, .262, .192, .045, -.226)], False, False)
    kit.loft("Glass", [outline(*o, .272, .202, .04, y) for y in (-.2265, -.220)], smooth=False)
    for i in range(9):
        kit.box("Dark", (-.27 + i * .016, -.2745, .455), (.006, .002, .034), 0)
    for x, r in ((.255, .017), (.205, .013), (.165, .009)):
        kit.lathe("Steel", (x, -.273, .455), [(r, 0), (r, .012), (r * .8, .016), (.001, .016)], "Y", 18)
    kit.box("Steel", (0, -.2745, .455), (.07, .002, .012), 0)
    # Antena torta, com papel-alumínio na ponta.
    kit.lathe("BlackPlastic", (0, -.06, .958), [(.045, 0), (.045, .012), (.02, .03), (.002, .032)])
    for tip in ((-.27, -.04, 1.40), (.17, -.10, 1.47)):
        base = Vector((0, -.06, .985))
        kit.tube("Steel", [base, base.lerp(Vector(tip), .5) + Vector((.004, 0, 0)), tip], [.0032, .0026, .0018], 6)
        end = Vector(tip)
        kit.tube("Steel", [end - (end - base).normalized() * .05, end - (end - base).normalized() * .02, end + Vector((0, 0, .006))], [.006, .011, .004], 7)


def crt(kit):
    """Tela de .32 x .25 com o centro em z=.94 e y=-.175. Tampo da mesa em z=.72."""
    kit.box("Wood", (0, 0, .705), (1.34, .62, .03), .005)
    for x in (-.63, .63):
        kit.box("Wood", (x, 0, .345), (.03, .56, .69))
    kit.box("Wood", (0, .26, .45), (1.24, .02, .46))
    kit.box("Dark", (-.447, -.01, .345), (.345, .50, .66), 0)
    for i in range(3):  # gavetas
        kit.box("Wood", (-.44, -.275, .585 - i * .21), (.338, .02, .203))
        kit.tube("Steel", [(-.49, -.287, .60 - i * .21), (-.49, -.302, .60 - i * .21), (-.39, -.302, .60 - i * .21), (-.39, -.287, .60 - i * .21)], .0035, 6)
    kit.box("Wood", (-.265, 0, .345), (.02, .54, .66))
    # Monitor.
    c, o = (0, .935), (0, .94)
    kit.loft("Beige", [outline(*c, .20, .166, .014, -.17), outline(*c, .206, .172, .018, -.165), outline(*c, .206, .172, .018, -.05), outline(*c, .185, .155, .03, .0), outline(0, .925, .125, .105, .03, .17), outline(0, .925, .11, .09, .03, .185)], False)
    kit.loft("Beige", [outline(*c, .20, .166, .014, -.17), outline(*c, .198, .164, .014, -.196), outline(*c, .192, .158, .014, -.20), outline(*o, .165, .130, .02, -.20), outline(*o, .155, .120, .02, -.181), outline(*o, .155, .120, .02, -.168)], False, False)
    kit.loft("Glass", [outline(*o, .16, .125, .02, y) for y in (-.169, -.163)], smooth=False)
    kit.lathe("Beige", (0, -.02, .72), [(.13, 0), (.13, .012), (.06, .024), (.06, .05), (.002, .05)])
    for i in range(4):
        kit.box("BeigeDark", (.09 + i * .018, -.201, .786), (.010, .004, .006), 0)
    kit.lathe("BeigeDark", (.17, -.199, .786), [(.008, 0), (.008, .005), (.001, .006)], "Y", 14)
    for i in range(7):
        kit.box("BeigeDark", (0, -.02 + i * .012, 1.103 - i * .0004), (.22, .004, .008), 0)
    # Papéis colados no monitor e teclado gasto.
    kit.box("Wax", (-.182, -.2015, 1.03), (.045, .001, .045), 0, (0, .09, 0))
    kit.box("Beige", (-.03, -.248, .732), (.42, .125, .018), .005, (.06, 0, 0))
    for row in range(5):
        for key in range(15):
            if row == 4 and 3 <= key <= 9:
                continue
            kit.box("BeigeDark" if key in (0, 14) else "Beige", (-.215 + key * .0262, -.206 - row * .0215, .7475 - row * .0013), (.021, .017, .009), 0)
    kit.box("Beige", (-.03 - .015, -.292, .7424), (.17, .017, .009), 0)
    kit.box("Dark", (.30, -.23, .7215), (.17, .14, .003), 0)
    kit.loft("Beige", [[Vector((.30 + math.cos(k * math.tau / 20) * .028 * s, -.235 + math.sin(k * math.tau / 20) * .046 * s, z)) for k in range(20)] for s, z in ((.96, .723), (1, .730), (.9, .744), (.55, .752), (.1, .754))])
    kit.tube("BeigeDark", [(.30, -.19, .727), (.31, -.12, .724), (.27, -.02, .724), (.31, .12, .724), (.36, .27, .724)], .0025, 5)
    # Gabinete.
    kit.box("Beige", (.49, .03, .925), (.18, .42, .40), .006)
    for z in (1.075, 1.03):
        kit.box("BeigeDark", (.49, -.182, z), (.150, .006, .038), .002)
        kit.box("Dark", (.49, -.1855, z - .004), (.135, .002, .003), 0)
    kit.box("BeigeDark", (.49, -.182, .99), (.105, .006, .022), .002)
    kit.lathe("BeigeDark", (.49, -.180, .925), [(.013, 0), (.013, .006), (.001, .008)], "Y", 18)
    for i in range(8):
        kit.box("Dark", (.49, -.1805, .855 - i * .012), (.12, .002, .005), 0)


def wardrobe(kit):
    """Ripas na mesma altura de antes: é por elas que o jogador espia."""
    for x in (-.54, .54):
        kit.box("Wood", (x, 0, .95), (.04, .70, 1.90))
        for y in (-.325, .325):
            kit.box("Wood", (x * 1.03, y, .95), (.055, .05, 1.90), .006)
    kit.box("Wood", (0, 0, 1.905), (1.18, .75, .03), .007)
    kit.box("Wood", (0, 0, 1.875), (1.14, .72, .03), .005)
    kit.box("Wood", (0, .337, .95), (1.06, .014, 1.86), 0)
    kit.box("Wood", (0, 0, .03), (1.06, .68, .03))
    kit.box("Wood", (0, -.345, .018), (1.10, .03, .036), .005)
    for x in (-.505, .505):
        kit.box("Wood", (x, -.352, .955), (.05, .026, 1.83), .005)
    for z in (.045, 1.852):
        kit.box("Wood", (0, -.352, z), (1.06, .026, .034), .004)
    for i in range(14):
        lean = .22 + kit.rng.uniform(-.05, .05)
        slip = kit.rng.uniform(-.004, .004)
        roll = kit.rng.uniform(-.003, .003)
        if i == 10:  # uma ripa soltou de um lado
            roll = .017
        kit.box("Wood", (0, -.35, .08 + i * .135 + slip), (.985, .012, .062), .004, (lean, roll, 0))
    # Puxadores de ferro e dobradiças.
    for x in (-.505, .505):
        kit.lathe("Iron", (x, -.365, .99), [(.021, 0), (.021, .003), (.012, .005), (.002, .005)], "Y", 18)
    kit.tube("Iron", [(.505 + math.sin(k * math.tau / 16) * .022, -.374 - .004 * (1 - math.cos(k * math.tau / 16)), .968 + math.cos(k * math.tau / 16) * .022) for k in range(16)], .003, 6, True)
    for z in (.28, 1.62):
        kit.box("Iron", (-.525, -.367, z), (.07, .004, .045), .001)


def ofuro(kit):
    """Banheira funda de madeira. Borda em z=.43; a água fica em build_scenes.gd."""
    long_side, deep, rim = .87, .67, .43

    def staves(center, length, axis):
        count = round(length / .125)
        for i in range(count):
            offset = -length / 2 + (i + .5) * length / count
            height = rim - .03
            spot = (center[0] + offset, center[1], height / 2) if axis == "X" else (center[0], center[1] + offset, height / 2)
            size = (length / count - .003, .045 + kit.rng.uniform(-.003, .003), height)
            kit.box("PaleWood", spot, size if axis == "X" else (size[1], size[0], height), .005)

    staves((0, -deep + .035), long_side * 2, "X")
    staves((0, deep - .03), long_side * 2, "X")
    staves((long_side - .035, 0), deep * 2 - .12, "Y")
    staves((-long_side + .03, 0), deep * 2 - .12, "Y")
    kit.box("PaleWood", (0, -deep + .045, rim - .015), (long_side * 2 + .01, .10, .03), .008)
    kit.box("PaleWood", (0, deep - .045, rim - .015), (long_side * 2, .09, .03), .008)
    for x in (long_side - .045, -long_side + .045):
        kit.box("PaleWood", (x, 0, rim - .0155), (.09, deep * 2 - .195, .029), .008)
    kit.box("Dark", (0, 0, .02), (long_side * 2 - .1, deep * 2 - .1, .02), 0)
    for z in (.10, .32):  # cintas de cobre escurecido
        kit.box("Iron", (0, -deep + .008, z), (long_side * 2 + .006, .006, .022), .001)
        kit.box("Iron", (long_side - .008, 0, z), (.006, deep * 2, .022), .001)
    # Torneira na parede, pingando sobre a água.
    kit.tube("Steel", [(-.35, .665, .74), (-.35, .56, .745), (-.35, .49, .735), (-.35, .455, .70), (-.35, .45, .665)], [.013, .013, .0125, .012, .0125], 12)
    for x in (-.43, -.27):
        kit.lathe("Steel", (x, .665, .74), [(.024, 0), (.022, .008), (.010, .012), (.010, .035), (.002, .036)], "Y", 18)
        kit.box("Steel", (x, .615, .74), (.060, .012, .012), .004)
        kit.box("Steel", (x, .615, .74), (.012, .012, .060), .004)
    # Tampas encostadas na parede, balde e banquinho.
    for i in range(3):
        kit.box("PaleWood", (1.03 + i * .165, .60 - i * .004, .43), (.155, .022, .86), .005, (-.11, kit.rng.uniform(-.02, .02), 0))
        for z in (.15, .70):
            kit.box("PaleWood", (1.03 + i * .165, .578 - i * .004 + (z - .43) * .11, z), (.14, .018, .035), .004, (-.11, 0, 0))
    kit.lathe("PaleWood", (1.12, -.28, 0), [(.095, 0), (.112, .15), (.112, .155), (.103, .155), (.09, .02), (.002, .02)])
    for z, r in ((.03, .0985), (.115, .1085)):
        kit.lathe("Iron", (1.12, -.28, z), [(r, 0), (r + .003, .002), (r + .004, .012), (r + .001, .014)])
    kit.box("PaleWood", (1.33, .05, .185), (.27, .19, .025), .006, (0, 0, .3))
    for s in (-1, 1):
        kit.box("PaleWood", (1.33 + s * .095 * math.cos(.3), .05 + s * .095 * math.sin(.3), .087), (.022, .17, .174), .005, (0, 0, .3))


def sewing(kit):
    """Máquina de pedal, sem marca. Tampo em z=.70, com 1,2 de largura."""
    kit.box("Wood", (0, 0, .68), (1.22, .62, .04), .008)
    kit.box("Wood", (0, 0, .635), (1.06, .50, .05))
    for x in (-.47, .47):
        kit.box("Wood", (x, -.03, .53), (.19, .46, .17))
        kit.box("Wood", (x, -.262, .53), (.165, .012, .145), .005)
        kit.lathe("Gold", (x, -.268, .53), [(.004, 0), (.010, .006), (.010, .013), (.002, .016)], "Y", 14)
    # Pés de ferro fundido.
    for x in (-.40, .40):
        for s in (-1, 1):
            kit.tube("Iron", [(x, s * .25, .02), (x, s * .20, .10), (x, s * .09, .24), (x, s * .075, .34), (x, s * .17, .48), (x, s * .22, .62)], [.020, .015, .013, .013, .014, .018], 8)
            kit.tube("Iron", [(x, s * (.135 + math.cos(k * .7) * .045 * (1 - k / 11)), .40 + math.sin(k * .7) * .045 * (1 - k / 11)) for k in range(11)], .006, 6)
            kit.box("Iron", (x, s * .255, .012), (.045, .09, .024), .006)
        kit.tube("Iron", [(x, -.09, .24), (x, .09, .24)], .010, 8)
        kit.tube("Iron", [(x, -.19, .10), (x, .19, .10)], .010, 8)
    for z, y in ((.24, 0), (.44, .10)):
        kit.tube("Iron", arc((-.40, y, z), (.40, y, z), .03), .009, 8)
    for i in range(9):  # pedal de grade
        kit.box("Iron", (-.16 + i * .04, -.02, .085), (.012, .26, .010), .002, (.12, 0, 0))
    for y in (-.145, .105):
        kit.box("Iron", (0, y, .085 - .12 * -(y + .02)), (.36, .018, .014), .003)
    kit.tube("Iron", [(.29, .10 + math.cos(k * math.tau / 28) * .15, .27 + math.sin(k * math.tau / 28) * .15) for k in range(28)], .010, 8, True)
    for k in range(5):
        angle = k * math.tau / 5 + .3
        kit.tube("Iron", [(.29, .10, .27), (.29, .10 + math.cos(angle) * .15, .27 + math.sin(angle) * .15)], .006, 6)
    kit.tube("Dark", [(.262, .03, .40), (.262, .02, .60), (.262, .012, .80)], .003, 5)
    # Cabeçote: base, coluna, braço e agulha.
    kit.box("Iron", (0, 0, .718), (.43, .19, .036), .008)
    for y in (-.088, .088):
        kit.box("Gold", (0, y, .7365), (.39, .003, .001), 0)
    for x in (-.195, .195):
        kit.box("Gold", (x, 0, .7365), (.003, .175, .001), 0)
    body = [((.15, .734), .050), ((.152, .78), .039), ((.152, .84), .036), ((.146, .89), .043), ((.115, .925), .046), ((.05, .932), .036), ((-.04, .932), .033), ((-.11, .932), .036), ((-.155, .928), .041), ((-.178, .922), .034)]
    kit.tube("Iron", [(x, 0, z) for (x, z), _ in body], [r for _, r in body], 18)
    kit.box("Iron", (-.152, 0, .892), (.058, .062, .115), .014)
    kit.box("Steel", (-.1815, 0, .895), (.003, .048, .085), .001)
    kit.tube("Steel", [(-.152, -.008, .85), (-.152, -.008, .775)], .0045, 8)
    kit.tube("Steel", [(-.152, -.008, .776), (-.152, -.008, .742)], [.0018, .0006], 6)
    kit.tube("Steel", [(-.152, .012, .85), (-.152, .012, .752)], .004, 8)
    kit.box("Steel", (-.152, -.006, .749), (.022, .034, .004), .001)
    kit.lathe("Steel", (-.152, 0, .984 - .02), [(.007, 0), (.007, .018), (.011, .02), (.011, .025), (.002, .027)], "Z", 14)
    for z in (.812, .826):  # filetes dourados
        kit.tube("Gold", [(.152 + math.cos(k * math.tau / 20) * .0378, math.sin(k * math.tau / 20) * .0378, z) for k in range(20)], .0009, 4, True)
    for s in (-1, 1):
        kit.tube("Gold", [(-.09 + i * .013, s * (.0335 + .0008), .934 + math.sin(i * 1.25) * .009) for i in range(13)], .0011, 4)
    # Volante, carretel e linha até a agulha.
    kit.lathe("Iron", (.190, 0, .895), [(.016, 0), (.016, .026), (.050, .028), (.064, .026), (.069, .034), (.064, .044), (.050, .040), (.014, .044), (.002, .045)], "X")
    kit.lathe("Steel", (.234, 0, .895), [(.017, 0), (.017, .006), (.002, .008)], "X", 18)
    kit.tube("Steel", [(.08, 0, .965), (.08, 0, 1.03)], .002, 6)
    kit.lathe("PaleWood", (.08, 0, .972), [(.014, 0), (.014, .004), (.008, .007), (.008, .037), (.014, .040), (.014, .044), (.002, .044)], "Z", 16)
    kit.lathe("Cloth", (.08, 0, .979), [(.008, 0), (.0125, .003), (.012, .027), (.008, .030)], "Z", 16)
    kit.tube("Cloth", [(.068, -.004, .995), (-.05, -.03, .975), (-.152, -.034, .955), (-.158, -.036, .85), (-.153, -.014, .775)], .0008, 4)
    # Pano que ficou no meio da costura.
    bm = bmesh.new()
    rows = []
    for i in range(15):
        row = []
        for j in range(13):
            u, v = i / 14, j / 12
            x = -.30 + u * .24 + .012 * math.sin(v * 5)
            if j < 9:  # em cima da mesa
                y = .13 - j / 8 * .43
                z = .7420 + .003 * math.sin(u * 9 + v * 4) if abs(y) < .15 else .7065 + .004 * (1 + math.sin(u * 13 + v * 7))
            else:  # passa da quina e cai
                y = -.320 - .004 * (j - 9) * (1 + math.sin(u * 11))
                z = .7055 - (j - 9) * (.055 + .010 * math.sin(u * 8))
            row.append(bm.verts.new((x, y, z)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for k in range(12):
            bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=.0015)
    kit.absorb(bm, "Cloth", None, True)


def altar(kit):
    """Altar da família aberto. Três retratos e um lugar vazio."""
    kit.box("Lacquer", (0, 0, .03), (.92, .50, .06), .008)
    kit.box("Lacquer", (0, .01, .25), (.86, .46, .40))
    for i, z in enumerate((.15, .33)):
        for x in (-.21, .21):
            kit.box("Lacquer", (x, -.225, z), (.395, .016, .155), .006)
            kit.lathe("Gold", (x, -.233, z), [(.016, 0), (.016, .002), (.004, .004), (.004, .012), (.009, .016), (.002, .019)], "Y", 16)
    kit.box("Lacquer", (0, 0, .465), (.92, .50, .03), .006)
    kit.box("Gold", (0, -.251, .465), (.90, .002, .006), 0)
    # Vão dourado com degraus.
    for x in (-.42, .42):
        kit.box("Lacquer", (x, .01, .85), (.04, .46, .74))
        kit.box("Gold", (x * .948, .03, .85), (.002, .38, .72), 0)
        kit.tube("Gold", [(x * .93, -.205, .48), (x * .93, -.205, 1.20)], .009, 10)
    kit.box("Lacquer", (0, .235, .85), (.86, .02, .74))
    kit.box("Gold", (0, .2235, .85), (.80, .002, .72), 0)
    kit.box("Lacquer", (0, .15, .60), (.78, .15, .24))
    kit.box("Lacquer", (0, .03, .54), (.78, .13, .12))
    for y, z in ((.0745, .714), (-.0355, .594)):
        kit.box("Gold", (0, y, z), (.78, .002, .006), 0)
    # Telhado.
    for z, w, d, h in ((1.235, .92, .50, .03), (1.262, .96, .53, .025), (1.29, .90, .49, .03)):
        kit.box("Lacquer", (0, 0, z), (w, d, h), .008)
    kit.box("Gold", (0, -.266, 1.262), (.94, .002, .006), 0)
    for i in range(16):  # franja entalhada
        x = -.375 + i * .05
        kit.lathe("Gold", (x, -.215, 1.205), [(.026, 0), (.026, .008), (.002, .010)], "Y", 12)
    # Portas dobradas para fora.
    for s in (-1, 1):
        hinge = Vector((s * .445, -.235, .85))
        first = Vector((s * .16, -.13, 0))
        second = Vector((s * -.03, -.20, 0))
        for start, step in ((hinge, first), (hinge + first, second)):
            middle = start + step / 2
            yaw = math.atan2(step.y, step.x)
            kit.box("Lacquer", middle, (step.length, .018, .73), .005, (0, 0, yaw))
            normal = Vector((-step.y, step.x, 0)).normalized()
            for f in (-1, 1):
                kit.box("Gold", middle + normal * f * .0095, (step.length * .72, .001, .60), 0, (0, 0, yaw))
                kit.box("Lacquer", middle + normal * f * .0100, (step.length * .66, .001, .58), 0, (0, 0, yaw))
    # Avós em cima, o pai embaixo, e ao lado dele um vazio.
    for column, (x, y, z) in enumerate(((-.25, .13, .72), (.25, .13, .72), (-.095, .025, .60))):
        tilt = -.16
        width, height = .125, .16
        center = Vector((x, y, z + height / 2 + .004))
        kit.box("Lacquer", center, (width, .012, height), .003, (tilt, 0, 0))
        out = Matrix.Rotation(tilt, 3, "X") @ Vector((0, -.0068, 0))
        kit.picture("Portraits", center + out, width - .026, height - .03, tilt, 3, column)
    # Velas, incenso, sino e a tigela de arroz.
    for x in (-.30, .30):
        kit.lathe("Gold", (x, -.08, .48), [(.030, 0), (.030, .006), (.008, .014), (.007, .06), (.022, .068), (.022, .072), (.002, .073)], "Z", 18)
        tall = .085 if x < 0 else .05
        kit.lathe("Wax", (x, -.08, .553), [(.010, 0), (.0095, tall), (.004, tall + .002), (.001, tall + .001)], "Z", 12)
        kit.tube("Dark", [(x, -.08, .553 + tall), (x + .002, -.08, .565 + tall)], .001, 4)
    kit.lathe("Gold", (0, -.12, .48), [(.026, 0), (.026, .006), (.045, .025), (.050, .055), (.052, .058), (.046, .058), (.043, .046), (.002, .048)])
    kit.lathe("Ash", (0, -.12, .5265), [(.043, 0), (.03, .004), (.002, .006)], "Z", 18)
    for x, lean in ((-.010, .06), (.004, -.03), (.013, .10)):
        kit.tube("Red", [(x, -.12, .53), (x + lean * .07, -.12, .60 + x)], .0011, 5)
    kit.lathe("Red", (.17, -.13, .48), [(.045, 0), (.050, .010), (.042, .018), (.002, .020)])
    kit.lathe("Gold", (.17, -.13, .497), [(.018, 0), (.034, .014), (.037, .038), (.034, .038), (.030, .014), (.002, .008)])
    kit.lathe("Lacquer", (-.16, -.12, .48), [(.018, 0), (.016, .010), (.034, .030), (.037, .042), (.034, .042), (.002, .034)])
    kit.lathe("Wax", (-.16, -.12, .513), [(.033, 0), (.028, .016), (.012, .026), (.002, .027)], "Z", 18)


def empty_doll(kit):
    """O boneco antes do arroz: pano murcho, deitado de costas na mesa."""
    kit.tube("Cloth", [(0, -.075, .012), (.002, -.06, .013), (0, -.01, .013), (-.002, .05, .013), (0, .085, .012), (0, .095, .012)], [.030, .046, .042, .036, .030, .012], 16, flat=.22)
    kit.tube("Cloth", [(0, .085, .014), (.001, .10, .014), (.003, .125, .015), (.004, .155, .015), (.004, .178, .014)], [.012, .030, .040, .036, .012], 16, flat=.25)
    for s in (-1, 1):
        kit.tube("Cloth", [(s * .02, .07, .011), (s * .055, .055, .011), (s * .085, -.005, .010), (s * .080, -.07, .010), (s * .088 + .008, -.115, .009), (s * .088 + .01, -.128, .009)], [.012, .014, .012, .011, .013, .005], 10, flat=.35)
        kit.tube("Cloth", [(s * .022, -.065, .011), (s * .030, -.12, .011), (s * .024 + .01, -.17, .010), (s * .032 + .012, -.205, .010), (s * .034 + .012, -.216, .010)], [.018, .017, .015, .015, .005], 10, flat=.32)
    # Rasgo aberto na barriga, por onde entra o arroz.
    kit.loft("Dark", [[Vector((math.cos(k * math.tau / 16) * .006 * w + .003 * math.sin(k * math.tau / 16 * 2), -.022 + math.sin(k * math.tau / 16) * .040 * w, .0235 + z)) for k in range(16)] for w, z in ((1, 0), (.8, .0006))], smooth=False)
    kit.lathe("BlackPlastic", (.016, .135, .0245), [(.009, 0), (.009, .002), (.006, .003), (.001, .002)], "Z", 16)
    for i in range(26):
        x = -.040 + i * .0032 + kit.rng.uniform(-.002, .002)
        if .004 < x < .028:
            continue
        bend = kit.rng.uniform(-.010, .010)
        end = kit.rng.uniform(.02, .075)
        kit.tube("Dark", [(x * .5, .180, .018), (x, .160, .026), (x * 1.15 + bend * .4, .11, .025), (x * 1.3 + bend, end, .022)], [.0016, .0026, .0022, .0005], 5)


def rice(kit):
    """Saco de arroz amarrado, um pouco aberto."""
    def ring(rx, ry, z, waves=0.0):
        return [Vector((math.cos(k * math.tau / 28) * rx * (1 + waves * math.sin(k * math.tau / 28 * 7)), math.sin(k * math.tau / 28) * ry * (1 + waves * math.sin(k * math.tau / 28 * 7)), z + .003 * math.sin(k * 1.7))) for k in range(28)]
    kit.loft("Cloth", [ring(.075, .058, .003), ring(.098, .078, .018), ring(.103, .082, .06), ring(.094, .075, .115), ring(.066, .054, .150, .05), ring(.030, .027, .168, .12), ring(.028, .025, .176, .14), ring(.048, .042, .196, .16), ring(.058, .050, .212, .18)], True, True)
    for z in (.169, .174):
        kit.tube("PaleWood", [(math.cos(k * math.tau / 16) * .033, math.sin(k * math.tau / 16) * .030, z) for k in range(16)], .0026, 6, True)
    kit.box("Wax", (0, -.0815, .072), (.085, .003, .055), 0, (-.06, 0, 0))
    kit.box("Red", (0, -.0835, .072), (.020, .002, .038), 0, (-.06, 0, 0))
    for _ in range(14):
        kit.box("Wax", (kit.rng.uniform(-.13, .13), kit.rng.uniform(-.15, -.09), .002), (.006, .0025, .0025), .001, (0, 0, kit.rng.uniform(0, 3)))


def spool(kit):
    """Carretel de linha vermelha com a agulha espetada."""
    kit.lathe("PaleWood", (0, 0, 0), [(.026, 0), (.028, .003), (.026, .008), (.013, .012), (.013, .050), (.026, .054), (.028, .059), (.026, .062), (.007, .062), (.006, .05), (.001, .05)])
    kit.lathe("Red", (0, 0, .011), [(.013, 0), (.0225, .003), (.024, .02), (.0225, .037), (.013, .040)])
    for i in range(9):
        kit.tube("Red", [(math.cos(k * math.tau / 20) * .0232, math.sin(k * math.tau / 20) * .0232, .016 + i * .0036 + .0012 * math.sin(k * math.tau / 20)) for k in range(20)], .0011, 4, True)
    kit.tube("Steel", [(.010, -.026, .058), (.004, -.0245, .035), (-.003, -.027, .008)], [.0009, .0009, .0003], 6)
    kit.tube("Red", [(.010, -.026, .057), (.022, -.036, .03), (.030, -.05, .0015), (.05, -.06, .0015), (.055, -.035, .0015), (.08, -.045, .0015)], .0009, 4)


# --- Materiais, exportação e fotos -------------------------------------------

def portraits():
    """Três retratos desbotados: só vultos, sem rosto que dê para reconhecer."""
    width, height = 128, 168
    rng = np.random.default_rng(11)
    sheet = np.zeros((height, width * 3))
    y, x = np.mgrid[0:height, 0:width]
    x, y = (x - width / 2) / width, y / height
    for i, (head, hair, coat) in enumerate(((.155, .30, .12), (.150, .34, .20), (.165, .12, .06))):
        back = .50 - .25 * np.hypot(x, y - .6)
        torso = 1 / (1 + np.exp((y - .36 + (np.abs(x) * 1.55) ** 2.2) * 60))
        neck = 1 / (1 + np.exp((np.abs(x) - .07) * 80)) * ((y > .28) & (y < .5))
        skull = 1 / (1 + np.exp((np.hypot(x / head, (y - .60) / (head * 1.02)) - 1) * 14))
        cap = 1 / (1 + np.exp((np.hypot(x / (head * 1.12), (y - .635) / (head * 1.05)) - 1) * 14))
        tone = back * (1 - torso) + coat * torso
        tone = tone * (1 - neck) + .46 * neck
        tone = tone * (1 - cap) + (.05 + hair * (i == 1 or i == 0)) * cap
        face = .56 - .12 * np.exp(-((y - .625) / .022) ** 2) * (np.abs(x) < .1) - .10 * np.exp(-((y - .535) / .012) ** 2 - (x / .04) ** 2)
        tone = tone * (1 - skull) + face * skull
        sheet[:, i * width:(i + 1) * width] = tone
    for _ in range(5):  # desfoca
        sheet = (sheet + np.roll(sheet, 1, 0) + np.roll(sheet, -1, 0) + np.roll(sheet, 1, 1) + np.roll(sheet, -1, 1)) / 5
    sheet = np.clip(sheet + rng.normal(0, .02, sheet.shape), 0, 1)
    pixels = np.ones((height, width * 3, 4), dtype=np.float32)
    for channel, tint in enumerate((1.0, .92, .76)):
        pixels[..., channel] = sheet * tint
    image = bpy.data.images.new("portraits", width * 3, height)
    image.pixels.foreach_set(pixels.ravel())
    image.pack()
    return image


def image_material(name, image, roughness):
    material = bpy.data.materials.new(name)
    material.use_backface_culling = True
    node = material.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    shader = material.node_tree.nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = roughness
    material.node_tree.links.new(node.outputs["Color"], shader.inputs["Base Color"])
    return material


def make_materials():
    made = {}
    for name, (color, rough, metal) in PALETTE.items():
        material = bpy.data.materials.new(name)
        material.use_backface_culling = True
        shader = material.node_tree.nodes["Principled BSDF"]
        shader.inputs["Base Color"].default_value = (*color, 1)
        shader.inputs["Roughness"].default_value = rough
        shader.inputs["Metallic"].default_value = metal
        made[name] = material
    made["Portraits"] = image_material("Portraits", portraits(), .3)
    return made


def photograph(pieces, folder, views):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = 640, 560
    scene.world = bpy.data.worlds.new("Dark")
    scene.world.color = (.02, .02, .024)
    for position, energy in (((-1.6, -2.4, 2.4), 70), ((2.2, -1.4, 1.6), 25)):
        data = bpy.data.lights.new("Lamp", "AREA")
        data.energy, data.size = energy, .6
        lamp = bpy.data.objects.new("Lamp", data)
        bpy.context.collection.objects.link(lamp)
        lamp.location = position
        lamp.rotation_euler = (Vector((0, 0, .6)) - Vector(position)).to_track_quat("-Z", "Y").to_euler()
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    bpy.context.collection.objects.link(camera)
    scene.camera = camera
    for name in views:
        piece = pieces[name]
        for other in pieces.values():
            other.hide_render = other is not piece
        away, height = views[name]
        camera.location = (-away * .45, -away, height + away * .35)
        camera.rotation_euler = (Vector((.15 if name == "ofuro" else 0, 0, height)) - camera.location).to_track_quat("-Z", "Y").to_euler()
        camera.data.lens = 42
        scene.render.filepath = str(Path(folder) / f"{name}.png")
        bpy.ops.render.render(write_still=True)


def main(builders, views, extra=None):
    """views: nome -> (distância, altura) da foto de conferência."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials = make_materials()
    materials.update(extra() if extra else {})
    OUT.mkdir(parents=True, exist_ok=True)
    pieces = {}
    for seed, build in enumerate(builders):
        name = {"crt": "computer"}.get(build.__name__, build.__name__)
        kit = Kit(seed)
        build(kit)
        piece = kit.finish(name, materials)
        pieces[name] = piece
        bpy.ops.object.select_all(action="DESELECT")
        piece.select_set(True)
        bpy.context.view_layer.objects.active = piece
        bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_animations=False)
        piece.data.calc_loop_triangles()
        print("TRI", name, len(piece.data.loop_triangles), len(kit.names))
    if ARGS:
        photograph(pieces, ARGS[0], views)


if __name__ == "__main__":
    main([tv, crt, wardrobe, ofuro, sewing, altar, empty_doll, rice, spool], {"tv": (1.9, .65), "computer": (1.7, .8), "wardrobe": (3.6, .95), "ofuro": (3.0, .3), "sewing": (1.9, .6), "altar": (2.0, .7), "empty_doll": (.5, .02), "rice": (.5, .1), "spool": (.25, .03)})
