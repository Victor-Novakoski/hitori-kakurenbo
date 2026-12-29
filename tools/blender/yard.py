"""Modela o que prende a casa ao chão e exporta assets/furniture/yard_*.glb.

Uso: blender --background --factory-startup --python tools/blender/yard.py -- [pasta de fotos]

Mesmas regras de furniture.py. As três peças já saem no lugar: a origem é a da casa, x
para leste e o jardim em -Y, com o chão em z = GROUND. As medidas são de tools/house_plan.gd.
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from furniture import main  # noqa: E402
from props import lump  # noqa: E402

TAU = math.tau
KEN = .91
GROUND = -.45
GRAVEL = .85  # a mesma largura de shaders/ground.gdshader

# O contorno da casa, em meio ken, com y para o sul como na planta.
HOUSE = [(-2, -6), (13, -6), (13, 0), (14, 0), (14, 2), (15.6, 2), (15.6, 3), (14, 3), (14, 5), (-1, 5), (-1, 6.5), (-2.5, 6.5), (-2.5, 4), (-1, 4), (-1, 0), (-2, 0)]
# No norte, os vãos das duas portas.
DOORS = [(1.95 * KEN, 4.05 * KEN), (6.86 - .45, 6.86 + .45)]


def grown(by):
    """O contorno em metros, afastado [by] da parede. y ainda para o sul."""
    points = [(x * KEN, y * KEN) for x, y in HOUSE]
    out = []
    for i, (x, y) in enumerate(points):
        (ax, ay), (bx, by_) = points[i - 1], points[(i + 1) % len(points)]
        # Sentido horário com y para baixo: o lado de fora fica à esquerda de quem anda.
        shift = [0, 0]
        for dx, dy in ((x - ax, y - ay), (bx - x, by_ - y)):
            size = math.hypot(dx, dy)
            shift[0] += dy / size * by
            shift[1] -= dx / size * by
        out.append((x + shift[0], y + shift[1]))
    return out


def sides(points):
    return [(points[i], points[(i + 1) % len(points)]) for i in range(len(points))]


def yard_base(kit):
    """Pedras de fundação no pé da parede e a fileira que segura o cascalho."""
    for index, ((ax, ay), (bx, by)) in enumerate(sides(grown(.045))):
        length = math.hypot(bx - ax, by - ay)
        way = ((bx - ax) / length, (by - ay) / length)
        done = -.05
        while done < length + .05:
            size = min(kit.rng.uniform(.62, 1.05), length + .05 - done)
            middle = done + size / 2
            x, y = ax + way[0] * middle, ay + way[1] * middle
            done += size
            if size < .06 or (index == 0 and any(a < x + size / 2 and x - size / 2 < b for a, b in DOORS)):
                continue
            tall = .27 + kit.rng.uniform(-.012, .012)
            bed = GROUND - .06
            kit.box("Stone", (x, -y, bed + tall / 2), (size - .008, .15, tall) if way[0] else (.15, size - .008, tall), .016)
    for index, ((ax, ay), (bx, by)) in enumerate(sides(grown(GRAVEL + .03))):
        if index == 0:  # no norte o quintal é mais alto e tem o caminho de pedra
            continue
        length = math.hypot(bx - ax, by - ay)
        done = 0
        while done < length - .05:
            size = kit.rng.choice((.10, .13, .17, .22, .30)) * kit.rng.uniform(.85, 1.15)
            x, y = ax + (bx - ax) / length * (done + size / 2), ay + (by - ay) / length * (done + size / 2)
            done += size * .93
            # A saída da varanda fica livre, e aqui e ali uma pedra afundou.
            if (4.55 < x < 5.5 and y > 4) or kit.rng.random() < .07:
                continue
            spot = Vector((x + kit.rng.gauss(0, .018), -y + kit.rng.gauss(0, .018), GROUND - .02))
            lump(kit, "Stone", spot, (size * .56, size * kit.rng.uniform(.38, .52), kit.rng.uniform(.04, .075)), .6, 2, 1.3)


def leaf(kit, base, way, length, width, material="Foliage"):
    """Folha de dois lados, em losango."""
    way = way.normalized()
    side = way.cross(Vector((kit.rng.uniform(-1, 1), kit.rng.uniform(-1, 1), kit.rng.uniform(-1, 1)))).normalized() * width / 2
    corners = [base, base + way * length * .5 + side, base + way * length, base + way * length * .5 - side]
    index = kit.slot(material)
    for order in (corners, corners[::-1]):
        face = kit.bm.faces.new([kit.bm.verts.new(p) for p in order])
        face.material_index = index


def bush(kit, x, y, wide, tall, leaves):
    """Arbusto podado redondo: miolo escuro e folha por fora."""
    middle = Vector((x, -y, GROUND + tall * .42))
    size = Vector((wide / 2, wide / 2 * kit.rng.uniform(.85, 1), tall * .56))
    lump(kit, "Foliage", middle, size * .93, .22, 3, 2.2)
    for _ in range(leaves):
        a, up = kit.rng.uniform(0, TAU), kit.rng.uniform(-.55, 1)
        flat = math.sqrt(1 - up * up)
        out = Vector((math.cos(a) * flat, math.sin(a) * flat, up))
        spot = middle + Vector((out.x * size.x, out.y * size.y, out.z * size.z)) * kit.rng.uniform(.86, 1.04)
        way = out + Vector([kit.rng.uniform(-.8, .8) for _ in range(3)])
        leaf(kit, spot, way, kit.rng.uniform(.05, .085), .034)


def tuft(kit, x, y, count, tall, spread=.05):
    for _ in range(count):
        base = Vector((x + kit.rng.gauss(0, spread), -y + kit.rng.gauss(0, spread), GROUND - .01))
        a, h = kit.rng.uniform(0, TAU), tall * kit.rng.uniform(.5, 1.1)
        lean = Vector((math.cos(a), math.sin(a), 0)) * h * kit.rng.uniform(.2, .7)
        kit.tube("DryGrass", [base, base + lean * .3 + Vector((0, 0, h * .6)), base + lean + Vector((0, 0, h * .85))], [.004, .003, .0008], 3)


# x, y, largura, altura. Os mesmos lugares têm corpo em house_plan.gd (BUSHES).
BUSHES = [(-6.9, 11.7, 1.3, 1.0), (-4.6, 11.9, 1.0, .75), (-1.4, 11.85, 1.2, .9), (3.4, 11.95, 1.0, .7), (5.3, 11.85, 1.25, .95), (10.3, 11.8, 1.35, 1.05), (11.7, 12.0, .9, .65), (15.6, 11.8, 1.3, 1.0), (18.9, 11.4, 1.5, 1.2), (19.2, 6.6, 1.1, .85), (-7.2, 6.3, 1.1, .85)]


def yard_plants(kit):
    """O que cresce encostado no muro e na fileira de pedras, e as folhas caídas."""
    for x, y, wide, tall in BUSHES:
        bush(kit, x, y, wide, tall, int(430 * wide))
    for _ in range(58):  # pé do muro do sul
        tuft(kit, kit.rng.uniform(-7.8, 19.8), 12.5 - abs(kit.rng.gauss(.08, .10)), kit.rng.randint(5, 10), kit.rng.uniform(.14, .38))
    for x in (-7.9, 19.9):
        for _ in range(12):
            tuft(kit, x + (.1 if x < 0 else -.1), kit.rng.uniform(4.3, 12.2), 7, kit.rng.uniform(.14, .34))
    for index, ((ax, ay), (bx, by)) in enumerate(sides(grown(GRAVEL + .14))):
        length = math.hypot(bx - ax, by - ay)
        for _ in range(0 if index == 0 else int(length * 1.1)):
            t = kit.rng.random()
            x, y = ax + (bx - ax) * t, ay + (by - ay) * t
            if not (4.3 < x < 5.8 and y > 4):
                tuft(kit, x, y, kit.rng.randint(4, 8), kit.rng.uniform(.08, .2), .035)
    for _ in range(420):  # folhas no chão, mais perto das duas árvores
        tree = kit.rng.choice(((7.6, 8.2), (1.0, 9.6), None))
        x, y = (kit.rng.uniform(-7.5, 19.5), kit.rng.uniform(5.7, 12.3)) if tree is None else (tree[0] + kit.rng.gauss(0, 1.3), tree[1] + kit.rng.gauss(0, 1.2))
        if not (5.6 < y < 12.4) or math.hypot(x - 3.5, y - 9.2) < 1.05:
            continue
        a, size = kit.rng.uniform(0, TAU), kit.rng.uniform(.035, .06)
        way, side = Vector((math.cos(a), math.sin(a), 0)) * size, Vector((-math.sin(a), math.cos(a), 0)) * size * .3
        base = Vector((x, -y, GROUND + .006))
        index = kit.slot("DeadLeaf")
        points = [base, base + way * .5 - side + Vector((0, 0, .006)), base + way + Vector((0, 0, .012)), base + way * .5 + side + Vector((0, 0, .004))]
        kit.bm.faces.new([kit.bm.verts.new(p) for p in points]).material_index = index


def pane(kit, x, y, z, wide, along_x):
    """Janela apagada: vidro escuro, caixilho e peitoril. A casa está de um lado dela."""
    def part(material, across, up, size, tall, thick):
        kit.box(material, (x + across, y, z + up) if along_x else (x, y + across, z + up), (size, thick, tall) if along_x else (thick, size, tall), 0)
    part("Dark", 0, 0, wide, 1.0, .06)
    for across in (-wide / 2, 0, wide / 2):
        part("Wood", across, 0, .06, 1.08, .11)
    for up in (-.52, .52):
        part("Wood", 0, up, wide + .1, .06, .16)


def neighbour(kit, x, y, wide, deep, wall, high):
    """Casa do outro lado do muro: paredes, janelas apagadas e o telhado contra o céu."""
    kit.box("OldWall", (x, -y, GROUND + wall / 2), (wide, deep, wall), 0)
    for z in [GROUND + wall - 1.05] + ([GROUND + 1.7] if wall > 4 else []):
        for along_x, size in ((True, wide), (False, deep)):
            count = max(int(size / 2.4), 1)
            for i in range(count):
                at = (i + .5) * size / count - size / 2 + kit.rng.uniform(-.2, .2)
                glass = kit.rng.choice((1.1, 1.5, 1.7))
                for s in (-1, 1):
                    if along_x:
                        pane(kit, x + at, -y + s * deep / 2, z, glass, True)
                    else:
                        pane(kit, x + s * wide / 2, -y + at, z, glass, False)
    if wall > 4:  # a cinta entre os dois andares
        kit.box("Wood", (x, -y, GROUND + 2.75), (wide + .08, deep + .08, .12), 0)
    low = GROUND + wall
    over, run = .55, min(wide, deep) / 2
    outer = [(-wide / 2 - over, -deep / 2 - over), (wide / 2 + over, -deep / 2 - over), (wide / 2 + over, deep / 2 + over), (-wide / 2 - over, deep / 2 + over)]
    long_x = wide >= deep
    end = (wide / 2 - run * .7) if long_x else (deep / 2 - run * .7)
    top = [(-end, 0), (end, 0), (end, 0), (-end, 0)] if long_x else [(0, -end), (0, -end), (0, end), (0, end)]
    kit.loft("RoofTile", [[Vector((x + a, -y + b, z)) for a, b in outer] for z in (low - .08, low + .04)] + [[Vector((x + a, -y + b, high + GROUND)) for a, b in top]], smooth=False)
    ridge = [(x - end - .12, -y), (x + end + .12, -y)] if long_x else [(x, -y - end - .12), (x, -y + end + .12)]
    kit.tube("RoofTile", [(*ridge[0], high + GROUND + .06), (*ridge[1], high + GROUND + .06)], .13, 6)


def cedar(kit, x, y, tall, wide):
    """Cedro: um cone de ramos caídos, com a silhueta falhada."""
    kit.tube("Bark", [(x, -y, GROUND), (x, -y, GROUND + tall * .97)], [.16, .02], 6)
    for _ in range(int(tall * 330)):
        t = 1 - math.sqrt(kit.rng.random())
        a = kit.rng.uniform(0, TAU)
        reach = wide / 2 * (1 - t) ** .85 * (1 + .22 * math.sin(a * 3 + t * 17) + .12 * math.sin(a * 5 - t * 31)) + .03
        near = kit.rng.uniform(.35, .85)
        spot = Vector((x + math.cos(a) * reach * near, -y + math.sin(a) * reach * near, GROUND + tall * (.14 + .86 * t)))
        way = Vector((math.cos(a), math.sin(a), kit.rng.uniform(-.55, .1) + t * .7))
        leaf(kit, spot, way, reach * .35 + .16, kit.rng.uniform(.10, .17))


def yard_beyond(kit):
    """Os vizinhos por cima do muro. Do outro lado da rua, ao norte, é ending_street."""
    for house in ((-4.5, 19.5, 8.0, 5.5, 2.9, 4.4), (6.0, 21.5, 9.5, 6.0, 2.8, 4.5), (17.5, 19.0, 7.0, 5.5, 3.0, 4.6), (-15.0, 6.5, 5.5, 8.5, 2.9, 4.6), (26.5, 7.5, 5.5, 9.0, 2.8, 4.5),
                  # Dos lados, na mesma calçada: sobrados, como os do outro lado da rua.
                  (25.3, -6.2, 7.0, 6.4, 5.2, 6.7), (33.6, -6.0, 6.6, 6.6, 5.0, 6.6), (-13.4, -6.2, 7.0, 6.4, 5.2, 6.7), (-21.5, -6.0, 6.4, 6.6, 2.9, 4.6)):
        neighbour(kit, *house)
    for x, y, tall, wide in ((.9, 17.0, 4.3, 2.0), (12.0, 16.6, 4.7, 2.2), (13.3, 17.8, 3.8, 1.9), (-10.5, 14.5, 4.8, 2.4), (23.3, 14.6, 4.9, 2.4), (-10.6, .2, 4.0, 2.0), (22.6, .6, 4.2, 2.0)):
        cedar(kit, x, y, tall, wide)


def extra():
    made = {}
    for name, color in (("Foliage", (.05, .085, .045)), ("DeadLeaf", (.2, .1, .05)), ("OldWall", (.2, .18, .15))):
        made[name] = bpy.data.materials.new(name)
        shader = made[name].node_tree.nodes["Principled BSDF"]
        shader.inputs["Base Color"].default_value = (*color, 1)
        shader.inputs["Roughness"].default_value = 1
    return made


if __name__ == "__main__":
    main([yard_base, yard_plants, yard_beyond], {"yard_base": (22, 4), "yard_plants": (24, 4), "yard_beyond": (40, 6)}, extra)
