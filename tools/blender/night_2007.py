"""Modela o que só existe na noite de 2007 e exporta assets/furniture/*.glb.

Uso: blender --background --factory-startup --python tools/blender/night_2007.py -- [pasta de fotos]

Mesmas regras de furniture.py e props.py. A irmã não tem rosto: na frente da
cabeça só há cabelo. Pele, cabelo e lápis ficam com as cores daqui.
"""
import math
import sys
from pathlib import Path

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from furniture import PALETTE, altar, image_material, main  # noqa: E402
from props import BLACK, BLUE, BROWN, GREEN, GREY, RED, Page, cloth, futon, pad, ring, shell, shoe, shoes_child  # noqa: E402

TAU = math.tau
PALETTE.update({
    "Skin": ((.42, .27, .20), .75, 0), "Hair": ((.010, .008, .008), .5, 0), "Nail": ((.62, .50, .42), .4, 0),
    "PencilBlue": ((.08, .16, .42), .6, 0), "PencilGreen": ((.10, .30, .12), .6, 0),
})


def moved(kit, matrix, build):
    """Constrói uma parte e a leva inteira para outro lugar."""
    before = len(kit.bm.verts)
    build()
    kit.bm.verts.ensure_lookup_table()
    bmesh.ops.transform(kit.bm, matrix=matrix, verts=kit.bm.verts[before:])


# --- A irmã --------------------------------------------------------------------

def head(kit):
    """Cabeça com o centro na origem, coberta de cabelo comprido também na frente."""
    kit.loft("Skin", [ring(r, r * 1.1, z, cy=.004) for z, r in ((-.13, .036), (-.10, .040), (-.085, .050), (-.05, .072), (.0, .082), (.05, .076), (.085, .045))])
    crown = ((.128, .010, .012), (.123, .032, .037), (.108, .058, .067), (.078, .079, .090), (.040, .091, .104), (.0, .094, .108), (-.05, .094, .108), (-.12, .087, .098))
    kit.loft("Hair", [ring(rx, ry, z, .012, 11, 40) for z, rx, ry in crown])
    # As costas do cabelo descem até o meio das costas.
    back = ((-.02, .088, .050, .050), (-.10, .092, .044, .058), (-.18, .090, .034, .070), (-.26, .078, .026, .078), (-.32, .052, .014, .080))
    kit.loft("Hair", [ring(rx, ry, z, .03, 13, 40, cy=cy) for z, rx, ry, cy in back])
    for i in range(190):  # fios soltos quebram a silhueta
        a = kit.rng.uniform(0, TAU)
        front = math.sin(a) < -.25
        reach = kit.rng.uniform(.15, .20) if front else kit.rng.uniform(.26, .37)
        side, depth = math.cos(a), math.sin(a)
        thick = kit.rng.uniform(.0035, .0065)
        top = Vector((side * .056, depth * .064, .108))
        brow = Vector((side * .094, depth * .109, .0))
        low = Vector((side * .092, depth * .104 if front else max(depth, 0) * .055 + .050, -reach * .6))
        end = Vector((side * .080 + kit.rng.uniform(-.012, .012), depth * .098 if front else max(depth, 0) * .03 + .074, -reach))
        kit.tube("Hair", [top, brow, low, end], [thick * .8, thick, thick, .0008], 5)


def hand(kit, wrist, way):
    """Mão pequena: palma e quatro dedos juntos, no rumo de way."""
    wrist, way = Vector(wrist), Vector(way).normalized()
    across = way.orthogonal().normalized()
    kit.tube("Skin", [wrist, wrist + way * .02, wrist + way * .045], [.013, .020, .018], 10)
    for i in range(4):
        root = wrist + way * .040 + across * (i - 1.5) * .0092
        kit.tube("Skin", [root, root + way * .022, root + way * (.040 - .004 * abs(i - 1.3))], [.0058, .0055, .0030], 6)
    thumb = wrist + way * .012 - across * .016
    kit.tube("Skin", [thumb, thumb + way * .016 - across * .012, thumb + way * .032 - across * .013], [.0065, .0062, .0035], 6)


def upper_body(kit, arms, nod):
    """Do quadril (origem) para cima. arms: (cotovelo, pulso, rumo da mão), direita e esquerda dela."""
    shell(kit, "FadedRed", [ring(rx, ry, z, wave, 9, 48) for z, rx, ry, wave in ((.415, .058, .050, 0), (.400, .100, .064, 0), (.375, .124, .072, 0), (.30, .118, .078, .01), (.20, .106, .074, .02), (.12, .102, .072, .03), (.10, .106, .076, .04))])
    kit.loft("Skin", [ring(.044, .040, z) for z in (.36, .44, .47)])
    kit.tube("Linen", [(math.cos(k * TAU / 24) * .066, math.sin(k * TAU / 24) * .055, .412) for k in range(24)], .011, 7, True)
    # Laço atrás, igual ao do vestido do varal.
    kit.tube("Linen", [(math.cos(k * TAU / 30) * .110, math.sin(k * TAU / 30) * .080, .115) for k in range(30)], .010, 6, True)
    for s in (-1, 1):
        kit.tube("Linen", [(0, .088, .115), (s * .035, .100, .135), (s * .060, .100, .120), (s * .035, .098, .098), (0, .088, .113)], .008, 6)
        kit.tube("Linen", [(0, .090, .112), (s * .018, .104, .06), (s * .030, .112, -.01)], [.008, .008, .004], 6)
    for s, (elbow, wrist, way) in zip((-1, 1), arms):
        shoulder = Vector((s * .112, 0, .375))
        elbow, wrist = Vector(elbow), Vector(wrist)
        middle = shoulder.lerp(elbow, .55)
        kit.tube("FadedRed", [shoulder - Vector((s * .02, 0, -.005)), shoulder.lerp(elbow, .2), middle], [.040, .046, .043], 14)
        kit.tube("Skin", [shoulder.lerp(elbow, .4), elbow, elbow.lerp(wrist, .5), wrist], [.025, .022, .020, .014], 12)
        hand(kit, wrist, way)
    moved(kit, Matrix.Translation((0, -.004, .565)) @ Matrix.Rotation(nod, 4, "X"), lambda: head(kit))


def standing(kit, arms, nod):
    hip = .54
    for s in (-1, 1):
        shoe(kit, "RedLeather", s * .048, -.015, .175, .068, "child", s * .04)
        kit.tube("Skin", [(s * .055, 0, .50), (s * .052, -.004, .30), (s * .050, .006, .18)], [.044, .034, .030], 14)
        kit.tube("Linen", [(s * .050, .006, .21), (s * .049, .012, .12), (s * .048, .016, .035)], [.032, .027, .026], 14)
    shell(kit, "FadedRed", [ring(rx, ry, z, wave, 9, 54) for z, rx, ry, wave in ((.655, .104, .074, .03), (.60, .130, .098, .06), (.50, .165, .130, .10), (.40, .192, .155, .13), (.31, .210, .172, .14))])
    moved(kit, Matrix.Translation((0, 0, hip)), lambda: upper_body(kit, arms, nod))


def sister_wall(kit):
    """De pé, com as mãos nos olhos: a vez dela de não olhar."""
    standing(kit, (((-.165, -.115, .47), (-.075, -.125, .555), (.5, -.1, .9)), ((.165, -.115, .47), (.075, -.125, .555), (-.5, -.1, .9))), .14)


def sister_stand(kit):
    """De pé, braços soltos, olhando para baixo."""
    standing(kit, (((-.165, .012, .21), (-.150, -.020, .045), (.05, -.1, -1)), ((.165, .012, .21), (.150, -.020, .045), (-.05, -.1, -1))), .22)


def sister_hand(kit):
    """De pé, com a mão estendida para trás, à espera de outra."""
    standing(kit, (((-.165, .012, .21), (-.150, -.020, .045), (.05, -.1, -1)), ((.175, .125, .245), (.170, .275, .175), (.05, 1, -.15))), .05)


def sister_kneel(kit):
    """Ajoelhada, curvada sobre o que faz."""
    shell(kit, "FadedRed", [ring(rx, ry, z, wave, 9, 60, cy=cy) for z, rx, ry, cy, wave in ((.275, .106, .080, .0, .03), (.23, .140, .125, -.02, .05), (.15, .170, .200, -.05, .07), (.07, .190, .245, -.06, .09), (.012, .205, .265, -.06, .10))])
    kit.loft("FadedRed", [ring(rx, ry, z, cy=-.05) for z, rx, ry in ((.02, .15, .21), (.12, .14, .17), (.22, .10, .09))])
    for s in (-1, 1):
        kit.tube("Skin", [(s * .075, .10, .055), (s * .068, .20, .048)], [.036, .030], 12)
        kit.tube("Linen", [(s * .068, .18, .049), (s * .060, .27, .042)], [.031, .025], 12)
        # Peito do pé no chão, sola para cima.
        place = Matrix.Translation((s * .055, .335, .065)) @ Matrix.Rotation(math.pi, 4, "X") @ Matrix.Rotation(-.25, 4, "X")
        moved(kit, place, lambda: shoe(kit, "RedLeather", 0, 0, .175, .068, "child"))
    arms = (((-.170, -.105, .235), (-.075, -.250, .115), (.25, -1, -.4)), ((.170, -.105, .235), (.110, -.255, .100), (-.2, -1, -.4)))
    moved(kit, Matrix.Translation((0, 0, .17)) @ Matrix.Rotation(.24, 4, "X"), lambda: upper_body(kit, arms, .42))


# --- A unha --------------------------------------------------------------------

def crescent(kit, x, y, z, turn, size=1.0):
    place = Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Scale(size, 4)
    points = [place @ Vector((math.cos(a) * .0052, math.sin(a) * .0052 * .8, .0010)) for a in (.25 + i * .33 for i in range(9))]
    kit.tube("Nail", points, [.0002 + .0010 * math.sin(i / 8 * math.pi) for i in range(9)], 6)


def hanky_open(kit):
    """Lenço aberto, com as unhas que ela acabou de cortar. Uma é nail(), à parte."""
    def place(u, v):
        x, y = (u - .5) * .24, (v - .5) * .24
        edge = max(abs(u - .5), abs(v - .5)) * 2
        crease = .004 * math.exp(-((u - .5) / .03) ** 2) + .004 * math.exp(-((v - .5) / .03) ** 2)
        return Vector((x, y, .004 + crease + .010 * max(0, edge - .7) * (1 + math.sin(u * 13 + v * 9))))
    cloth(kit, "Linen", place, 30, 30, .0025)
    rim = [(-.112, -.112), (.112, -.112), (.112, .112), (-.112, .112)]
    for (ax, ay), (bx, by) in zip(rim, rim[1:] + rim[:1]):
        kit.tube("Red", [place(.5 + (ax + (bx - ax) * i / 8) / .24, .5 + (ay + (by - ay) * i / 8) / .24) + Vector((0, 0, .0008)) for i in range(9)], .0014, 5)
    for x, y, turn, size in ((-.026, -.020, 2.0, 1.2), (.030, .026, 3.6, 1.1), (-.018, .030, 5.1, 1.2)):
        crescent(kit, x, y, .0062, turn, size)


def hanky_folded(kit):
    pad(kit, "Linen", (0, 0, 0), (.085, .075, .012), .008, .2)
    pad(kit, "Linen", (.002, .001, .010), (.082, .072, .009), .008, .2, .05)
    kit.tube("Red", [(-.036, -.030, .0155), (.036, -.030, .0155)], .0012, 5)


def nail(kit):
    crescent(kit, 0, 0, 0, 0, 1.5)


def stitch(kit):
    """Um ponto torto de criança, na linha vermelha."""
    kit.tube("Red", [(-.010, -.002, -.001), (-.006, -.001, .003), (.006, .001, .003), (.010, .002, -.001)], .0011, 6)


def scissors(kit):
    """Tesourinha de unha."""
    for s in (-1, 1):
        kit.tube("Steel", [(s * .012, .030, .003), (s * .004, .004, .003), (-s * .001, -.004, .003), (-s * .003, -.036, .003)], [.0022, .0028, .0030, .0006], 6)
        kit.tube("Steel", [(s * .014 + math.cos(k * TAU / 14) * .010, .040 + math.sin(k * TAU / 14) * .012, .003) for k in range(14)], .0020, 6, True)
    kit.lathe("Steel", (0, 0, .004), [(.003, 0), (.003, .003), (.001, .004)], "Z", 10)


# --- O resto da noite ----------------------------------------------------------

def hide_and_seek():
    """Uma criança conta no poste; a outra se esconde, muito mal, atrás da árvore."""
    page = Page(360, 280, 5)
    page.scribble(.03, .97, .04, .10, GREEN, 6)
    page.shaky([(.20, .10), (.20, .86)], BROWN, .03)
    page.person(.30, .11, .60, BLUE, False, BLACK, (None, None), False)
    page.scribble(.66, .74, .10, .55, BROWN, 6)
    page.circle(.70, .70, .17, GREEN, .02)
    page.person(.82, .11, .50, RED, True, BLACK, (None, None), True)
    page.person(.52, .11, .26, GREY, False, None, (None, None), False)
    return page.image("hide_and_seek")


def drawing(kit):
    """Folha no chão, ainda por terminar, com os lápis em volta."""
    kit.box("Linen", (0, 0, .002), (.32, .25, .003), 0)
    before = len(kit.bm.verts)
    kit.picture("HideAndSeek", (0, 0, 0), .315, .245, 0, 1, 0)
    kit.bm.verts.ensure_lookup_table()
    bmesh.ops.transform(kit.bm, matrix=Matrix.Translation((0, 0, .0042)) @ Matrix.Rotation(-math.pi / 2, 4, "X"), verts=kit.bm.verts[before:])
    for material, x, y, turn in (("Red", .20, .02, .5), ("PencilBlue", .225, -.05, 1.9), ("PencilGreen", -.21, .05, 1.2), ("Dark", -.20, -.06, 2.6)):
        way = Vector((math.cos(turn), math.sin(turn), 0))
        middle = Vector((x, y, .0045))
        kit.tube(material, [middle - way * .065, middle + way * .055], .0040, 6)
        kit.tube("PaleWood", [middle + way * .055, middle + way * .070], [.0040, .0008], 6)


def telephone(kit):
    """Telefone de teclas, com o número do hotel num papel."""
    kit.loft("Beige", [[Vector((sx * w, y, z)) for sx, y in ((-1, -d), (1, -d), (1, d), (-1, d))] for w, d, z in ((.085, .105, 0), (.088, .108, .012), (.080, .098, .050), (.074, .092, .056))], smooth=False)
    kit.tube("Beige", [(-.050, .085, .072), (-.050, .060, .086), (-.050, -.050, .086), (-.050, -.078, .070)], [.021, .014, .014, .021], 12)
    for y in (.080, -.074):
        kit.lathe("Beige", (-.050, y, .050), [(.024, 0), (.025, .012), (.021, .024), (.002, .026)], "Z", 16)
    for i in range(12):
        kit.box("Linen", (.008 + (i % 3) * .022, .030 - (i // 3) * .022, .058), (.015, .014, .008), .002)
    kit.tube("BeigeDark", [(-.075 - .010 * math.cos(k * .9), -.075 - k * .0016 + .004 * math.sin(k * .9), .010 + .004 * math.sin(k * .9)) for k in range(50)], .0026, 5)
    kit.box("Linen", (.165, -.01, .002), (.10, .13, .002), 0, (0, 0, .12))
    for i in range(4):
        kit.box("Dark", (.160 + .004 * i, .030 - i * .024, .0034), (.060 - .008 * (i % 2), .003, .0008), 0, (0, 0, .12))


def flashlight(kit):
    """Lanterna de pilha, deitada. A luz e a lente ficam em past.gd."""
    kit.lathe("RedLeather", (0, 0, .027), [(.012, -.088), (.017, -.086), (.017, .030), (.026, .052), (.027, .078), (.024, .080), (.022, .076), (.002, .070)], "Y", 24)
    kit.box("BlackPlastic", (0, .02, .045), (.010, .026, .006), .002)


def loose_rice(kit):
    """Grãos boiando em volta do boneco."""
    for _ in range(70):
        a, away, turn = kit.rng.uniform(0, TAU), kit.rng.uniform(.10, .30), kit.rng.uniform(0, math.pi)
        spot, along = Vector((math.cos(a) * away, math.sin(a) * away, .001)), Vector((math.cos(turn), math.sin(turn), 0)) * .0045
        kit.tube("Wax", [spot - along, spot - along * .5, spot + along * .5, spot + along], [.0005, .0018, .0018, .0005], 5)


def futon_hers(kit):
    futon(kit)
    kit.names[kit.names.index("Indigo")] = "Wine"


def shoes_yours(kit):
    shoes_child(kit)
    kit.names[kit.names.index("RedLeather")] = "BookBlue"


def altar_2007(kit):
    """O altar antes: só os avós. O retrato do pai ainda não está ali."""
    box, picture = kit.box, kit.picture
    kit.box = lambda material, center, *rest: None if abs(center[0] + .095) < .001 and abs(center[1] - .025) < .001 else box(material, center, *rest)
    kit.picture = lambda *a: None if a[-1] == 2 else picture(*a)
    altar(kit)
    kit.box, kit.picture = box, picture


def door_frame(kit):
    """Batente da porta da frente, vazado. As folhas são door_panel."""
    kit.box("Wood", (0, 0, 1.985), (1.64, .10, .04), .005)
    kit.box("Wood", (0, 0, .008), (1.64, .10, .016), .004)
    for x in (-.805, .805):
        kit.box("Wood", (x, 0, 1.0), (.035, .10, 2.0), .005)


def door_panel(kit):
    """Uma folha da porta de front_door, com a origem embaixo, no meio."""
    kit.box("Frosted", (0, .008, 1.10), (.74, .004, 1.66), 0)
    for x in (-.37, .37):
        kit.box("Wood", (x, 0, 1.0), (.055, .026, 1.93), .004)
    for z, h in ((.075, .11), (.33, .05), (1.925, .08), (1.18, .035)):
        kit.box("Wood", (0, 0, z), (.70, .024, h), .004)
    kit.box("Wood", (0, .004, .20), (.70, .012, .24), .002)
    for i in range(12):
        kit.box("Wood", (-.315 + i * .0573, -.004, 1.12), (.014, .016, 1.56), .002)
    for y in (-.016, .016):
        kit.box("Iron", (.35, y, 1.0), (.030, .006, .11), .002)


if __name__ == "__main__":
    main([sister_kneel, sister_stand, sister_hand, sister_wall, hanky_open, hanky_folded, nail, stitch, scissors, drawing, telephone, futon_hers, shoes_yours, altar_2007, door_frame, door_panel, flashlight, loose_rice],
         {"sister_kneel": (1.5, .4), "sister_stand": (2.0, .62), "sister_hand": (2.0, .62), "sister_wall": (2.0, .62), "hanky_open": (.5, 0), "hanky_folded": (.3, 0), "drawing": (.7, 0), "telephone": (.7, .03), "scissors": (.25, 0), "flashlight": (.4, .02), "altar_2007": (2, .7), "door_panel": (3, 1)},
         lambda: {"HideAndSeek": image_material("HideAndSeek", hide_and_seek(), .9)})
