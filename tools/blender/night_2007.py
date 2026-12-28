"""Modela o que só existe na noite de 2007 e exporta assets/furniture/*.glb.

Uso: blender --background --factory-startup --python tools/blender/night_2007.py -- [pasta de fotos]

Mesmas regras de furniture.py e props.py. Unhas e lápis ficam com as cores daqui.
A irmã sai de people.py, e o boneco, de ritual.py.
"""
import math
import sys
from pathlib import Path

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from furniture import PALETTE, altar, image_material, main  # noqa: E402
from props import BLACK, BLUE, BROWN, GREEN, GREY, RED, Page, cloth, futon, pad, shoes_child  # noqa: E402

TAU = math.tau
PALETTE.update({
    "Nail": ((.62, .50, .42), .4, 0),
    "PencilBlue": ((.08, .16, .42), .6, 0), "PencilGreen": ((.10, .30, .12), .6, 0),
})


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
    main([hanky_open, hanky_folded, nail, scissors, drawing, telephone, futon_hers, shoes_yours, altar_2007, door_frame, door_panel, flashlight, loose_rice],
         {"hanky_open": (.5, 0), "hanky_folded": (.3, 0), "drawing": (.7, 0), "telephone": (.7, .03), "scissors": (.25, 0), "flashlight": (.4, .02), "altar_2007": (2, .7), "door_panel": (3, 1)},
         lambda: {"HideAndSeek": image_material("HideAndSeek", hide_and_seek(), .9)})
