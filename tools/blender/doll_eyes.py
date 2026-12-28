"""Modela o que só aparece no capítulo 5, visto pelos olhos do boneco.

Uso: blender --background --factory-startup --python tools/blender/doll_eyes.py -- [pasta de fotos [modelo ...]]

Mesmas regras de furniture.py. doll_eyes_arms.glb tem duas peças, ArmLeft e
ArmRight, com a origem no cotovelo e a mão para baixo: scripts/doll_eyes/arms.gd as
gira. O pano, a sujeira e a costura são os de doll.py, em malha e textura mais finas,
porque os braços ficam a um palmo da câmera.
"""
import math
import sys
import types
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from furniture import ARGS, OUT, Kit, altar, make_materials, photograph  # noqa: E402

ELBOW = .455


def load_doll():
    """doll.py se executa ao ser importado: aqui entram só as funções dele."""
    doll = types.ModuleType("doll")
    doll.__file__ = str(HERE / "doll.py")
    source = (HERE / "doll.py").read_text().rsplit("\nmain()", 1)[0]
    exec(compile(source, doll.__file__, "exec"), doll.__dict__)
    return doll


# --- Os braços -----------------------------------------------------------------

def shape_arm(doll, bm, side):
    wrist = (side * .165, -.012, .245)
    doll.chain(bm, [(side * .122, .004, .58, .023), (side * .134, .006, .475, .0185), (side * .14, .002, .452, .0195), (side * .152, -.004, .35, .0185), (side * .16, -.008, .28, .0165), (*wrist, .0125)], .004)
    doll.chain(bm, [(*wrist, .015), (side * .168, -.016, .205, .0185), (side * .169, -.02, .185, .0180)], .003)
    # Um pouco curvados para dentro, cada um a seu modo.
    for i, (length, curl) in enumerate(((.080, .016), (.104, .012), (.097, .020), (.070, .026))):
        y = -.043 + i * .0155
        doll.chain(bm, [(side * .169, y, .19, .0082), (side * .171, y - .004 + .0025 * i, .19 - length * .55, .0074), (side * (.171 - curl), y - .010 + .005 * i, .19 - length, .0060)], .002)


def sew_arm(doll, tree, side, material):
    bm = bmesh.new()
    # Amarrado no cotovelo e no pulso, com a ponta sobrando.
    for z, x, radius in ((.462, .137, .022), (.247, .165, .017)):
        for turn in range(3):
            loop = []
            for k in range(17):
                angle = k * math.tau / 16
                guess = Vector((side * x + math.cos(angle) * radius, math.sin(angle) * radius - .004, z + turn * .0028 + .002 * math.sin(angle)))
                spot, normal, _, _ = tree.find_nearest(guess)
                loop.append(spot + normal * .0008)
            doll.thread(bm, loop, .0011, 6)
    knot, normal, _, _ = tree.find_nearest(Vector((side * .165, -.04, .25)))
    for drop, out in ((.034, .012), (.022, .017)):
        doll.thread(bm, [knot + normal * (.001 + out * t) + Vector((side * .004 * t, 0, -drop * t * t)) for t in (0, .25, .5, .75, 1)], .0009, 5)
    # A emenda do antebraço, por cima e por baixo.
    for face in (-1, 1):
        for i in range(13):
            z = .432 - i * .0135
            x = side * (.143 + i * .0015)
            hit, _ = doll.on_front(tree, x, z, face)
            if hit and i not in (4, 9):
                doll.stitch(bm, tree, hit + Vector((-.006, 0, .003)), hit + Vector((.006, 0, -.003)), .0009)
    return doll.part("Thread", bm, material, None)


def arms():
    doll = load_doll()
    doll.VOXEL = .0015
    highs, lows, trees = {}, {}, {}
    cloth = doll.raw_cloth()
    # bake() espera uma peça chamada Body.
    for key, name, side in (("Body", "ArmLeft", -1), ("Right", "ArmRight", 1)):
        highs[key] = doll.sculpt(name, lambda bm, side=side: shape_arm(doll, bm, side))
        highs[key].data.materials.append(cloth)
        doll.TRIANGLES[key] = 9000
        lows[key] = doll.lighten(key, highs[key])
    doll.bake(highs, lows)
    dark = doll.plain("OldThread", (.028, .02, .014), .95)
    made = []
    for key, name, side in (("Body", "ArmLeft", -1), ("Right", "ArmRight", 1)):
        low = lows[key]
        trees[key] = BVHTree.FromPolygons([v.co for v in low.data.vertices], [p.vertices for p in low.data.polygons])
        thread = sew_arm(doll, trees[key], side, dark)
        doll.select([low, thread], low)
        bpy.ops.object.join()
        low.data.transform(Matrix.Translation((-side * .14, 0, -ELBOW)))
        low.name = low.data.name = name
        made.append(low)
    for high in highs.values():
        bpy.data.objects.remove(high)
    return made


# --- A casa de antes --------------------------------------------------------------

def fusuma(kit):
    """Porta de correr fechada: ocupa um vão de .96 x 1.95 e deixa um dedo de luz no chão."""
    kit.box("Linen", (0, 0, .978), (.90, .020, 1.86), 0)
    for x in (-.468, .468):
        kit.box("Lacquer", (x, 0, .980), (.030, .034, 1.916), .004)
    for z in (.036, 1.924):
        kit.box("Lacquer", (0, 0, z), (.93, .034, .028), .004)
    for side in (-1, 1):  # puxador fundo, dos dois lados
        kit.lathe("Iron", (.385, side * .0105, .84), [(.036, 0), (.036, side * .004), (.030, side * .005), (.028, side * .001), (.002, side * .001)], "Y", 24)
        kit.box("Cloth", (0, side * .0105, .44), (.90, .002, .60), 0)  # barra de papel mais escuro
        kit.box("Lacquer", (0, side * .011, .745), (.90, .003, .010), 0)


CUP = [(.018, 0), (.019, .006), (.031, .020), (.036, .070), (.0335, .070), (.029, .022), (.002, .012)]


def tea_cup(kit):
    """Chá deixado pela metade."""
    kit.lathe("Ceramic", (0, 0, 0), CUP, sides=26)
    kit.lathe("BookGreen", (0, 0, .040), [(.0312, 0), (.0312, .0015), (.001, .0015)], sides=26)


def tea_cup_broken(kit):
    """A mesma xícara, no chão: um pedaço maior, os cacos e o chá."""
    sides = 26
    rows = [[Vector((math.cos(k * math.tau / sides) * r, math.sin(k * math.tau / sides) * r, h)) for k in range(17)] for r, h in CUP]
    lay = Matrix.Translation((0, 0, .030)) @ Matrix.Rotation(1.75, 4, "X") @ Matrix.Rotation(-2.0, 4, "Z")
    bm = bmesh.new()
    grid = [[bm.verts.new(lay @ p) for p in row] for row in rows]
    for a, b in zip(grid, grid[1:]):
        for k in range(16):
            bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
    kit.absorb(bm, "Ceramic", None, True)
    for i in range(9):
        a, away = i * 2.4 + kit.rng.uniform(-.3, .3), kit.rng.uniform(.07, .26)
        spot = Vector((math.cos(a) * away, math.sin(a) * away, .0025))
        size = kit.rng.uniform(.007, .022)
        corners = [spot + Vector((math.cos(k * math.tau / 4 + a) * size * kit.rng.uniform(.5, 1.1), math.sin(k * math.tau / 4 + a) * size * kit.rng.uniform(.5, 1.1), 0)) for k in range(4)]
        kit.loft("Ceramic", [corners, [c + Vector((0, 0, .0035 + size * .12 * (k % 2))) for k, c in enumerate(corners)]], smooth=False)
    # O chá correu para um lado só.
    puddle = []
    for k in range(40):
        a = k * math.tau / 40
        r = .085 + .025 * math.sin(a * 3 + 1) + .012 * math.sin(a * 7) + .11 * max(0, math.cos(a - .6)) ** 3
        puddle.append((math.cos(a) * r, math.sin(a) * r))
    kit.loft("Water", [[Vector((x * s, y * s, z)) for x, y in puddle] for s, z in ((1, .0006), (.97, .0018))], smooth=False)


def photo_down(kit):
    """Moldura deitada com o retrato para baixo. De quem é, não se vê."""
    kit.box("Wood", (0, 0, .010), (.205, .265, .012), .003)
    for x in (-.106, .106):
        kit.box("Lacquer", (x, 0, .010), (.020, .292, .020), .004)
    for y in (-.137, .137):
        kit.box("Lacquer", (0, y, .010), (.226, .020, .020), .004)
    for x in (-.090, .090):  # trincos do fundo
        kit.box("Iron", (x, 0, .0175), (.030, .008, .002), 0)
    # O pé de apoio, fechado: nunca foi aberto.
    kit.box("Cardboard", (0, -.02, .0185), (.055, .17, .004), .001)
    kit.lathe("Iron", (0, .066, .0205), [(.006, 0), (.005, .002), (.001, .0025)], sides=12)


class EarlyKit(Kit):
    """O altar quando o pai ainda não estava nele."""

    def box(self, material, center, size, *rest):
        if abs(center[0] + .095) > .001:
            super().box(material, center, size, *rest)

    def picture(self, material, center, *rest):
        if abs(center[0] + .095) > .001:
            super().picture(material, center, *rest)


def altar_early(kit):
    altar(kit)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials = make_materials()
    only = ARGS[1:]
    views = {"fusuma": (3.6, .95), "tea_cup": (.35, .03), "tea_cup_broken": (.7, 0), "photo_down": (.7, 0), "altar_early": (2.0, .7)}
    pieces = {}
    for seed, name in enumerate(["doll_eyes_arms", *views]):
        if only and name not in only:
            continue
        if name == "doll_eyes_arms":
            made = arms()
        else:
            # A mesma semente do altar em furniture.py, para ele não mudar de um dia para o outro.
            kit = EarlyKit(5) if name == "altar_early" else Kit(seed)
            globals()[name](kit)
            made = [kit.finish(name, materials)]
            pieces[name] = made[0]
        bpy.ops.object.select_all(action="DESELECT")
        for piece in made:
            piece.select_set(True)
        bpy.context.view_layer.objects.active = made[0]
        bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_animations=False)
        print("TRI", name, sum(len(p.data.polygons) for p in made))
        for piece in made:
            piece.hide_render = True
    if ARGS:
        photograph(pieces, ARGS[0], {name: views[name] for name in pieces})


main()
