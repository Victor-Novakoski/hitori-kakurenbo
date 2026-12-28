"""Modela o que só o encerramento usa e exporta assets/furniture/ending_*.glb.

Uso: blender --background --factory-startup --python tools/blender/endings.py -- [pasta de fotos]

Mesmas regras de furniture.py e ritual.py, de onde vêm as peças e as mãos. Na rua,
as janelas usam o material "Window", que scripts/endings/outside.gd troca pelo chuvisco.
"""
import math
import sys
import types
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from furniture import ARGS, OUT, Kit, arc, main, make_materials  # noqa: E402
from props import lump  # noqa: E402

TAU = math.tau
# ritual.py exporta assim que é importado: aqui só interessam as funções das mãos.
ritual = types.ModuleType("ritual")
ritual.__file__ = str(Path(__file__).resolve().parent / "ritual.py")
exec(compile(Path(ritual.__file__).read_text().rsplit("main()", 1)[0], ritual.__file__, "exec"), ritual.__dict__)


def ending_clock(kit):
    """Relógio de parede de pêndulo. Origem no eixo dos ponteiros; as costas em y=.06.
    Ponteiros e pêndulo se mexem: são de scripts/endings/wall_clock.gd."""
    kit.lathe("Wood", (0, .06, 0), [(.150, 0), (.158, .006), (.158, .085), (.146, .100), (.130, .104), (.126, .092)], "Y", 40, (0, 0, math.pi))
    kit.lathe("Enamel", (0, -.020, 0), [(.128, 0), (.128, .004)], "Y", 40, (0, 0, math.pi))
    for i in range(60):
        a = i * TAU / 60
        big = i % 5 == 0
        r = .108 if big else .114
        size = (.0055 if i % 15 else .010, .002, .022) if big else (.0018, .002, .007)
        kit.box("BlackPlastic", (math.sin(a) * r, -.0245, math.cos(a) * r), size, 0, (0, a, 0))
    # Caixa do pêndulo, com o vão aberto na frente.
    for x in (-.088, .088):
        kit.box("Wood", (x, .015, -.255), (.022, .09, .26), .004)
    kit.box("Wood", (0, .015, -.385), (.198, .096, .024), .006)
    kit.box("Wood", (0, .015, -.405), (.150, .080, .020), .006)
    kit.box("Dark", (0, .052, -.255), (.170, .012, .25), 0)
    for s in (-1, 1):
        lump(kit, "Wood", (s * .105, .015, -.150), (.026, .040, .030), .1)
    kit.lathe("Iron", (0, -.027, 0), [(.007, 0), (.007, .006), (.002, .008)], "Y", 12, (0, 0, math.pi))


def ending_ash(kit):
    """O que sobra na lanterna: cinza, arroz queimado e um pedaço de linha."""
    for x, y, w, h in ((0, 0, .072, .013), (-.030, .018, .045, .017), (.032, -.012, .040, .015)):
        lump(kit, "Ash", (x, y, .003), (w, w * .8, h), .22, 3, 3.0)
    for _ in range(26):
        a, r = kit.rng.uniform(0, TAU), .075 * math.sqrt(kit.rng.random())
        kit.box("Dark", (math.cos(a) * r, math.sin(a) * r * .8, .014), (.007, .003, .003), .001, (kit.rng.uniform(-.3, .3), 0, a * 3))
    kit.tube("Red", [(-.045, -.060, .008), (-.020, -.052, .016), (.004, -.062, .013), (.030, -.050, .015), (.055, -.068, .004)], .0011, 5)


def house(kit, x, width, floors, y=0.0):
    """Casa de rua com telhado de duas águas. A frente é y; devolve onde pôr as janelas."""
    depth, tall = 6.0, 2.75 * floors
    kit.box("PlasterDark", (x, y + depth / 2, tall / 2), (width, depth, tall), 0)
    kit.box("Wood", (x, y - .03, 2.72), (width, .10, .12), 0)
    kit.box("Wood", (x, y - .02, .35), (width, .06, .70), 0)
    rise, over = 1.5, .55
    roof = [[Vector((x + s * (width / 2 + .35), y - over, tall - .15)), Vector((x + s * (width / 2 + .35), y + depth / 2, tall + rise)), Vector((x + s * (width / 2 + .35), y + depth + over, tall - .15)), Vector((x + s * (width / 2 + .35), y + depth + over, tall - .32)), Vector((x + s * (width / 2 + .35), y + depth / 2, tall + rise - .2)), Vector((x + s * (width / 2 + .35), y - over, tall - .32))] for s in (-1, 1)]
    kit.loft("Zinc", roof, smooth=False)
    kit.box("Zinc", (x, y + depth / 2, tall + rise), (width + .8, .30, .18), .04)
    for floor in range(floors):
        count = 2 if width > 5 else 1
        for i in range(count):
            wx = x + (i - (count - 1) / 2) * width * .46 + kit.rng.uniform(-.2, .2)
            wz = floor * 2.75 + 1.55
            w, h = kit.rng.choice([(1.5, 1.05), (1.2, 1.0), (1.75, 1.05)])
            # A parte inteira do UV diz qual janela é: cada TV acende na sua vez.
            kit.picture("Window", (wx, y - .045, wz), w, h, 0, 1, int(x * 7 + 200) + floor * 3 + i)
            for s in (-1, 0, 1):
                kit.box("Wood", (wx + s * w / 2, y - .06, wz), (.05, .05, h + .06), 0)
            for s in (-1, 1):
                kit.box("Wood", (wx, y - .06, wz + s * h / 2), (w + .06, .06, .05), 0)


def ending_street(kit):
    """A rua diante do portão: x ao longo dela, as casas em y=5.5, de frente para -Y."""
    kit.box("Asphalt", (0, 2.6, -.06), (56, 5.2, .1), 0)
    kit.box("Stone", (0, 5.25, -.02), (56, .45, .12), 0)
    kit.box("PlasterDark", (0, 9.5, -.08), (56, 8.6, .08), 0)
    x = -25.0
    while x < 25:
        width = kit.rng.uniform(4.4, 7.2)
        house(kit, x + width / 2, width, kit.rng.choice([1, 2, 2]), 7.0 + kit.rng.uniform(-.4, .5))
        x += width + kit.rng.uniform(.9, 1.8)
    x = -25.0
    while x < 25:  # muros baixos, com um vão de portão
        length = kit.rng.uniform(3.2, 4.6)
        kit.box("Stone", (x + length / 2, 5.55, .5), (length, .16, 1.0), 0)
        kit.box("Stone", (x + length / 2, 5.55, 1.02), (length + .06, .24, .06), 0)
        x += length + 1.3
    tops = []
    for x in (-18, -6.5, 5, 16.5):
        kit.lathe("Stone", (x, 5.0, 0), [(.15, 0), (.10, 7.2)], sides=10)
        for z in (6.9, 6.35):
            kit.box("Iron", (x, 5.0, z), (.10, 1.5, .10), 0)
        kit.lathe("Iron", (x + .22, 5.0, 5.4), [(.02, 0), (.20, .03), (.20, .62), (.02, .66)], sides=12)
        tops.append(x)
    for a, b in zip([-30, *tops], [*tops, 28]):
        for y, z, sag in ((4.35, 6.98, .45), (5.0, 6.98, .55), (5.65, 6.98, .40), (4.5, 6.43, .6)):
            kit.tube("Iron", arc((a, y, z), (b, y, z), sag, 12), .014, 4)


def ending_grip(materials):
    """O antebraço de criança que sai da água e segura um pulso. O pulso segurado
    passa pela origem ao longo de Y; o braço dela vai para +Y, para baixo."""
    bm = bmesh.new()
    joints, tips = [], []
    fingers, hold = [], .0315

    def around(degrees, y, r):
        a = math.radians(degrees)
        return (math.cos(a) * (hold + r), y, math.sin(a) * (hold + r), r)
    for i, (y, reach) in enumerate(((-.030, 178), (-.013, 196), (.004, 190), (.020, 166))):
        r = .0072 - .0005 * abs(i - 1.2)
        fingers.append([around(18, y * .8 + .004, r + .0014), around(66, y, r + .0008), around(66 + (reach - 66) * .5, y - .002, r), around(reach, y - .003, r - .0008)])
    fingers.append([around(-18, .030, .0092), around(-62, .018, .0082), around(-104, .006, .0074), around(-138, -.002, .0066)])
    for points in fingers:
        ritual.finger(bm, points, joints, tips)
    palm, wrist = (.052, .010, -.002), (.066, .070, -.014)
    for points in fingers[:4]:
        ritual.chain(bm, [(*wrist, .0135), (.058, .036 + points[0][1] * .5, -.004, .0125), points[0]], .003)
    ritual.chain(bm, [(*wrist, .0135), (.054, .044, -.012, .0125), fingers[4][0]], .003)
    ritual.blob(bm, palm, (.013, .030, .020))
    ritual.chain(bm, [(*wrist, .0150), (.074, .110, -.010, .0165), (.090, .190, -.022, .0205), (.106, .300, -.054, .0235), (.122, .420, -.118, .0250), (.136, .540, -.205, .0270), (.146, .640, -.290, .0280)], .004)
    hand = ritual.melt("Hand", bm, .0013, 4, 9000)
    ritual.skin(hand, joints, tips, materials)
    kit = Kit(1)
    for points, width in zip(fingers, (.0080, .0084, .0080, .0068, .0092)):
        a, b = Vector(points[-2][:3]), Vector(points[-1][:3])
        way = (b - a).normalized()
        up = Vector((b.x, 0, b.z)).normalized()
        ritual.nail_plate(kit, b + up * points[-1][3] * .93 - way * .004, way, up, width, .0088)
    return [hand, kit.finish("Nails", materials)]


def extra():
    made = {}
    for name, color in (("Window", (.45, .52, .6)), ("PlasterDark", (.20, .19, .175)), ("Asphalt", (.05, .052, .056))):
        made[name] = bpy.data.materials.new(name)
        shader = made[name].node_tree.nodes["Principled BSDF"]
        shader.inputs["Base Color"].default_value = (*color, 1)
        shader.inputs["Roughness"].default_value = .95
    return made


def export_grip():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials = make_materials()
    ritual.tint_skin(materials["Skin"])
    pieces = ending_grip(materials)
    bpy.ops.object.select_all(action="DESELECT")
    for piece in pieces:
        piece.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT / "ending_grip.glb"), export_format="GLB", use_selection=True, export_yup=True, export_animations=False)
    if ARGS:
        # Um cilindro no lugar do pulso, só para a foto.
        kit = Kit(1)
        kit.tube("Indigo", [(0, -.2, 0), (0, .08, 0)], .030, 20)
        ritual.photograph("ending_grip", [*pieces, kit.finish("Wrist", materials)], ARGS[0])


if __name__ == "__main__":
    main([ending_clock, ending_ash, ending_street], {"ending_clock": (1.1, -.1), "ending_ash": (.4, .01), "ending_street": (24, 3)}, extra)
    export_grip()
