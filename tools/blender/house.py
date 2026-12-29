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
from props import cloth, ring, shell, slab  # noqa: E402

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


def pull(kit, x, y, z, tall=.085, wide=.030):
    """Puxador embutido de porta de correr, com a frente em -Y."""
    kit.box("Iron", (x, y, z), (wide, .004, tall), .001)
    kit.box("Dark", (x, y - .002, z), (wide * .6, .002, tall * .78), 0)


def knob(kit, x, y, z):
    kit.lathe("Iron", (x, y, z), [(.013, 0), (.013, .003), (.005, .006), (.005, .012), (.010, .016), (.008, .022), (.001, .023)], "Y", 14)


def dish_cupboard(kit):
    """Armário de louça baixo, de 0,90 x 0,40 e tampo em z=1,00. Em cima, folhas de treliça
    com a louça atrás; no meio, gavetas; embaixo, folhas de tábua."""
    kit.box("Wood", (0, 0, .985), (.93, .42, .03), .006)
    kit.box("Wood", (0, .19, .50), (.86, .012, .94), 0)
    for x in (-.43, .43):
        kit.box("Wood", (x, 0, .50), (.035, .39, .94), .004)
    kit.box("Wood", (0, .01, .03), (.84, .34, .06), .003)
    for z in (.07, .455, .60, .955):
        kit.box("Wood", (0, 0, z), (.83, .385, .022), .003)
    kit.box("Dark", (0, .02, .26), (.82, .30, .36), 0)
    # A louça, vista pelas treliças.
    kit.box("Wood", (0, .05, .775), (.82, .26, .012), 0)
    for x, tall in ((-.30, 5), (-.13, 3), (.12, 6), (.31, 4)):
        for i in range(tall):
            kit.lathe("Ceramic", (x, .04, .612 + i * .016), [(.030, 0), (.062, .012), (.066, .024), (.060, .024), (.028, .006), (.002, .006)], sides=16)
    for x in (-.33, -.24, -.10, .02, .20, .30):
        kit.lathe("Ceramic", (x + kit.rng.uniform(-.01, .01), .04, .782), [(.018, 0), (.020, .008), (.032, .030), (.035, .062), (.032, .062), (.020, .012), (.002, .012)], sides=16)
    for i, x in enumerate((-.21, .21)):
        y = -.172 - .014 * i
        for s in (-1, 1):
            kit.box("Wood", (x + s * .195, y, .778), (.032, .014, .33), .003)
        for z in (.628, .928):
            kit.box("Wood", (x, y, z), (.36, .014, .030), .003)
        for k in range(9):
            kit.box("Wood", (x - .152 + k * .038, y, .778), (.008, .010, .275), 0)
        for z in (.72, .835):
            kit.box("Wood", (x, y + .003, z), (.36, .006, .008), 0)
        kit.box("Wood", (x, y, .262), (.42, .014, .355), .003)  # folha de baixo
        for z in (.12, .262, .405):
            kit.box("Wood", (x, y - .009, z), (.40, .008, .016), .002)
        pull(kit, x + (.17 if i else -.17), y - .0085, .32)
        kit.box("Wood", (x, -.186, .528), (.40, .016, .112), .004)  # gaveta
        knob(kit, x, -.194, .528)


def shoe_cabinet(kit):
    """Sapateira baixa de 0,95 x 0,28 e tampo em z=0,70, com duas folhas de ripas. Uma
    ficou entreaberta."""
    kit.box("Wood", (0, 0, .685), (.98, .30, .03), .006)
    kit.box("Wood", (0, .13, .35), (.92, .012, .64), 0)
    for x in (-.46, .46):
        kit.box("Wood", (x, 0, .345), (.03, .27, .65), .004)
    for z in (.03, .24, .45, .655):
        kit.box("Wood", (0, .01, z), (.89, .235, .018), .002)
    for x, z, material in ((-.05, .249, "Leather"), (.03, .249, "Leather"), (-.03, .459, "Zinc"), (.05, .459, "Zinc")):
        for w, d, low, high in ((.036, .10, 0, .055),):
            kit.loft(material, [slab(x, .0, w, d * k, .03, z + low + (high - low) * t, 4) for k, t in ((1, 0), (1, .35), (.9, .75), (.55, 1))])
    for x, y in ((-.27, -.112), (.215, -.130)):  # a da direita correu um palmo
        for s in (-1, 1):
            kit.box("Wood", (x + s * .205, y, .345), (.036, .016, .60), .003)
        for z in (.065, .345, .625):
            kit.box("Wood", (x, y, z), (.38, .016, .036), .003)
        for k in range(16):
            z = .098 + k * .0148 if k < 8 else .378 + (k - 8) * .0148
            kit.box("Wood", (x, y + .002, z * 1.0 + (k % 8) * .0135), (.376, .008, .021), 0, (.35, 0, 0))
        pull(kit, x + (.205 if x > 0 else -.205), y - .010, .40)


def alcove_shelves(kit):
    """As prateleiras ao lado do tokonoma: duas desencontradas, presas por um pilarete, e o
    armário baixo de folhas de papel. Vão de 1,75 m; encosta a parede em y=0."""
    half = .872
    # Armário de baixo.
    kit.box("Wood", (0, -.36, .435), (half * 2, .72, .03), .005)
    kit.box("Wood", (0, -.36, .02), (half * 2, .70, .04), .003)
    for x in (-half + .02, 0, half - .02):
        kit.box("Wood", (x, -.68, .23), (.04, .04, .38), .003)
    kit.box("Dark", (0, -.34, .23), (half * 2 - .02, .62, .37), 0)
    for i, x in enumerate((-.64, -.225, .225, .64)):
        y = -.682 - .012 * (i % 2)
        kit.box("Cloth", (x, y, .23), (.40, .008, .36), 0)
        for s in (-1, 1):
            kit.box("Lacquer", (x + s * .205, y, .23), (.014, .014, .378), .002)
            kit.box("Lacquer", (x, y, .23 + s * .182), (.40, .014, .014), .002)
        kit.lathe("Iron", (x + (.13 if i % 2 else -.13), y - .004, .23), [(.022, 0), (.022, .003), (.016, .003), (.002, .001)], "Y", 18)
    # A de cima vai da parede da direita para lá do meio; a de baixo, da esquerda.
    for x0, x1, z in ((-half, .20, 1.05), (-.20, half, 1.30)):
        kit.box("Wood", ((x0 + x1) / 2, -.20, z), (x1 - x0, .38, .024), .004)
        kit.box("Wood", ((x0 + x1) / 2, -.03, z - .03), (x1 - x0, .03, .035), .003)
    kit.box("Wood", (.17, -.34, 1.175), (.030, .030, .228), .003)
    kit.box("Wood", (-.17, -.34, 1.175), (.030, .030, .228), .003)
    # A ponta levantada, para o pincel não rolar.
    kit.tube("Wood", [(-.20, -.385, 1.318), (-.20, -.015, 1.318)], .014, 8)
    kit.tube("Wood", [(.20, -.385, 1.068), (.20, -.015, 1.068)], .014, 8)
    # Caixa de laca e tigela.
    kit.loft("Lacquer", [slab(-.55, -.20, .13, .09, .012, z) for z in (1.063, 1.13)])
    kit.loft("Lacquer", [slab(-.55, -.20, .134, .094, .012, z) for z in (1.132, 1.156)])
    kit.lathe("Ceramic", (.55, -.20, 1.312), [(.030, 0), (.034, .010), (.072, .040), (.082, .072), (.077, .072), (.060, .036), (.002, .018)])


def squat_toilet(kit):
    """Vaso de agachar, de louça: a cuba no chão e a proteção na ponta do fundo (+Y)."""
    def oval(w, d, z, y=0.0, count=32):
        return [Vector((math.copysign(abs(math.cos(k * TAU / count)) ** .8, math.cos(k * TAU / count)) * w, y + math.copysign(abs(math.sin(k * TAU / count)) ** .8, math.sin(k * TAU / count)) * d, z)) for k in range(count)]
    # Por fora, a aba, e por dentro até o fundo.
    kit.loft("Ceramic", [oval(.155, .330, 0), oval(.160, .335, .040), oval(.155, .330, .060), oval(.128, .298, .062), oval(.110, .280, .050), oval(.092, .255, .016)], True, False)
    kit.loft("Dark", [oval(.094, .257, .014), oval(.094, .257, .017)])
    kit.loft("Water", [oval(.070, .10, .0165, .12), oval(.070, .10, .0185, .12)])
    # A proteção: meia concha, aberta para quem se agacha.
    sides = 14
    loops = []
    for i in range(8):
        t = i / 7 * math.pi / 2
        wide, tall, y = .142 * math.cos(t) ** .6 + .002, .185 * math.cos(t) ** .5 + .002, .16 + .165 * math.sin(t)
        outer = [Vector((math.cos(k * math.pi / sides) * wide, y, .045 + math.sin(k * math.pi / sides) ** .8 * tall)) for k in range(sides + 1)]
        inner = [Vector((math.cos(k * math.pi / sides) * wide * .88, y - .010 * math.sin(t), .045 + math.sin(k * math.pi / sides) ** .8 * tall * .90)) for k in range(sides, -1, -1)]
        loops.append(outer + inner)
    kit.loft("Ceramic", loops)
    # O cano da descarga, com a alavanca.
    kit.tube("Steel", [(.0, .315, .10), (.0, .365, .11), (.0, .375, .16), (.0, .375, .80)], [.016, .016, .014, .014], 10)
    kit.lathe("Steel", (0, .375, .62), [(.020, 0), (.026, .01), (.026, .06), (.018, .075), (.002, .076)], sides=16)
    kit.tube("Steel", [(0, .36, .65), (0, .315, .655), (.0, .275, .640)], [.007, .007, .010], 8)
    # A escova no canto.
    kit.lathe("PaleWood", (.31, .32, 0), [(.048, 0), (.055, .10), (.050, .10), (.04, .01), (.002, .01)], sides=16)
    kit.tube("PaleWood", [(.31, .32, .02), (.325, .325, .34)], .009, 7)


def toilet_slippers(kit):
    """O par que só se usa ali. Bico para -Y."""
    for s in (-1, 1):
        place = [((t - .5) * .25, w) for t, w in ((0, .022), (.06, .038), (.25, .047), (.5, .042), (.8, .040), (.95, .032), (1, .018))]
        kit.loft("Leather", [[Vector((s * .058 + x * w, y, z)) for x, z in ((-1, .002), (1, .002), (1, .014), (-1, .014))] for y, w in place])
        kit.loft("Linen", [[Vector((s * .058 + x * w * .86, y * .95, z)) for x, z in ((-1, .013), (1, .013), (1, .0165), (-1, .0165))] for y, w in place])
        # A tira larga, que cobre o peito do pé.
        rows = []
        for y, w, h in ((-.108, .034, .026), (-.085, .046, .045), (-.045, .050, .058), (-.008, .048, .060)):
            arch = [Vector((s * .058 + math.cos(k * math.pi / 10) * w, y, .006 + math.sin(k * math.pi / 10) * h)) for k in range(11)]
            rows.append(arch + [Vector((s * .058 + (p.x - s * .058) * .90, p.y, .006 + (p.z - .006) * .90)) for p in reversed(arch)])
        kit.loft("Wine", rows)


def washstand(kit):
    """A pia de lavar as mãos: bacia de louça num armarinho, torneira e toalha."""
    for x in (-.18, .18):
        for y in (-.17, .17):
            kit.box("Wood", (x, y, .36), (.035, .035, .72), .003)
    kit.box("Wood", (0, .165, .40), (.34, .012, .60), 0)
    for x in (-.183, .183):
        kit.box("Wood", (x, 0, .40), (.012, .32, .60), 0)
    kit.box("Wood", (0, -.176, .40), (.33, .014, .60), .004)
    knob(kit, .12, -.183, .52)
    kit.box("Wood", (0, 0, .735), (.42, .40, .03), .005)
    kit.loft("Ceramic", [slab(0, -.01, w, d, .05, z, 6) for w, d, z in ((.165, .150, .750), (.185, .170, .800), (.185, .170, .815), (.160, .145, .815), (.140, .125, .775), (.05, .05, .762))], True, True)
    kit.lathe("Dark", (0, -.01, .7625), [(.014, 0), (.014, .001), (.001, .001)], sides=12)
    kit.tube("Steel", [(0, .165, .75), (0, .165, .93), (0, .12, .965), (0, .06, .95), (0, .055, .92)], [.012, .012, .011, .010, .011], 10)
    kit.box("Steel", (0, .165, .955), (.055, .012, .012), .004)


def dry_vase(kit):
    """Vaso estreito com um galho que já secou."""
    kit.lathe("Ceramic", (0, 0, 0), [(.040, 0), (.046, .01), (.064, .06), (.066, .10), (.050, .16), (.024, .205), (.022, .225), (.030, .24), (.026, .24), (.018, .22), (.002, .20)])
    kit.tube("Bark", [(0, 0, .20), (.01, -.01, .30), (.05, -.02, .40), (.075, -.045, .52), (.14, -.05, .62)], [.005, .0045, .004, .003, .0015], 6)
    kit.tube("Bark", [(.05, -.02, .40), (.01, -.05, .47), (-.03, -.055, .56)], [.0035, .0025, .001], 5)
    kit.tube("Bark", [(.075, -.045, .52), (.07, -.02, .60), (.05, -.015, .68)], [.0025, .002, .001], 5)


def plank_door(kit):
    """Folha estreita de tábuas, 0,84 x 1,76 m, igual dos dois lados. O puxador fica em +X,
    do lado do vão."""
    top = 1.76
    for x in (-.395, .395):
        kit.box("Wood", (x, 0, top / 2), (.05, .032, top), .004)
    for z, tall in ((.04, .08), (.86, .05), (top - .03, .06)):
        kit.box("Wood", (0, 0, z), (.75, .030, tall), .003)
    for i in range(5):
        kit.box("Wood", (-.296 + i * .148, kit.rng.uniform(-.001, .001), top / 2), (.145, .012, top - .06), .002)
    kit.box("Dark", (0, 0, top / 2), (.75, .004, top - .06), 0)  # fecha as frestas
    for z in (.30, .56, 1.12, 1.38):  # travessas finas
        kit.box("Wood", (0, 0, z), (.75, .022, .018), .002)
    for s in (-1, 1):
        kit.box("Iron", (.392, s * .0165, .94), (.030, .003, .10), .001)
        kit.box("Dark", (.392, s * .0185, .94), (.017, .002, .080), 0)


def back_door(kit):
    """A porta dos fundos, fechada: 0,76 x 1,86 m com o batente, que sai 5 cm da parede em
    y=0. Tábuas embaixo e vidro fosco em cima, com trinco."""
    for x in (-.36, .36):
        kit.box("Wood", (x, -.025, .93), (.05, .05, 1.86), .004)
    kit.box("Wood", (0, -.025, 1.835), (.77, .055, .05), .004)
    kit.box("Wood", (0, -.027, .012), (.67, .060, .024), .003)
    for x in (-.305, .305):
        kit.box("Wood", (x, -.022, .92), (.06, .028, 1.78), .003)
    for z, tall in ((.08, .11), (1.02, .06), (1.77, .07)):
        kit.box("Wood", (0, -.022, z), (.56, .028, tall), .003)
    for i in range(4):
        kit.box("Wood", (-.207 + i * .138, -.016, .56), (.136, .012, .88), .002)
    kit.box("Dark", (0, -.008, .56), (.56, .004, .88), 0)  # fecha as frestas
    kit.box("Frosted", (0, -.012, 1.39), (.56, .004, .70), 0)
    for x in (-.093, .093):
        kit.box("Wood", (x, -.020, 1.39), (.014, .016, .70), .002)
    for z in (1.28, 1.51):
        kit.box("Wood", (0, -.020, z), (.56, .014, .014), .002)
    # Maçaneta gasta e a tranca corrida.
    kit.box("Iron", (.305, -.0375, .93), (.040, .004, .15), .001)
    kit.lathe("Steel", (.305, -.039, .955), [(.012, 0), (.010, .02), (.024, .032), (.026, .045), (.018, .056), (.002, .058)], "Y", 18)
    kit.box("Iron", (.275, -.040, 1.13), (.13, .008, .030), .002)
    kit.tube("Steel", [(.22, -.048, 1.13), (.375, -.048, 1.13)], .007, 8)
    kit.tube("Steel", [(.25, -.048, 1.13), (.25, -.075, 1.135)], .006, 8)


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
    main([slat_door, ofuro_deep, clothesline_small, house_roof, dish_cupboard, shoe_cabinet, alcove_shelves, squat_toilet, toilet_slippers, washstand, dry_vase,
          plank_door, back_door],
         {"house_roof": (26, 2), "slat_door": (2.6, .9), "ofuro_deep": (2.4, .35), "clothesline_small": (2.8, 1.2), "dish_cupboard": (1.8, .5), "shoe_cabinet": (1.7, .3),
          "alcove_shelves": (2.8, .7), "squat_toilet": (1.4, .2), "toilet_slippers": (.55, .02), "washstand": (1.5, .55), "dry_vase": (1.1, .3), "plank_door": (2.6, .9), "back_door": (2.6, .9)})
