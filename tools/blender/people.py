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

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from furniture import ARGS, OUT, PALETTE, Kit, make_materials  # noqa: E402
from props import cloth, ring, shell, shoe  # noqa: E402

TAU = math.tau
PALETTE.update({
    "Skin": ((1, 1, 1), .55, 0), "Nail": ((.50, .33, .27), .4, 0), "Scalp": ((.0045, .0035, .0035), .9, 0),
    "Trousers": ((.035, .037, .045), 1, 0), "Eye": ((.30, .29, .27), .25, 0), "Iris": ((.006, .004, .003), .12, 0),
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


def hand(bm, kit, wrist, way, back, side, size=1.0, curl=.25, spread=.06):
    """Mão: way é o rumo dos dedos, back o das costas da mão; side 1 põe o polegar
    em way x back. curl dobra os dedos para a palma."""
    way, back = Vector(way).normalized(), Vector(back)
    back = (back - way * back.dot(way)).normalized()
    across = way.cross(back) * side
    wrist = Vector(wrist)

    def at(a, w, b):
        return wrist + (across * a + way * w + back * b) * size

    def ball(a, w, b, r):
        return (*at(a, w, b), r * size)
    tips = []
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
        limb(bm, points, .0025)
        tips.append((Vector(points[-1][:3]), Vector(points[-1][:3]) - Vector(points[-2][:3]), r))
    limb(bm, [ball(.024, .022, -.008, .0135), ball(.042, .046, -.013, .0115), ball(.050, .072, -.014 - .02 * curl, .0098), ball(.050, .092, -.015 - .04 * curl, .0078)], .003)
    for tip, toward, r in tips:
        toward.normalize()
        up = (back - toward * back.dot(toward)).normalized()
        ritual.nail_plate(kit, tip + up * r * size * .60 - toward * r * size * .55, toward, up, r * 1.45 * size, r * 1.5 * size)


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


# --- Cabelo ------------------------------------------------------------------------

def hair(name, head, radii, reach, torso, material, seed, layers, width=.021, neat=1.0):
    """Mechas que nascem no alto da cabeça, descem coladas nela e caem retas.

    head: matriz da cabeça, com o centro na origem. reach(azimute) é o comprimento,
    com 0 na frente. torso: tabela de (z, y do centro, rx, ry) que as mechas contornam."""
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
            half = wide * .5 * (.6 + .4 * min(1, t * 4)) * (1 - .55 * max(0, (t - .75) / .25) ** 2)
            # A imagem afina na ponta; quem corta o cabelo reto usa menos dela.
            rows.append([(bm.verts.new(point + across * half * s + out * (.0030 * (1 - s * s))), (column + .125 + s * .115, 1 - t * .86)) for s in (-1, 0, 1)])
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
        hand(bm, kit, place @ wrist, turn @ Vector(way), turn @ Vector(back), -s, .66, .30)
        warm += [(place @ elbow, .045, .45), (place @ (wrist + Vector(way).normalized() * .095), .040, .55)]
    limb(bm, [(0, .004, .36, .042), (0, .0, .42, .036), (0, -.004, .47, .037)], .006, place)
    head = place @ Matrix.Translation((0, -.006, .555)) @ Matrix.Rotation(nod, 4, "X")
    start = len(bm.verts)
    blob(bm, (0, .006, .012), (.074, .086, .088))
    blob(bm, (0, -.018, -.035), (.055, .058, .068))
    bm.verts.ensure_lookup_table()
    bmesh.ops.transform(bm, matrix=head, verts=bm.verts[start:])
    skin = melt("Skin", bm, .0032, 3, 15000)
    paint(skin, materials, warm)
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

def face(bm):
    """Cabeça adulta, com os olhos em z=1.128."""
    blob(bm, (0, .014, 1.165), (.074, .091, .082))
    blob(bm, (0, -.016, 1.122), (.063, .070, .060))
    blob(bm, (0, -.028, 1.080), (.052, .053, .046))
    blob(bm, (0, -.058, 1.040), (.021, .023, .017))
    for s in (-1, 1):
        blob(bm, (s * .030, -.034, 1.096), (.031, .034, .030))  # maçã do rosto
        blob(bm, (s * .027, -.066, 1.148), (.030, .016, .012))  # sobrancelha
        limb(bm, [(s * .041, .000, 1.082, .013), (s * .033, -.028, 1.058, .013), (s * .012, -.056, 1.041, .014)], .005)
        blob(bm, (s * .076, .010, 1.118), (.007, .015, .027))
        blob(bm, (s * .008, -.088, 1.088), (.0070, .009, .0065))
    limb(bm, [(0, -.080, 1.140, .0075), (0, -.091, 1.115, .0075), (0, -.100, 1.093, .0088)], .003)
    blob(bm, (0, -.0745, 1.0665), (.022, .010, .0050))
    blob(bm, (0, -.0730, 1.0570), (.018, .010, .0055))
    limb(bm, [(0, .012, 1.075, .046), (0, .010, 1.00, .047), (0, .008, .93, .052)], .008)


def sockets(obj):
    """Afunda as órbitas e a linha da boca."""
    for v in obj.data.vertices:
        p = v.co
        if p.y > -.03 or p.z < 1.0:
            continue
        for s in (-1, 1):
            offset = Vector(((p.x - s * .032) / .0175, (p.z - 1.127) / .0110))
            v.co.y += .0125 * math.exp(-offset.length_squared)
        v.co.y += .0030 * math.exp(-((p.z - 1.0612) / .0014) ** 2) * ease((.024 - abs(p.x)) / .008)


def eyes(kit):
    for s in (-1, 1):
        center = Vector((s * .032, -.0665, 1.1272))
        for material, r, squash in (("Eye", .0120, 1), ("Iris", .0066, .4)):
            bm = bmesh.new()
            bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=r)
            move = Matrix.Translation(center + Vector((0, 0 if material == "Eye" else -.0103, 0))) @ Matrix.Diagonal((1, squash, 1, 1))
            kit.absorb(bm, material, move, True)
        # Sobrancelha: fios curtos e juntos.
        for i in range(34):
            t = i / 33
            root = Vector((s * (.014 + .036 * t), -.0868 + .017 * t * t, 1.1455 + .006 * math.sin(t * 2.4)))
            kit.tube("Scalp", [root, root + Vector((s * .0065, .0012, .0020 - .003 * t))], [.0013, .0003], 4)


def lids(bm, wide):
    """wide: quanto os olhos estão arregalados, em metros."""
    for s in (-1, 1):
        for z, r, drop in ((1.1318 + wide, .0036, .0046), (1.1200 - wide * .5, .0026, -.0022)):
            limb(bm, [(s * .032 + (t - .5) * .032, -.0765 + .010 * (2 * abs(t - .5)) ** 2, z - drop * (2 * abs(t - .5)) ** 2, r) for t in (0, .25, .5, .75, 1)], .002)


def sweater(arms, low):
    """Blusão de lã: o corpo e as mangas numa malha só. arms: (ombro, cotovelo, pulso)."""
    bm = bmesh.new()
    limb(bm, [(0, .0, low + .05, .118), (0, .004, .62, .108), (0, .002, .74, .114), (0, .0, .83, .108)], .016)
    for s in (-1, 1):
        limb(bm, [(s * .050, .0, low + .05, .102), (s * .055, .0, .62, .094), (s * .066, .0, .74, .098), (s * .085, .0, .83, .080), (s * .100, .0, .87, .058)], .014)
        limb(bm, [(s * .045, .004, .925, .036), (s * .11, .002, .900, .044), (s * .165, .0, .872, .052)], .008)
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
    """Gola alta de lã, canelada."""
    shell(kit, "Wool", [[Vector((math.cos(k * TAU / 72) * r * (1 + .022 * (k % 2)), .006 + math.sin(k * TAU / 72) * r * 1.04 - tip * (math.sin(k * TAU / 72) < 0) * abs(math.sin(k * TAU / 72)), z)) for k in range(72)] for z, r, tip in ((.925, .078, .010), (.945, .070, .008), (.962, .066, .006), (.985, .063, .004), (1.000, .0625, .003), (1.004, .060, .003), (.998, .057, .002))], .004)


def person(name, materials, hair_look, arms, hands, extra, low, wide):
    kit, bm, warm = Kit(5), bmesh.new(), []
    flesh = bmesh.new()
    face(flesh)
    for (_, elbow, wrist), (way, back, side, curl) in zip(arms, hands):
        elbow, wrist = Vector(elbow), Vector(wrist)
        limb(bm, [(*elbow.lerp(wrist, .75), .024), (*wrist, .0195), (*(wrist + (wrist - elbow).normalized() * .012), .018)], .006)
        hand(bm, kit, wrist + (wrist - elbow).normalized() * .020, way, back, side, .98, curl)
        warm.append((wrist + Vector(way).normalized() * .15, .06, .5))
    skin = melt("Skin", bm, .0030, 3, 12000)
    # O rosto é mais liso que as mãos.
    front = melt("Face", flesh, .0030, 9, 13000)
    sockets(front)
    flesh = bmesh.new()
    lids(flesh, wide)
    eyelids = melt("Lids", flesh, .0012, 3, 2500)
    warm += [((0, -.098, 1.09), .022, .35), ((.040, -.060, 1.09), .030, .25), ((-.040, -.060, 1.09), .030, .25), ((0, -.088, 1.062), .020, .55), ((.078, .01, 1.118), .03, .4), ((-.078, .01, 1.118), .03, .4)]
    for part in (skin, front, eyelids):
        paint(part, materials, warm)
    eyes(kit)
    cuffs(kit, arms)
    neck_roll(kit)
    extra(kit)
    wool = sweater(arms, low)
    wool.data.materials.append(materials["Wool"])
    head = Matrix.Translation((0, .012, 1.158))
    start = len(kit.bm.verts)
    # Só a parte coberta: a testa e o rosto ficam livres.
    kit.loft("Scalp", [ring(rx, ry, z, 0, 7, 32, cy=cy) for z, rx, ry, cy in ((.093, .018, .020, .004), (.078, .046, .054, .004), (.050, .068, .078, .008), (.02, .074, .072, .020), (-.03, .073, .056, .036), (-.07, .058, .036, .040))])
    kit.bm.verts.ensure_lookup_table()
    bmesh.ops.transform(kit.bm, matrix=head, verts=kit.bm.verts[start:])

    def reach(azimuth):
        front = math.cos(azimuth)
        # Franja até a sobrancelha, orelha meio coberta, nuca curta.
        return .118 + .075 * ease((.75 - front) / .9)
    torso = ((1.02, .008, .050, .052), (.96, .006, .066, .068), (.92, 0, .12, .08))
    locks = hair("Hair", head, (.077, .094, .092), reach, torso, hair_look, 23, ((.002, 56, .7), (.005, 66, .42), (.008, 70, .2), (.011, 52, .05)), .019, .45)
    return [skin, front, eyelids, wool, kit.finish("Clothes", materials), locks]


def you(*a):
    """Na cadeira, com as mãos no teclado. Olhos em z=1.128."""
    arms = (((.168, 0, .868), (.212, -.045, .655), (.118, -.285, .735)), ((-.168, 0, .868), (-.212, -.045, .655), (-.118, -.285, .735)))
    hands = (((-.12, -1, -.06), (0, -.1, 1), -1, .45), ((.12, -1, -.06), (0, -.1, 1), 1, .45))

    def lap(kit):
        for s in (-1, 1):
            kit.tube("Trousers", [(s * .080, .02, .47), (s * .095, -.20, .49), (s * .100, -.40, .485)], [.088, .078, .062], 22)
    return person("you", *a, arms, hands, lap, .42, .0012)


def you_hiding(*a):
    """Encolhido no armário, com a mão na boca para não respirar. Olhos em z=1.128."""
    arms = (((.165, -.012, .862), (.205, -.155, .800), (.112, -.150, .985)), ((-.165, -.012, .862), (-.185, -.130, .660), (.020, -.185, .735)))
    hands = (((-.88, .10, .50), (.10, -1, .05), 1, .22), ((1, .02, .18), (.05, -1, .15), -1, .35))

    def crouch(kit):
        for s in (-1, 1):
            kit.tube("Trousers", [(s * .085, .03, .46), (s * .105, -.12, .49), (s * .115, -.245, .495), (s * .112, -.20, .33), (s * .105, -.13, .12)], [.090, .080, .064, .056, .046], 22)
            shoe(kit, "Leather", s * .105, -.16, .26, .095, "man", s * .10)
    return person("you_hiding", *a, arms, hands, crouch, .42, .0040)


# --- Exportar ----------------------------------------------------------------------

VIEWS = {"sister": ((.42, 1.75, 1.25, .62), (-.7, -1.6, 1.1, .62), (.12, .62, 1.12, .95)), "you": ((-.45, -1.15, 1.18, .92), (.12, -.52, 1.14, 1.10), (1.1, .5, 1.2, .85))}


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
    ritual.tint_skin(materials["Skin"])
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
        bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_animations=False)
        for piece in pieces:
            piece.data.calc_loop_triangles()
        print("TRI", name, [len(p.data.loop_triangles) for p in pieces])
        if ARGS:
            photograph(name, pieces, ARGS[0])
        for piece in pieces:
            piece.name = f"{name}_{piece.name}"


main()
