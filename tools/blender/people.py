"""Modela as pessoas: a irmã em 2007 e quem joga. Exporta assets/furniture/*.glb.

Uso: blender --background --factory-startup --python tools/blender/people.py -- [pasta de fotos [modelo ...]]

Mesmas regras de furniture.py (origem no chão, frente em -Y). A pele é uma malha só,
fundida como as mãos de ritual.py; o cabelo são mechas em cartões, como o do boneco.
A irmã não tem rosto: na frente da cabeça só há cabelo. Quem joga tem, mas não se
sabe se é homem ou mulher.
"""
import math
import random
import sys
import types
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from furniture import ARGS, OUT, PALETTE, Kit, make_materials  # noqa: E402
from props import cloth, ring, shell, shoe  # noqa: E402

TAU = math.tau
PALETTE.update({
    "Skin": ((1, 1, 1), .55, 0), "Fingernail": ((1, 1, 1), .4, 0), "Scalp": ((.0045, .0035, .0035), .9, 0),
    "Trousers": ((.035, .037, .045), 1, 0), "Eye": ((.30, .29, .27), .25, 0), "Iris": ((.030, .015, .008), .12, 0), "Pupil": ((.002, .002, .002), .08, 0),
    "Wool": ((.055, .065, .09), 1, 0),
})


def borrow(name):
    """doll.py e ritual.py se executam ao ser importados: aqui entram só as funções."""
    module = types.ModuleType(name)
    module.__file__ = str(HERE / f"{name}.py")
    source = (HERE / f"{name}.py").read_text().rsplit("\nmain()", 1)[0]
    exec(compile(source, module.__file__, "exec"), module.__dict__)
    return module


doll, ritual = borrow("doll"), borrow("ritual")
blob, melt = ritual.blob, ritual.melt


def ease(t):
    t = max(0, min(1, t))
    return t * t * (3 - 2 * t)


def along(rows, z):
    """Valor em z numa tabela de (z, a, b, ...) decrescente."""
    if z >= rows[0][0]:
        return rows[0][1:]
    for a, b in zip(rows, rows[1:]):
        if z >= b[0]:
            t = ease((a[0] - z) / (a[0] - b[0]))
            return tuple(p + (q - p) * t for p, q in zip(a[1:], b[1:]))
    return rows[-1][1:]


def limb(bm, points, step=.006, place=Matrix.Identity(4)):
    """Carne ao longo de (x, y, z, raio), com os cantos arredondados."""
    points = [(*(place @ Vector(p[:3])), p[3]) for p in points]
    soft = [points[0]]
    for a, b, c in zip(points, points[1:], points[2:]):
        soft += [tuple(b[k] + (a[k] - b[k]) * .3 for k in range(4)), tuple(a[k] * .12 + b[k] * .76 + c[k] * .12 for k in range(4)), tuple(b[k] + (c[k] - b[k]) * .3 for k in range(4))]
    ritual.chain(bm, [*soft, points[-1]], step)


def hand(bm, wrist, way, back, side, size=1.0, curl=.25, spread=.06):
    """Mão: way é o rumo dos dedos, back o das costas da mão; side 1 põe o polegar
    em way x back. curl dobra os dedos para a palma. Devolve os dedos, para as unhas."""
    way, back = Vector(way).normalized(), Vector(back)
    back = (back - way * back.dot(way)).normalized()
    across = way.cross(back) * side
    wrist = Vector(wrist)

    def at(a, w, b):
        return wrist + (across * a + way * w + back * b) * size

    def ball(a, w, b, r):
        return (*at(a, w, b), r * size)
    digits = []

    def digit(points, up):
        made = ritual.Digit(points, up, points[-1][3] * 1.50)
        made.flesh(bm, .0016 * size)
        digits.append(made)
    for a, r in ((.022, .0135), (.007, .0140), (-.009, .0135), (-.022, .0125)):
        limb(bm, [ball(a * .45, -.012, 0, .017), ball(a * .8, .035, .002, r * 1.02), ball(a, .076, .002, r)], .004)
    limb(bm, [ball(.012, .008, -.006, .016), ball(.026, .034, -.010, .0145)], .004)
    for i, (a, length, r) in enumerate(((.025, .066, .0092), (.0085, .074, .0095), (-.0085, .069, .0090), (-.0235, .054, .0080))):
        fan, bend = (1.4 - i) * spread, curl * (1 + .12 * i)
        spot, points = Vector((a, .078, .001)), []
        points.append(ball(*spot, r * 1.08))
        for part, thin, more in ((.45, .98, .55), (.32, .88, 1.35), (.23, .74, 1.9)):
            angle = bend * more
            spot = spot + Vector((math.sin(fan), math.cos(angle), -math.sin(angle))) * length * part
            points.append(ball(*spot, r * thin))
        digit(points, back)
    digit([ball(.024, .022, -.008, .0135), ball(.042, .046, -.013, .0115), ball(.050, .072, -.014 - .02 * curl, .0098), ball(.050, .092, -.015 - .04 * curl, .0084)], back * .55 + across * .83)
    return digits


def paint(obj, materials, warm_spots=()):
    """Cor da pele pintada nos vértices, mais quente nas pontas."""
    tint = obj.data.color_attributes.new("Tint", "FLOAT_COLOR", "POINT")
    pale, red = Vector((.47, .30, .215)), Vector((.46, .20, .140))
    for v in obj.data.vertices:
        warm = .18 + .22 * noise.noise(v.co * 22)
        for spot, reach, much in warm_spots:
            warm += much * max(0, 1 - (v.co - Vector(spot)).length / reach)
        tint.data[v.index].color = (*pale.lerp(red, max(0, min(1, warm))), 1)
    obj.data.color_attributes.active_color = tint
    obj.data.materials.append(materials["Skin"])


def finish_hands(skin, digits, materials, shade):
    """Vincos e unhas nas mãos já fundidas em [skin], tudo na mesma peça."""
    ritual.detail(skin, digits)
    plates = ritual.nails("Nails", skin, digits, materials, -.0006, shade)
    bpy.ops.object.select_all(action="DESELECT")
    for part in (plates, skin):
        part.select_set(True)
    bpy.context.view_layer.objects.active = skin
    bpy.ops.object.join()


# --- Cabelo ------------------------------------------------------------------------

def hair(name, head, radii, reach, torso, material, seed, layers, width=.021, neat=1.0, blunt=1.0, part=0.0):
    """Mechas que nascem no alto da cabeça, descem coladas nela e caem retas.

    head: matriz da cabeça, com o centro na origem. reach(azimute) é o comprimento,
    com 0 na frente. blunt: 1 corta reto, 0 afina a ponta. part: para que lado a franja
    cai, em radianos. torso: tabela de (z, y do centro, rx, ry) que as mechas contornam."""
    rng = random.Random(seed)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    def lock(azimuth, start, length, lift, wide):
        ahead = Vector((math.sin(azimuth), -math.cos(azimuth), 0))
        points, outs, polar, spot, falls = [], [], start, None, False
        segments = 20
        step = length / segments
        drift = rng.uniform(-.05, .05)
        for _ in range(segments + 1):
            swept = azimuth + part * math.cos(azimuth / 2) ** 2 * min(1, polar) * (1 + .5 * drift * 20)
            ahead = Vector((math.sin(swept), -math.cos(swept), 0))
            around = Vector((ahead.x * math.sin(polar), ahead.y * math.sin(polar), math.cos(polar)))
            # Larga a cabeça onde ela começa a se recolher, esteja como estiver inclinada.
            falls = falls or polar > 2.3 or (head.to_3x3() @ around).z < -.18
            if not falls:
                spot = head @ Vector(tuple(around[k] * (radii[k] + lift * min(1, .35 + polar)) for k in range(3)))
                out = (head.to_3x3() @ around).normalized()
                polar += step / (sum(radii) / 3)
            else:
                spot = spot + Vector((drift * step, 0, -step))
                cy, rx, ry = along(torso, spot.z)
                dx, dy = spot.x, spot.y - cy
                rx, ry = rx + lift + .004, ry + lift + .004
                deep = (dx / rx) ** 2 + (dy / ry) ** 2
                if deep < 1:  # na frente ou atrás do ombro, nunca dentro dele
                    face = -1 if ahead.y < -.15 else 1
                    want = cy + face * ry * math.sqrt(max(.05, 1 - min(.95, (dx / rx) ** 2)))
                    spot.y += (want - spot.y) * .8
                # Cabeça curvada: a nuca empurra o cabelo para fora.
                inside = head.inverted() @ spot
                size = Vector(tuple(inside[k] / (radii[k] + lift + .002) for k in range(3))).length
                if size < 1:
                    spot = head @ (inside / max(size, .3))
                out = Vector((ahead.x * .5, ahead.y, .1)).normalized()
            points.append(spot.copy())
            outs.append(out)
        for _ in range(3):
            points = [points[0], *[(a + b * 2 + c) / 4 for a, b, c in zip(points, points[1:], points[2:])], points[-1]]
        phase, wave = rng.uniform(0, TAU), rng.uniform(.0005, .0022) / neat
        column = rng.randrange(4) / 4
        rows = []
        for i, point in enumerate(points):
            t = i / segments
            toward = (points[min(i + 1, segments)] - points[max(i - 1, 0)]).normalized()
            across = toward.cross(outs[i]).normalized()
            out = across.cross(toward).normalized()
            if out.dot(outs[i]) < 0:
                out = -out
            point = point + across * math.sin(phase + t * 6) * wave * 3 * t
            half = wide * .5 * (.6 + .4 * min(1, t * 4)) * (1 - .55 * max(0, (t - .75) / .25) ** 2) * (1 - (1 - blunt) * .75 * ease((t - .35) / .65))
            # A imagem afina na ponta; quem corta o cabelo reto usa menos dela.
            rows.append([(bm.verts.new(point + across * half * s + out * (.0030 * (1 - s * s))), (column + .125 + s * .115, 1 - t * (.98 - .12 * blunt))) for s in (-1, 0, 1)])
        for a, b in zip(rows, rows[1:]):
            for k in range(2):
                corners = [a[k], a[k + 1], b[k + 1], b[k]]
                face = bm.faces.new([c[0] for c in corners])
                face.smooth = True
                for loop, corner in zip(face.loops, corners):
                    loop[uv].uv = corner[1]
    for lift, count, start in layers:
        for i in range(count):
            azimuth = (i + rng.uniform(-.4, .4)) / count * TAU - math.pi
            lock(azimuth, start + rng.uniform(-.06, .06), max(.03, reach(azimuth) - start * .09 + rng.gauss(0, .010 / neat)), lift + rng.uniform(-.001, .002), width * rng.uniform(.75, 1.25))
    for _ in range(int(46 / neat)):  # fios soltos quebram o contorno
        azimuth = rng.uniform(-math.pi, math.pi)
        lock(azimuth, rng.uniform(.1, .5), reach(azimuth) * rng.uniform(.75, 1.05), layers[-1][0] + rng.uniform(.002, .008), rng.uniform(.003, .006))
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(material)
    return ritual.link(name, mesh)


# --- A irmã ------------------------------------------------------------------------

GIRL_HEAD = (.080, .092, .100)


def folds(z, low, high, amount, count, seed):
    """Dobras que nascem na cintura e crescem até a barra."""
    grow = ease((high - z) / (high - low)) if high > low else 0

    def swell(angle):
        spot = Vector((math.cos(angle) * 1.3, math.sin(angle) * 1.3, seed))
        wander = noise.noise(spot * 1.7) * 1.6
        deep = math.sin(angle * count + wander) * .7 + math.sin(angle * (count * 1.7) + wander * 2) * .2 + noise.noise(spot * 3.1) * .5
        return 1 + amount * grow * deep
    return swell


def gown(kit, material, table, folding, rows, sides=88, thickness=.004):
    """Pano em volta do corpo. table: (z, y do centro, rx, ry)."""
    top, low = table[0][0], table[-1][0]
    loops = []
    for i in range(rows + 1):
        z = top + (low - top) * i / rows
        cy, rx, ry = along(table, z)
        swell = folding(z)
        loop = []
        for k in range(sides):
            a = k * TAU / sides
            grow = swell(a)
            rumple = .0016 * noise.noise(Vector((math.cos(a) * 2.2, math.sin(a) * 2.2, z * 16)))
            loop.append(Vector((math.cos(a) * (rx * grow + rumple), cy + math.sin(a) * (ry * grow + rumple), z)))
        loops.append(loop)
    shell(kit, material, loops, thickness)


def puff(kit, shoulder, elbow):
    """Manga curta franzida no ombro e no punho."""
    way = (elbow - shoulder).normalized()
    side = way.orthogonal().normalized()
    up = way.cross(side)
    loops = []
    for t, r, crimp in ((-.028, .002, 0), (-.022, .020, .10), (-.008, .034, .10), (.012, .044, .07), (.034, .049, .035), (.056, .049, .03), (.074, .043, .06), (.084, .034, .11), (.090, .032, .10), (.102, .034, .13)):
        loops.append([shoulder + way * t + (side * math.cos(k * TAU / 44) + up * math.sin(k * TAU / 44)) * r * (1 + crimp * math.sin(k * TAU / 44 * 13 + t * 9)) for k in range(44)])
    shell(kit, "FadedRed", loops, .003)
    kit.tube("Linen", [shoulder + way * .089 + (side * math.cos(k * TAU / 28) + up * math.sin(k * TAU / 28)) * .0345 for k in range(28)], .0036, 6, True)


def ribbon(kit, points, wide, normal):
    """Fita chata que passa pelos pontos."""
    points = [Vector(p) for p in points]

    def place(u, v):
        t = u * (len(points) - 1)
        i = min(int(t), len(points) - 2)
        f = t - i
        before, a, b, after = points[max(i - 1, 0)], points[i], points[i + 1], points[min(i + 2, len(points) - 1)]
        spot = .5 * (2 * a + (b - before) * f + (2 * before - 5 * a + 4 * b - after) * f * f + (3 * a - before - 3 * b + after) * f ** 3)
        toward = (b - a).normalized()
        width = Vector(normal).cross(toward).normalized()
        pinch = wide(u) if callable(wide) else wide
        return spot + width * (v - .5) * pinch + Vector(normal) * .0022 * math.sin(v * 9)
    cloth(kit, "Linen", place, 6 * (len(points) - 1), 6, .0022)


def sash(kit, z, rx, ry):
    """Faixa na cintura, com o laço atrás."""
    shell(kit, "Linen", [[Vector((math.cos(k * TAU / 60) * (rx + .004 + d), math.sin(k * TAU / 60) * (ry + .004 + d), z + h + .0015 * math.sin(k * .9))) for k in range(60)] for h, d in ((.017, 0), (.006, .0025), (-.006, .0025), (-.018, 0))], .003)
    back = ry + .010
    for s in (-1, 1):
        # A alça: um bolso de pano achatado, caído na ponta.
        loops = []
        for i in range(13):
            t = i / 12
            tall = .008 + .021 * math.sin(math.pi * min(1, t * .62 + .05)) ** 1.5 * (1 - .75 * max(0, (t - .82) / .18) ** 2)
            loops.append([Vector((s * (.004 + .070 * t), back + .008 + .012 * math.sin(math.pi * t) + math.sin(k * TAU / 24) * tall * .42, z + .006 * math.sin(math.pi * t) - .012 * t * t + math.cos(k * TAU / 24) * tall * (1 + .07 * math.sin(k * TAU / 24 * 5)))) for k in range(24)])
        kit.loft("Linen", loops)
        ribbon(kit, [(0, back + .004, z), (s * .016, back + .016, z - .045), (s * .026, back + .030, z - .10), (s * .034, back + .040, z - .165)], lambda u: .012 + .016 * u, (0, 1, 0))
    kit.lathe("Linen", (0, back + .004, z), [(.004, 0), (.013, .003), (.014, .010), (.008, .016), (.002, .017)], "Y", 14)


def collar(kit, z, rx, ry):
    """Gola redonda, aberta na frente."""
    for s in (-1, 1):
        def place(u, v, s=s):
            a = -math.pi / 2 + s * (.12 + u * (math.pi - .12))
            far = v * (.040 - .012 * (2 * abs(u - .5)) ** 6)
            return Vector((math.cos(a) * (rx + far), math.sin(a) * (ry + far * .8), z + .004 - far * .42 - .3 * far * far / .04))
        cloth(kit, "Linen", place, 22, 5, .0022)


def girl(name, materials, hair_look, arms, nod, place, legs, hang):
    """arms: (cotovelo, pulso, rumo dos dedos, costas da mão), direita e esquerda dela,
    nas medidas do tronco, com o quadril na origem. place leva o tronco ao lugar."""
    kit, bm, warm = Kit(3), bmesh.new(), []
    fine, digits = bmesh.new(), []  # as mãos, numa malha mais miúda que a do corpo
    legs(kit, bm)
    before = len(kit.bm.verts)
    # Tronco: corpete justo e franzido leve na cintura.
    body = ((.402, .002, .060, .050), (.388, .002, .098, .064), (.360, .0, .116, .071), (.29, .0, .112, .075), (.20, .0, .102, .071), (.125, .0, .098, .070), (.095, .0, .101, .073))
    gown(kit, "FadedRed", body, lambda z: folds(z, .10, .24, .025, 17, 4), 16, 72)
    sash(kit, .118, .099, .071)
    collar(kit, .398, .050, .044)
    for s, (elbow, _, _, _) in zip((-1, 1), arms):
        puff(kit, Vector((s * .104, 0, .368)), Vector(elbow))
    kit.bm.verts.ensure_lookup_table()
    bmesh.ops.transform(kit.bm, matrix=place, verts=kit.bm.verts[before:])
    turn = place.to_3x3()
    for s, (elbow, wrist, way, back) in zip((-1, 1), arms):
        shoulder, elbow, wrist = Vector((s * .104, 0, .368)), Vector(elbow), Vector(wrist)
        limb(bm, [(*shoulder.lerp(elbow, .15), .027), (*shoulder.lerp(elbow, .55), .0255), (*shoulder.lerp(elbow, .92), .0215), (*elbow, .0215), (*elbow.lerp(wrist, .28), .0215), (*elbow.lerp(wrist, .7), .0170), (*wrist, .0135)], .006, place)
        digits += hand(fine, place @ wrist, turn @ Vector(way), turn @ Vector(back), -s, .66, .30)
        warm += [(place @ elbow, .045, .45), (place @ (wrist + Vector(way).normalized() * .095), .040, .55)]
    limb(bm, [(0, .004, .36, .042), (0, .0, .42, .036), (0, -.004, .47, .037)], .006, place)
    head = place @ Matrix.Translation((0, -.006, .555)) @ Matrix.Rotation(nod, 4, "X")
    start = len(bm.verts)
    blob(bm, (0, .006, .012), (.074, .086, .088))
    blob(bm, (0, -.018, -.035), (.055, .058, .068))
    bm.verts.ensure_lookup_table()
    bmesh.ops.transform(bm, matrix=head, verts=bm.verts[start:])
    skin = melt("Skin", bm, .0032, 3, 13000)
    hands = melt("Hands", fine, .0013, 4, 10000)
    for part in (skin, hands):
        paint(part, materials, warm)
    finish_hands(hands, digits, materials, 1)
    bpy.ops.object.select_all(action="DESELECT")
    for part in (hands, skin):
        part.select_set(True)
    bpy.context.view_layer.objects.active = skin
    bpy.ops.object.join()
    # Um forro escuro fecha as frestas entre as mechas.
    start = len(kit.bm.verts)
    kit.loft("Scalp", [ring(rx, ry, z, 0, 7, 32, cy=cy) for z, rx, ry, cy in ((.092, .018, .020, 0), (.079, .042, .048, 0), (.050, .062, .072, 0), (.01, .070, .082, 0), (-.04, .067, .076, -.004), (-.080, .054, .058, -.008), (-.098, .036, .038, -.008))])
    kit.bm.verts.ensure_lookup_table()
    bmesh.ops.transform(kit.bm, matrix=head, verts=kit.bm.verts[start:])

    def reach(azimuth):
        front = math.cos(azimuth)
        return .335 + hang * ease((.45 - front) / .9)
    # O tronco e os ombros, no mundo, para o cabelo contornar.
    torso = []
    for z, cy, rx, ry in ((.50, 0, .034, .036), (.44, 0, .040, .040), (.405, 0, .100, .082), (.375, 0, .128, .070), (.30, 0, .118, .078), (.20, 0, .106, .074), (.10, 0, .104, .076)):
        spot = place @ Vector((0, cy, z))
        torso.append((spot.z, spot.y, rx, ry))
    locks = hair("Hair", head, GIRL_HEAD, reach, torso, hair_look, 11, ((.002, 58, .9), (.005, 74, .55), (.008, 84, .28), (.011, 66, .05)))
    return [skin, kit.finish("Clothes", materials), locks]


SKIRT = ((.665, 0, .102, .074), (.62, 0, .118, .092), (.54, .002, .150, .124), (.44, .004, .182, .152), (.35, .006, .205, .172), (.305, .006, .210, .178))


def standing(name, materials, hair_look, arms, nod):
    def legs(kit, bm):
        for s in (-1, 1):
            shoe(kit, "RedLeather", s * .048, -.015, .175, .068, "child", s * .06)
            limb(bm, [(s * .054, .002, .52, .046), (s * .052, -.004, .36, .037), (s * .051, -.006, .31, .0335), (s * .051, .006, .24, .0335), (s * .050, .012, .16, .027), (s * .049, .014, .10, .023)], .008)
            # Meia até o meio da canela, com o punho dobrado.
            shell(kit, "Linen", [[Vector((s * .050 + math.cos(k * TAU / 30) * r * (1 + .02 * math.sin(k * TAU / 30 * 15)), y + math.sin(k * TAU / 30) * r, z)) for k in range(30)] for z, y, r in ((.198, .009, .0345), (.205, .009, .0365), (.200, .009, .0385), (.172, .011, .0370), (.166, .012, .0335), (.12, .014, .0285), (.08, .015, .0275), (.035, .014, .0275))], .002)
        gown(kit, "FadedRed", SKIRT, lambda z: folds(z, .32, .66, .085, 12, 9), 26)
    return girl(name, materials, hair_look, arms, nod, Matrix.Translation((0, 0, .54)), legs, .150)


def sister_wall(*a):
    """De pé, com as mãos nos olhos: a vez dela de não olhar."""
    return standing("sister_wall", *a, (((-.170, -.105, .455), (-.074, -.118, .515), (.42, -.02, .9), (-.35, -1, .1)), ((.170, -.105, .455), (.074, -.118, .515), (-.42, -.02, .9), (.35, -1, .1))), .16)


def sister_stand(*a):
    """De pé, braços soltos, olhando para baixo."""
    return standing("sister_stand", *a, (((-.150, .020, .205), (-.158, -.016, .050), (.06, -.10, -1), (-1, -.2, 0)), ((.150, .020, .205), (.158, -.016, .050), (-.06, -.10, -1), (1, -.2, 0))), .24)


def sister_hand(*a):
    """De pé, com a mão estendida para trás, à espera de outra."""
    return standing("sister_hand", *a, (((-.150, .020, .205), (-.158, -.016, .050), (.06, -.10, -1), (-1, -.2, 0)), ((.158, .100, .235), (.176, .232, .160), (.10, 1, -.30), (.55, -.25, -.8))), .07)


def sister_kneel(materials, hair_look):
    """Ajoelhada, curvada sobre o que faz."""
    def legs(kit, bm):
        for s in (-1, 1):
            limb(bm, [(s * .072, .06, .055, .036), (s * .066, .17, .050, .032), (s * .060, .25, .044, .024)], .008)
            kit.tube("Linen", [(s * .067, .165, .050), (s * .063, .20, .048), (s * .058, .28, .040)], [.0345, .031, .025], 20)
            turn = Matrix.Translation((s * .054, .335, .062)) @ Matrix.Rotation(math.pi, 4, "X") @ Matrix.Rotation(-.25, 4, "X")
            before = len(kit.bm.verts)
            shoe(kit, "RedLeather", 0, 0, .175, .068, "child")
            kit.bm.verts.ensure_lookup_table()
            bmesh.ops.transform(kit.bm, matrix=turn, verts=kit.bm.verts[before:])
        table = ((.285, .0, .100, .074), (.25, -.012, .126, .108), (.19, -.034, .158, .170), (.12, -.052, .182, .222), (.06, -.060, .198, .252), (.012, -.062, .214, .272))
        gown(kit, "FadedRed", table, lambda z: folds(z, .03, .28, .075, 12, 9), 26)
        kit.loft("FadedRed", [ring(rx, ry, z, cy=-.05) for z, rx, ry in ((.02, .15, .21), (.12, .14, .17), (.22, .10, .09))])
    arms = (((-.158, -.110, .235), (-.070, -.236, .125), (.30, -1, -.35), (-.2, -.3, 1)), ((.158, -.110, .235), (.100, -.244, .108), (-.25, -1, -.35), (.2, -.3, 1)))
    place = Matrix.Translation((0, 0, .17)) @ Matrix.Rotation(.24, 4, "X")
    return girl("sister_kneel", materials, hair_look, arms, .40, place, legs, .13)


# --- Quem joga ---------------------------------------------------------------------

EYE = Vector((.0312, -.0632, 1.128))
EYEBALL = .0125
NECK = Vector((0, .022, .985))
# A cabeça de baixo para cima: (z, meia largura, frente, nuca), em metros.
SKULL = ((1.0165, .006, -.050, -.034), (1.0185, .021, -.0655, .000), (1.026, .036, -.0735, .030), (1.040, .0475, -.0775, .056), (1.062, .0580, -.0800, .074), (1.085, .0645, -.0810, .088), (1.105, .0690, -.0805, .097), (1.128, .0715, -.0810, .102), (1.150, .0740, -.0850, .105), (1.175, .0745, -.0825, .104), (1.200, .0690, -.0740, .096), (1.222, .0560, -.0550, .079), (1.235, .0370, -.0300, .054), (1.240, .0080, .0000, .024))


def bump(x, z, cx, cz, sx, sz):
    return math.exp(-((x - cx) / sx) ** 2 - ((z - cz) / sz) ** 2)


def rims(x, wide):
    """Altura da pálpebra de cima e da de baixo em x, ou None fora do olho."""
    t = (abs(x) - EYE.x) / .0148
    if abs(t) >= 1:
        return None
    tilt = .0012 * t  # o canto de fora um pouco mais alto
    arch = (1 - t * t) ** .75
    return EYE.z + tilt + (.0050 + wide) * arch, EYE.z + tilt - (.0040 + wide * .35) * arch


def opening(x, z, wide):
    """Olho amendoado: negativo dentro da abertura, em metros até a borda."""
    edges = rims(x, wide)
    return max(z - edges[0], edges[1] - z) if edges else .02


def shut(spot, wide):
    """Onde o ponto do rosto fica com o olho fechado: a pálpebra de cima desce."""
    x, y, z = spot
    edges = rims(x, wide)
    if y > -.02 or edges is None or z < edges[1] or z > edges[0] + .009:
        return spot
    high, low = edges
    inside = z < high
    z = low + .0002 if inside else z - (high - low) * ease(1 - (z - high) / .009)
    far = (EYEBALL + .0013) ** 2 - (abs(x) - EYE.x) ** 2 - (z - EYE.z) ** 2
    lid = EYE.y - math.sqrt(max(0, far))
    return Vector((x, lid + .0012 if inside else min(y, lid), z))


def relief(x, z, wide):
    """Quanto o rosto avança (negativo) ou afunda em cada ponto."""
    s = abs(x)
    y = 0
    # Nariz: ponte estreita, ponta, abas e narinas.
    tall = along(((1.152, 0), (1.142, .0022), (1.128, .0065), (1.112, .0125), (1.097, .0190), (1.090, .0186), (1.0835, .0080), (1.0785, 0)), z)[0]
    slim = along(((1.150, .0100), (1.128, .0072), (1.108, .0080), (1.092, .0090), (1.080, .0085)), z)[0]
    y -= tall * math.exp(-(s / slim) ** 2.2)
    y -= .0070 * bump(s, z, .0115, 1.0875, .0052, .0052)
    y += .0035 * bump(s, z, .0060, 1.0815, .0030, .0022)
    # Testa, órbitas e maçãs.
    y -= .0028 * bump(s, z, .027, 1.1495, .022, .0075)
    y += .0070 * bump(s, z, .0310, 1.1290, .019, .0125) + .0030 * bump(s, z, .0165, 1.1300, .0055, .0090)
    y -= .0028 * bump(s, z, .0430, 1.1030, .019, .014)
    # Boca fechada, sem bico, e o queixo.
    if s < .0225:
        y -= .0036 * bump(0, z, 0, 1.0678 - .0012 * math.exp(-(s / .004) ** 2), 1, .0040) * (1 - (s / .0225) ** 2) ** .8
        y -= .0052 * bump(0, z, 0, 1.0568, 1, .0050) * (1 - (s / .0225) ** 2) ** 1.2
        y += .0034 * bump(0, z, 0, 1.0628 - .0014 * (s / .0225) ** 2, 1, .0014) * (1 - (s / .0225) ** 4)
    y += .0022 * bump(x, z, 0, 1.0470, .016, .0045) + .0010 * bump(x, z, 0, 1.0750, .0030, .0050)
    y -= .0042 * bump(x, z, 0, 1.0320, .0150, .0095)
    return y


def spaced(low, high, count, dense):
    """Valores de low a high, mais juntos perto dos pontos de dense: (lugar, largura, força)."""
    fine = [low + (high - low) * i / 2000 for i in range(2001)]
    weight, total = [0], 0
    for a, b in zip(fine, fine[1:]):
        total += (b - a) * (1 + sum(k * math.exp(-(((a + b) / 2 - at) / w) ** 2) for at, w, k in dense))
        weight.append(total)
    values, i = [], 0
    for n in range(count):
        while weight[i + 1] < total * n / (count - 1) - 1e-12 and i < 1999:
            i += 1
        t = (total * n / (count - 1) - weight[i]) / (weight[i + 1] - weight[i])
        values.append(fine[i] + (fine[i + 1] - fine[i]) * t)
    return values


def skull_at(t):
    """Corte da cabeça no ponto t da tabela, de 0 a 1, em curva suave."""
    t *= len(SKULL) - 1
    i = min(int(t), len(SKULL) - 2)
    f = t - i
    a, b, c, d = (SKULL[max(0, min(len(SKULL) - 1, k))] for k in (i - 1, i, i + 1, i + 2))
    return tuple(.5 * (2 * q + (r - p) * f + (2 * p - 5 * q + 4 * r - s) * f * f + (3 * q - p - 3 * r + s) * f ** 3) for p, q, r, s in zip(a, b, c, d))


def face(materials, wide):
    """Cabeça e pescoço numa pele só, com a abertura dos olhos, pintada nos vértices."""
    steps = len(SKULL) - 1
    rows = spaced(0, 1, 150, ((7.4 / steps, .085, 6), (4 / steps, .05, 2.5), (5.3 / steps, .05, 1.5)))
    turns = spaced(-math.pi, math.pi, 151, ((0, .75, 5),))[:-1]
    bm = bmesh.new()
    tint = bm.verts.layers.float_color.new("Tint")
    skin, warm, lip, dark = Vector((.45, .295, .215)), Vector((.44, .205, .145)), Vector((.34, .135, .105)), Vector((.012, .008, .007))
    grid = []
    for t in rows:
        z, w, front, back = skull_at(t)
        row = []
        for turn in turns:
            c, s = math.cos(turn), math.sin(turn)
            x = w * math.copysign(abs(s) ** .92, s)
            y = .010 + (front - .010) * abs(c) ** .90 if c > 0 else .010 + (back - .010) * abs(c) ** .95
            color = skin.lerp(warm, max(0, .16 + .25 * noise.noise(Vector((x, y, z)) * 30)))
            if c > 0:
                ahead = ease(c / .35)
                y += relief(x, z, wide) * ahead
                hole = opening(x, z, wide)
                dx, dz = abs(x) - EYE.x, z - EYE.z
                far = (EYEBALL + .0011) ** 2 - dx * dx - dz * dz
                if far > 0:  # a pálpebra veste o globo
                    y = min(y, EYE.y - math.sqrt(far))
                if hole < 0:
                    y = EYE.y + .002
                for cx, cz, sx, sz, much in ((.040, 1.100, .020, .013, .35), (0, 1.092, .013, .009, .40), (0, 1.033, .015, .009, .15)):
                    color = color.lerp(warm, much * bump(abs(x), z, cx, cz, sx, sz))
                # Olheira, dobra da pálpebra, cílios, narina, e lábios.
                color = color.lerp(Vector((.27, .150, .125)), .55 * bump(abs(x), z, .028, 1.1185, .014, .0045) + .45 * bump(abs(x), z, .030, 1.1365 + wide, .015, .0022))
                if z > EYE.z:
                    color = color.lerp(dark, .92 * ease(1 - max(0, hole) / .0022))
                else:
                    color = color.lerp(Vector((.24, .10, .085)), .8 * ease(1 - max(0, hole) / .0016))
                color = color.lerp(dark, .85 * min(1, 1.4 * bump(abs(x), z, .0062, 1.0815, .0030, .0017)))
                mouth = max(0, 1 - (abs(x) / .0222) ** 2) ** .8
                color = color.lerp(lip, .75 * mouth * max(bump(0, z, 0, 1.0670, 1, .0030 * mouth + .0006), bump(0, z, 0, 1.0576, 1, .0040 * mouth + .0006)))
                color = color.lerp(Vector((.07, .025, .02)), .85 * mouth * bump(0, z, 0, 1.0628 - .0014 * (abs(x) / .0225) ** 2, 1, .0011))
            # Onde nasce cabelo, o couro é escuro: nada claro entre as mechas.
            line = along(((1.215, -.075), (1.190, -.055), (1.150, -.022), (1.115, .012), (1.085, .040), (1.055, .060)), z)[0] if z > 1.055 else 1
            color = color.lerp(dark, ease((y - line) / .012 + .5))
            vert = bm.verts.new((x, y, z))
            vert[tint] = (*color, 1)
            row.append(vert)
        grid.append(row)
    for a, b in zip(grid, grid[1:]):
        for k in range(len(turns)):
            bm.faces.new((a[k], a[(k + 1) % len(turns)], b[(k + 1) % len(turns)], b[k]))
    bm.faces.new(grid[0])
    bm.faces.new(grid[-1])
    # Pescoço, atrás do queixo.
    neck = [[bm.verts.new((math.cos(k * TAU / 40) * r, cy + math.sin(k * TAU / 40) * r * 1.06, z)) for k in range(40)] for z, r, cy in ((.90, .058, .020), (.94, .0485, .021), (.98, .0455, .024), (1.02, .0455, .028), (1.07, .048, .032))]
    for ring_ in neck:
        for vert in ring_:
            vert[tint] = (*skin.lerp(warm, .25), 1)
    for a, b in zip(neck, neck[1:]):
        for k in range(40):
            bm.faces.new((a[k], a[(k + 1) % 40], b[(k + 1) % 40], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Face")
    bm.to_mesh(mesh)
    bm.free()
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.color_attributes.active_color = mesh.color_attributes["Tint"]
    mesh.materials.append(materials["Skin"])
    obj = ritual.link("Face", mesh)
    reshape(obj, "Blink", lambda spot: shut(spot, wide))
    return obj


def reshape(obj, name, move):
    """Uma forma (shape key) em que cada ponto vai para move(ponto)."""
    if not obj.data.shape_keys:
        obj.shape_key_add(name="Basis", from_mix=False)
    key = obj.shape_key_add(name=name, from_mix=False)
    for i, v in enumerate(obj.data.vertices):
        key.data[i].co = move(v.co.copy())


def ears(bm):
    for s in (-1, 1):
        limb(bm, [(s * .069, .008, 1.098, .0050), (s * .073, .010, 1.106, .0040), (s * .079, .024, 1.128, .0030), (s * .080, .023, 1.142, .0032), (s * .075, .010, 1.146, .0032), (s * .070, .003, 1.136, .0030)], .002)
        blob(bm, (s * .072, .013, 1.124), (.0040, .011, .020))


def brows(kit, front, wide):
    """Fios curtos, deitados para fora. Com medo, a ponta de dentro sobe."""
    rng = random.Random(8)
    tree = BVHTree.FromObject(front, bpy.context.evaluated_depsgraph_get())
    for s in (-1, 1):
        for i in range(190):
            u = rng.random()
            arc = 1.1452 + wide * .8 + .0048 * math.sin(math.pi * min(1, u * .85 + .1)) - .0045 * u * u + wide * 1.1 * (1 - u)
            z = arc + rng.uniform(-1, 1) * (.0007 + .0020 * (1 - u) ** .7)
            x = .0125 + .035 * u
            points = []
            for t in (0, .5, 1):
                spot, normal, _, _ = tree.ray_cast(Vector((s * (x + .0055 * t), -.2, z + (.0030 * (1 - u * 1.6)) * t)), Vector((0, 1, 0)))
                points.append(spot + normal * (.0003 + .0006 * math.sin(math.pi * t)))
            kit.tube("Scalp", points, [.0005, .0005, .0001], 3)


def eyes(materials):
    """EyeR e EyeL, cada um com a origem no meio do globo."""
    made = []
    for s, name in ((-1, "EyeR"), (1, "EyeL")):
        kit = Kit(1)
        for material, r, squash, ahead in (("Eye", EYEBALL, 1, 0), ("Iris", .0061, .30, .0111), ("Pupil", .0027, .30, .0124)):
            bm = bmesh.new()
            bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=14, radius=r)
            kit.absorb(bm, material, Matrix.Translation((0, -ahead, 0)) @ Matrix.Diagonal((1, squash, 1, 1)), True)
        eye = kit.finish(name, materials)
        eye.location = (s * EYE.x, EYE.y, EYE.z)
        made.append(eye)
    return made


def breathe(spot):
    """O peito enche: sobe nos ombros e avança na frente. Os braços quase não vão."""
    if spot.z > 1.02:
        return spot
    trunk = ease((spot.z - .58) / .26) * ease((spot.y + .15) / .06) * ease((.27 - abs(spot.x)) / .08)
    chest = math.exp(-((spot.z - .80) / .09) ** 2) * ease(-spot.y / .08) * ease((.15 - abs(spot.x)) / .06)
    return spot + Vector((0, -.007 * chest, .0065 * trunk))


def sweater(arms, low):
    """Blusão de lã: o corpo e as mangas numa malha só. arms: (ombro, cotovelo, pulso)."""
    bm = bmesh.new()
    limb(bm, [(0, .0, low + .05, .118), (0, .004, .62, .108), (0, .006, .74, .114), (0, .010, .85, .108)], .016)
    for s in (-1, 1):
        limb(bm, [(s * .050, .0, low + .05, .102), (s * .055, .0, .62, .094), (s * .064, .004, .74, .098), (s * .080, .008, .84, .080), (s * .090, .006, .885, .056)], .014)
        limb(bm, [(s * .040, .014, .936, .034), (s * .095, .006, .915, .040), (s * .148, -.006, .876 + s * .008, .050)], .008)
    for shoulder, elbow, wrist in arms:
        a, b, c = map(Vector, (shoulder, elbow, wrist))
        limb(bm, [(*a, .056), (*a.lerp(b, .5), .051), (*b, .046), (*b.lerp(c, .4), .044), (*b.lerp(c, .85), .036), (*c, .033)], .008)
    obj = melt("Sweater", bm, .0065, 6, 15000)
    # Dobras onde o braço dobra e a lã sobra.
    normals = [v.normal.copy() for v in obj.data.vertices]
    for v, normal in zip(obj.data.vertices, normals):
        p = v.co
        rumple = noise.noise(Vector((p.x * 9, p.y * 9, p.z * 26))) * .0048 + noise.noise(p * 34) * .0018
        for _, elbow, _ in arms:
            near = max(0, 1 - (p - Vector(elbow)).length / .11)
            rumple += .0052 * near * math.sin((p - Vector(elbow)).length * 190)
        v.co += normal * rumple
    return obj


def cuffs(kit, arms):
    for _, elbow, wrist in arms:
        elbow, wrist = Vector(elbow), Vector(wrist)
        way = (wrist - elbow).normalized()
        side = way.orthogonal().normalized()
        up = way.cross(side)
        shell(kit, "Wool", [[wrist + way * t + (side * math.cos(k * TAU / 48) + up * math.sin(k * TAU / 48)) * r * (1 + .035 * (k % 2)) for k in range(48)] for t, r in ((-.024, .034), (-.012, .0345), (.012, .031), (.030, .029), (.034, .026))], .003)


def neck_roll(kit):
    """Gola alta dobrada, canelada e frouxa, em volta do pescoço."""
    loops = []
    for z, r in ((.925, .070), (.948, .073), (.966, .071), (.984, .067), (.996, .063), (1.000, .0595), (.995, .0555), (.975, .0535)):
        loop = []
        for k in range(96):
            a = k * TAU / 96
            sag = .010 * max(0, -math.sin(a)) + .0025 * math.sin(a * 3 + 1)
            loop.append(Vector((math.cos(a) * r * (1 + .016 * (k % 2)), .018 + math.sin(a) * r * 1.05, z - sag * .9 + .002 * noise.noise(Vector((math.cos(a) * 2, math.sin(a) * 2, z * 30))))))
        loops.append(loop)
    shell(kit, "Wool", loops, .004)


def person(name, materials, hair_look, arms, hands, extra, low, wide):
    kit, bm, warm, digits = Kit(5), bmesh.new(), [], []
    for (_, elbow, wrist), (way, back, side, curl) in zip(arms, hands):
        elbow, wrist = Vector(elbow), Vector(wrist)
        limb(bm, [(*elbow.lerp(wrist, .75), .024), (*wrist, .0195), (*(wrist + (wrist - elbow).normalized() * .012), .018)], .006)
        digits += hand(bm, wrist + (wrist - elbow).normalized() * .020, way, back, side, .98, curl)
        warm.append((wrist + Vector(way).normalized() * .15, .06, .5))
    skin = melt("Skin", bm, .0015, 5, 20000)
    paint(skin, materials, warm)
    bm = bmesh.new()
    ears(bm)
    sides = melt("Ears", bm, .0022, 3, 3000)
    paint(sides, materials, [((.078, .01, 1.118), .03, .4), ((-.078, .01, 1.118), .03, .4)])
    front = face(materials, wide)
    # Pele de quem não sai de casa, mas que não estoura na luz da tela.
    for part in (skin, sides, front):
        for dot in part.data.color_attributes["Tint"].data:
            dot.color = (*(c * .68 for c in dot.color[:3]), 1)
    finish_hands(skin, digits, materials, .56)
    hairs, roll = Kit(6), Kit(7)
    brows(hairs, front, wide)
    cuffs(kit, arms)
    neck_roll(roll)
    extra(kit)
    wool = sweater(arms, low)
    wool.data.materials.append(materials["Wool"])
    head = Matrix.Translation((0, .012, 1.158))

    def reach(azimuth):
        front = math.cos(azimuth)
        # Franja até a sobrancelha, orelha meio coberta, nuca curta.
        return .098 + .026 * abs(math.sin(azimuth * 2.5)) + .078 * ease((.60 - front) / .9)
    torso = ((1.02, .008, .050, .052), (.96, .006, .066, .068), (.92, 0, .12, .08))
    dull = hair_look.copy()
    dull.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = .62
    locks = hair("Hair", head, (.0775, .0965, .086), reach, torso, dull, 23, ((.001, 70, .8), (.004, 90, .5), (.007, 100, .25), (.011, 90, .05), (.014, 50, .05)), .015, .3, 0, .55)
    roll = roll.finish("Collar", materials)
    for part in (wool, roll):
        reshape(part, "Breath", breathe)
    # A cabeça gira na base do pescoço; scripts/person.gd é quem mexe.
    neck = ritual.marker("Head", NECK)
    tops = [front, sides, locks, hairs.finish("Brows", materials), *eyes(materials)]
    for part in tops:
        part.location = part.location - NECK
        part.parent = neck
    return [skin, wool, roll, kit.finish("Clothes", materials), neck, *tops]


def you(*a):
    """Na cadeira, com as mãos no teclado. Olhos em z=1.128."""
    arms = (((.158, -.010, .884), (.212, -.045, .655), (.118, -.285, .735)), ((-.156, -.010, .866), (-.212, -.045, .655), (-.118, -.285, .735)))
    hands = (((-.12, -1, -.06), (0, -.1, 1), -1, .45), ((.12, -1, -.06), (0, -.1, 1), 1, .45))

    def lap(kit):
        for s in (-1, 1):
            kit.tube("Trousers", [(s * .080, .02, .47), (s * .095, -.20, .49), (s * .100, -.40, .485)], [.088, .078, .062], 22)
    return person("you", *a, arms, hands, lap, .42, .0012)


def you_hiding(*a):
    """Encolhido no armário, com a mão na boca para não respirar. Olhos em z=1.128."""
    arms = (((.158, -.020, .882), (.205, -.155, .800), (.112, -.150, .985)), ((-.155, -.020, .868), (-.185, -.130, .660), (.020, -.185, .735)))
    hands = (((-.88, .10, .50), (.10, -1, .05), 1, .22), ((1, .02, .18), (.05, -1, .15), -1, .35))

    def crouch(kit):
        for s in (-1, 1):
            kit.tube("Trousers", [(s * .085, .03, .46), (s * .105, -.12, .49), (s * .115, -.245, .495), (s * .112, -.20, .33), (s * .105, -.13, .12)], [.090, .080, .064, .056, .046], 22)
            shoe(kit, "Leather", s * .105, -.16, .26, .095, "man", s * .10)
    return person("you_hiding", *a, arms, hands, crouch, .42, .0040)


# --- Exportar ----------------------------------------------------------------------

VIEWS = {"sister": ((.42, 1.75, 1.25, .62), (-.7, -1.6, 1.1, .62), (.12, .62, 1.12, .95)), "you": ((-.45, -1.15, 1.18, .92), (.10, -.42, 1.13, 1.105), (1.1, .5, 1.2, .85))}


def photograph(name, pieces, folder):
    scene = bpy.context.scene
    if scene.camera is None:
        scene.render.engine = "CYCLES"
        scene.cycles.samples, scene.cycles.use_denoising = 20, True
        scene.render.resolution_x, scene.render.resolution_y = 560, 720
        scene.world = bpy.data.worlds.new("Dark")
        scene.world.color = (.05, .05, .055)
        for position, energy in (((-1.5, 1.6, 2.2), 55), ((1.6, -1.5, 2.0), 55), ((1.8, 1.2, 1.0), 14)):
            data = bpy.data.lights.new("Lamp", "AREA")
            data.energy, data.size = energy, .6
            lamp = ritual.link("Lamp", data)
            lamp.location = position
            lamp.rotation_euler = (Vector((0, 0, .8)) - Vector(position)).to_track_quat("-Z", "Y").to_euler()
        scene.camera = ritual.link("Camera", bpy.data.cameras.new("Camera"))
    for obj in bpy.data.objects:
        obj.hide_render = obj.type == "MESH" and obj not in pieces
    for i, (x, y, z, at) in enumerate(VIEWS[name.split("_")[0]]):
        if name == "sister_kneel":
            z, at = z - .35, at - .35
        scene.camera.location = (x, y, z)
        scene.camera.rotation_euler = (Vector((0, 0, at)) - scene.camera.location).to_track_quat("-Z", "Y").to_euler()
        scene.camera.data.lens = 42
        scene.render.filepath = str(Path(folder) / f"{name}_{i}.png")
        bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials = make_materials()
    ritual.tint_skin(materials)
    look = doll.hair_material()
    only = ARGS[1:]
    for build in (sister_kneel, sister_stand, sister_hand, sister_wall, you, you_hiding):
        name = build.__name__
        if only and name not in only:
            continue
        random.seed(1)
        pieces = build(materials, look)
        bpy.context.view_layer.update()
        bpy.ops.object.select_all(action="DESELECT")
        for piece in pieces:
            piece.select_set(True)
        bpy.context.view_layer.objects.active = pieces[0]
        bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_animations=False, export_morph_normal=True)
        solid = [p for p in pieces if p.type == "MESH"]
        for piece in solid:
            piece.data.calc_loop_triangles()
        print("TRI", name, [len(p.data.loop_triangles) for p in solid])
        if ARGS:
            photograph(name, pieces, ARGS[0])
        for piece in pieces:
            piece.name = f"{name}_{piece.name}"


main()
