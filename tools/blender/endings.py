"""Modela o que só o encerramento usa e exporta assets/furniture/ending_*.glb.

Uso: blender --background --factory-startup --python tools/blender/endings.py -- [pasta de fotos]

Mesmas regras de furniture.py e ritual.py, de onde vêm as peças e as mãos. A rua do
final em que amanhece sai de street.py.
"""
import math
import sys
import types
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from furniture import ARGS, OUT, Kit, main, make_materials  # noqa: E402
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


def ending_grip(materials):
    """O antebraço de criança que sai da água e segura um pulso. O pulso segurado
    passa pela origem ao longo de Y; o braço dela vai para +Y, para baixo."""
    bm = bmesh.new()
    fingers, hold = [], .0315

    def around(degrees, y, r):
        a = math.radians(degrees)
        return (math.cos(a) * (hold + r), y, math.sin(a) * (hold + r), r)
    for i, (y, reach) in enumerate(((-.030, 178), (-.013, 196), (.004, 190), (.020, 166))):
        r = .0072 - .0005 * abs(i - 1.2)
        fingers.append([around(18, y * .8 + .004, r + .0014), around(66, y, r + .0008), around(66 + (reach - 66) * .5, y - .002, r), around(reach, y - .003, r - .0008)])
    fingers.append([around(-18, .030, .0092), around(-62, .018, .0082), around(-104, .006, .0074), around(-138, -.002, .0066)])
    digits = [ritual.Digit(points, (points[-1][0], 0, points[-1][2]), width) for points, width in zip(fingers, (.0094, .0098, .0094, .0080, .0102))]
    for digit in digits:
        digit.flesh(bm, .0012, .35, .46)
    palm, wrist = (.052, .010, -.002), (.066, .070, -.014)
    for points in fingers[:4]:
        ritual.chain(bm, [(*wrist, .0135), (.058, .036 + points[0][1] * .5, -.004, .0125), points[0]], .003)
    ritual.chain(bm, [(*wrist, .0135), (.054, .044, -.012, .0125), fingers[4][0]], .003)
    ritual.blob(bm, palm, (.013, .030, .020))
    ritual.chain(bm, [(*wrist, .0150), (.074, .110, -.010, .0165), (.090, .190, -.022, .0205), (.106, .300, -.054, .0235), (.122, .420, -.118, .0250), (.136, .540, -.205, .0270), (.146, .640, -.290, .0280)], .004)
    hand = ritual.melt("Hand", bm, .0012, 4, 16000)
    ritual.skin(hand, digits, materials)
    return [hand, ritual.nails("Nails", hand, digits, materials, .0006, fine=2)]


def export_grip():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials = make_materials()
    ritual.tint_skin(materials)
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
    main([ending_clock, ending_ash], {"ending_clock": (1.1, -.1), "ending_ash": (.4, .01)})
    export_grip()
