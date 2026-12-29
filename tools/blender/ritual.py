"""Modela o que a costura do ritual mostra de perto e exporta assets/furniture/ritual_*.glb.

Uso: blender --background --factory-startup --python tools/blender/ritual.py -- [pasta de fotos [modelo ...]]

Mesmas regras de furniture.py, mas aqui cada .glb tem várias peças, porque elas se
mexem: scripts/ritual/sewing.gd as procura pelo nome. O boneco enche por formas
(shape keys): Limbs, Belly e Settle no pano, mais Close1 a Close9 no rasgo, uma por
ponto. A origem é o tampo da mesa; no boneco, a cabeça aponta para +Y.
"""
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform

sys.path.insert(0, str(Path(__file__).resolve().parent))
from furniture import ARGS, OUT, PALETTE, Kit, make_materials  # noqa: E402
from props import cloth, pad  # noqa: E402

TAU = math.tau
STITCHES = 9
TEAR = (.018, -.064)  # começo e fim do rasgo, em y
PALETTE.update({
    "Blade": ((.42, .43, .44), .32, .35), "Rice": ((.40, .375, .30), .7, 0), "Nail": ((.58, .40, .33), .3, 0),
    "OldNail": ((.50, .33, .13), .35, 0), "Thread": ((.42, .012, .015), .75, 0), "RawCloth": ((.36, .29, .2), 1, 0),
    "Skin": ((1, 1, 1), .5, 0), "Fingernail": ((1, 1, 1), .35, 0),
})


# --- Formas moles --------------------------------------------------------------

BALL = []  # os pontos de uma esfera de raio 1; from_mesh junta depressa, create_icosphere não


def blob(bm, center, radii):
    ball = bpy.data.meshes.get("Ball")
    if ball is None:
        fresh = bmesh.new()
        bmesh.ops.create_icosphere(fresh, subdivisions=3, radius=1)
        ball = bpy.data.meshes.new("Ball")
        fresh.to_mesh(ball)
        fresh.free()
        BALL[:] = [v.co.copy() for v in ball.vertices]
    ball.vertices.foreach_set("co", [p[k] * radii[k] + center[k] for p in BALL for k in range(3)])
    bm.from_mesh(ball)


def chain(bm, points, step=.004):
    """Esferas ao longo de um caminho de (x, y, z, raio)."""
    for a, b in zip(points, points[1:]):
        count = max(1, int((Vector(b[:3]) - Vector(a[:3])).length / step))
        for i in range(count + 1):
            x, y, z, r = (a[k] + (b[k] - a[k]) * i / count for k in range(4))
            blob(bm, (x, y, z), (r, r, r))


def melt(name, bm, voxel, smooth, triangles):
    """Funde as formas numa pele só, com cerca de [triangles] triângulos."""
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = link(name, mesh)
    remesh = obj.modifiers.new("Remesh", "REMESH")
    remesh.mode, remesh.voxel_size = "VOXEL", voxel
    soften = obj.modifiers.new("Smooth", "SMOOTH")
    soften.factor, soften.iterations = .5, smooth
    bake_modifiers(obj)
    reduce = obj.modifiers.new("Reduce", "DECIMATE")
    reduce.ratio = min(1, triangles / (len(obj.data.polygons) * 2))
    bake_modifiers(obj)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.validate()
    obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))
    return obj


def bake_modifiers(obj):
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    obj.modifiers.clear()
    obj.data = mesh


def link(name, mesh):
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def marker(name, spot):
    obj = link(name, None)
    obj.location = spot
    return obj


def ease(value):
    value = max(0, min(1, value))
    return value * value * (3 - 2 * value)


# --- O boneco que enche ----------------------------------------------------------

def tear_x(y):
    return .002 * math.sin(y * 70) + .001


def tear_half(y):
    t = (TEAR[0] - y) / (TEAR[0] - TEAR[1])
    return .0125 * math.sin(math.pi * max(0, min(1, t))) ** .6


def stitch_y(number):
    return TEAR[0] - .006 + (TEAR[1] - TEAR[0] + .012) * (number - 1) / (STITCHES - 1)


class Filling:
    """A pele cheia e, para cada ponto dela, onde ele fica com o pano murcho."""

    def __init__(self):
        bm = bmesh.new()
        blob(bm, (.002, -.026, .044), (.050, .056, .043))
        blob(bm, (0, .030, .037), (.041, .052, .035))
        chain(bm, [(-.040, .072, .028, .015), (.040, .070, .028, .015)])
        chain(bm, [(0, .08, .028, .018), (0, .10, .028, .016)])
        blob(bm, (.001, .142, .037), (.038, .044, .036))
        for s in (-1, 1):
            chain(bm, [(s * .040, .070, .024, .015), (s * .066, .030, .021, .0145), (s * .078, -.020, .018, .012), (s * .086, -.075, .016, .0115), (s * .090, -.098, .014, .013), (s * .092, -.116, .011, .009)])
            chain(bm, [(s * .024, -.070, .028, .021), (s * .034, -.115, .022, .018), (s * .031, -.150, .020, .0155), (s * .038, -.196, .018, .015), (s * .044, -.212, .021, .0145)])
        self.skin = melt("Doll", bm, .0022, 5, 15000)
        for v in self.skin.data.vertices:
            v.co += v.normal * self.seam(v.co)
        self.skin.data.update()
        self.full = [v.co.copy() for v in self.skin.data.vertices]
        self.faces = [tuple(p.vertices) for p in self.skin.data.polygons]
        self.tree = BVHTree.FromPolygons(self.full, self.faces)
        self.normals = [v.normal.copy() for v in self.skin.data.vertices]
        self.empty = [self.sag(p) for p in self.full]

    def seam(self, p):
        """Relevo do pano cheio: costuras do lado, pregas no pescoço e no rasgo."""
        height = noise.noise(p * 30) * .0014 + noise.noise(p * 85) * .0006
        angle = math.atan2(p.z - .03, p.x)
        height += math.sin(angle * 13) * .0016 * math.exp(-((p.y - .096) / .012) ** 2)
        if p.z > .04 and TEAR[1] - .01 < p.y < TEAR[0] + .01:
            away = abs(p.x - tear_x(p.y))
            height += math.sin(p.y * 700) * .0009 * math.exp(-((away - .016) / .010) ** 2)
        return height

    def sag(self, p):
        """Sem arroz: chato, um pouco mais largo e amassado."""
        fold = 1 - abs(noise.noise(Vector((p.x * 26, p.y * 17, 3))))
        crease = 1 - abs(noise.noise(Vector((p.x * 60 + 5, p.y * 34, 8))))
        top = ease(p.z / .03)
        return Vector((p.x * 1.07 + .003 * noise.noise(p * 22), p.y + .003 * noise.noise(p * 20 + Vector((4, 0, 0))), .0015 + p.z * .19 + top * (fold ** 6 * .0055 + crease ** 8 * .0025)))

    def at(self, p):
        """(murcho, quanto é barriga, normal) do ponto da pele mais perto de p."""
        spot, normal, index, _ = self.tree.find_nearest(p)
        a, b, c = self.faces[index]
        low = barycentric_transform(spot, self.full[a], self.full[b], self.full[c], self.empty[a], self.empty[b], self.empty[c])
        return low + (p - spot), self.belly(p), normal

    @staticmethod
    def belly(p):
        return ease((.075 - abs(p.x)) / .03) * ease((.085 - p.y) / .05) * ease((p.y + .115) / .04)

    @staticmethod
    def settle(p):
        """Um volume que se ajeita por dentro, de um lado da barriga."""
        away = math.hypot(p.x + .024, (p.y + .006) * .8)
        other = math.hypot(p.x - .020, p.y + .050)
        return Vector((-.003, .002, .0075)) * math.exp(-(away / .017) ** 2) * ease(p.z / .05) - Vector((0, 0, .003)) * math.exp(-(other / .02) ** 2) * ease(p.z / .05)

    def on_top(self, x, y, lift=0.0):
        spot, _, _, _ = self.tree.ray_cast(Vector((x, y, .2)), Vector((0, 0, -1)))
        if spot is None:  # fora do boneco: a beira mais perto
            spot, _, _, _ = self.tree.find_nearest(Vector((x, y, .03)))
        return spot + Vector((0, 0, lift))

    def add_shapes(self, obj, extra=None):
        """Põe as formas em [obj], modelado em cima da pele cheia. extra: nome ->
        função que desloca um ponto."""
        full = [v.co.copy() for v in obj.data.vertices]
        found = [self.at(p) for p in full]
        shapes = {"Basis": lambda i: found[i][0],
                  "Limbs": lambda i: found[i][0].lerp(full[i], 1 - found[i][1]),
                  "Belly": lambda i: found[i][0].lerp(full[i], found[i][1]),
                  "Settle": lambda i: found[i][0] + self.settle(full[i])}
        for name, move in (extra or {}).items():
            shapes[name] = lambda i, move=move: found[i][0] + move(full[i])
        for name, place in shapes.items():
            key = obj.shape_key_add(name=name, from_mix=False)
            for i in range(len(full)):
                key.data[i].co = place(i)
        for i, spot in enumerate(full):
            obj.data.vertices[i].co = found[i][0]


def flat_uv(obj, places):
    """UV em metros, visto de cima do boneco cheio: o desenho do pano não escorrega."""
    layer = obj.data.uv_layers.active or obj.data.uv_layers.new(name="UVMap")
    for loop in obj.data.loops:
        p = places[loop.vertex_index]
        layer.data[loop.index].uv = (p.x + .5, p.y + .5 + (.3 if p.z < .012 else 0))


def closing(number):
    """Fecha o pedaço do rasgo em volta de um ponto."""
    step = (TEAR[0] - TEAR[1] - .012) / (STITCHES - 1)

    def move(p):
        away = (p.y - stitch_y(number)) / step
        first, last = number == 1 and away > 0, number == STITCHES and away < 0
        weight = 1 if first or last else max(0, 1 - abs(away))
        return Vector(((tear_x(p.y) - p.x) * .9 * weight, 0, 0))
    return move


def ritual_doll(materials):
    filling = Filling()
    rng = random.Random(5)
    closes = {f"Close{n}": closing(n) for n in range(1, STITCHES + 1)}
    places = [p.copy() for p in filling.full]
    filling.skin.data.materials.append(materials["RawCloth"])
    flat_uv(filling.skin, places)
    filling.add_shapes(filling.skin)

    # Rasgo: fundo escuro e as duas beiras do pano, desfiadas.
    kit = Kit(3)
    count = 40
    ys = [TEAR[0] + (TEAR[1] - TEAR[0]) * i / count for i in range(count + 1)]
    bm = bmesh.new()
    rows = [[bm.verts.new(filling.on_top(tear_x(y) + tear_half(y) * s, y, .0006)) for s in (-1, -.5, 0, .5, 1)] for y in ys[1:-1]]
    for a, b in zip(rows, rows[1:]):
        for k in range(4):
            bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.z for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    slot = kit.slot("Dark")
    copy = {v: kit.bm.verts.new(v.co) for v in bm.verts}
    for face in bm.faces:
        kit.bm.faces.new([copy[v] for v in face.verts]).material_index = slot
    bm.free()
    for s in (-1, 1):
        rim = [filling.on_top(tear_x(y) + s * (tear_half(y) + .0010), y, .0008 + .0007 * noise.noise(Vector((y * 160, s, 0)))) for y in ys]
        kit.tube("RawCloth", rim, [.0021 + .0006 * noise.noise(Vector((y * 210, s * 3, 2))) for y in ys], 7)
        for _ in range(16):
            y = rng.uniform(TEAR[1] + .008, TEAR[0] - .008)
            root = filling.on_top(tear_x(y) + s * tear_half(y), y, .0024)
            end = root + Vector((-s * rng.uniform(.001, .005), rng.uniform(-.003, .003), rng.uniform(.0, .002)))
            kit.tube("RawCloth", [root, root.lerp(end, .5) + Vector((0, 0, .0008)), end], [.0003, .00025, .00015], 4)
    tear = kit.finish("Tear", materials)
    flat_uv(tear, [v.co.copy() for v in tear.data.vertices])
    filling.add_shapes(tear, closes)

    # Arroz que aparece no rasgo; sobe de dentro no fim.
    kit = Kit(4)
    for _ in range(230):
        y = rng.uniform(TEAR[1] + .006, TEAR[0] - .006)
        half = max(0, tear_half(y) - .0016)
        across = rng.uniform(-1, 1)
        grain(kit, filling.on_top(tear_x(y) + across * half, y, .0008 + .0016 * (1 - across * across)), rng)
    bed = kit.finish("Bed", materials)
    filling.add_shapes(bed, closes | {"Sunk": lambda p: Vector((0, 0, -.009))})

    # Rosto, cabelo e emendas: o mesmo boneco, um olho de botão e um que caiu.
    kit = Kit(6)
    eye = filling.on_top(.016, .140, .0004)
    kit.lathe("BlackPlastic", eye, [(.0088, 0), (.0092, .0012), (.0080, .0024), (.0060, .0018), (.0010, .0018)], "Z", 24)
    for turn in (.785, -.785):
        way = Vector((math.cos(turn), math.sin(turn), 0)) * .0028
        kit.tube("Thread", [eye - way + Vector((0, 0, .0018)), eye + Vector((0, 0, .0030)), eye + way + Vector((0, 0, .0018))], .0005, 5)
        way = Vector((math.cos(turn), math.sin(turn), 0)) * .0062
        kit.tube("Dark", [filling.on_top(-.015 + way.x * t, .140 + way.y * t, .0004 + .0006 * (1 - abs(t))) for t in (-1, -.4, .4, 1)], .0006, 5)
    for i in range(46):
        x = -.036 + i * .0016 + rng.uniform(-.001, .001)
        if .004 < x < .028 and i % 5:
            continue
        end = rng.uniform(.035, .105) if abs(x) > .02 else rng.uniform(.10, .150)
        bend = rng.uniform(-.008, .008)
        points = []
        for k in range(7):
            t = k / 6
            y = .176 + (end - .176) * t
            spread = min(1, .35 + t * 1.6)
            points.append(filling.on_top(max(-.036, min(.036, x * spread + bend * t)), min(y, .180), .0010 + .0016 * (i % 3)))
        kit.tube("Dark", points, [.0011, .0019, .0021, .0019, .0016, .0011, .0004], 5)
    for i in range(12):  # emendas dos ombros e das pernas
        for x, y in ((-.034, .078 - i * .0032), (.034, .078 - i * .0032), (-.044 + i * .0036, -.088), (.006 + i * .0036, -.088)):
            top = filling.on_top(x, y)
            if top.z > .012:
                kit.tube("Dark", [filling.on_top(x - .0022, y - .0012, .0002), filling.on_top(x, y, .0009), filling.on_top(x + .0022, y + .0012, .0002)], .0005, 4)
    face = kit.finish("Face", materials)
    filling.add_shapes(face)

    # Cada ponto atravessa o rasgo, alternando o lado. In e Out: onde a linha entra
    # no pano e de onde ela sai para o ponto seguinte.
    pieces = [filling.skin, tear, bed, face]
    for n in range(1, STITCHES + 1):
        side = 1 if n % 2 else -1
        y = stitch_y(n)
        start = Vector((tear_x(y) - side * .0165, y + .0028))
        end = Vector((tear_x(y) + side * .0165, y - .0028))
        points = []
        for i in range(9):
            t = i / 8
            spot = start.lerp(end, t)
            points.append(filling.on_top(spot.x, spot.y, .0038 * math.sin(math.pi * t) ** .6 - .0004))
        kit = Kit(n)
        kit.tube("Thread", points, .0010, 7)
        pieces.append(kit.finish(f"Stitch{n}", materials))
        pieces += [marker(f"In{n}", points[0]), marker(f"Out{n}", points[-1])]
    pieces.append(marker("NailRest", filling.on_top(tear_x(-.026), -.026, .0062)))
    return pieces


def empty_doll(materials):
    """O mesmo boneco antes do arroz e da linha, para a mesa de costura da casa."""
    pieces = [p for p in ritual_doll(materials) if p.type == "MESH" and p.name.split(".")[0] in ("Doll", "Tear", "Face")]
    for piece in pieces:
        piece.shape_key_clear()
        for i, material in enumerate(piece.data.materials):
            if material.name == "RawCloth":
                piece.data.materials[i] = materials["Cloth"]
    return pieces


def grain(kit, spot, rng):
    a, tilt = rng.uniform(0, math.pi), rng.uniform(-.5, .5)
    along = Vector((math.cos(a), math.sin(a), tilt)) * .0029
    kit.tube("Rice", [spot - along, spot - along * .6, spot + along * .6, spot + along], [.0004, .0011, .0011, .0004], 5)


# --- Unha, lenço, tesoura ----------------------------------------------------------

def crescent(kit, material, width, depth, center=(0, 0, 0), turn=0.0):
    """Unha cortada: meia-lua curva, com a ponta para +Y."""
    count = 18
    place = Matrix.Translation(center) @ Matrix.Rotation(turn, 4, "Z")
    loops = []
    for i in range(count + 1):
        u = -1 + 2 * i / count
        x = u * width / 2
        outer = depth * 1.5 * math.sqrt(max(0, 1 - u * u * .98))
        inner = outer - depth * (1 - u * u) ** .7 - .00012
        dome = .0016 * (1 - u * u)
        loops.append([place @ Vector(p) for p in ((x, inner, dome), (x, outer, dome - .0003), (x, outer, dome - .0008), (x, inner, dome - .0006))])
    kit.loft(material, loops, smooth=False)


def ritual_nail(materials):
    kit = Kit(1)
    crescent(kit, "OldNail", .0098, .0025)
    return [kit.finish("Nail", materials)]


def ritual_kerchief(materials):
    """Lenço de 17 cm com as pontas dobradas para o meio. Cada Flap gira em X, na
    dobra; aberto é rotação zero. Curl arqueia a aba no meio do caminho."""
    side = .17
    half = side / math.sqrt(8)  # meio lado do quadrado do meio, e altura das abas
    pieces = []

    def wave(x, y):
        return .0011 * noise.noise(Vector((x * 34, y * 34, 1))) + .0006 * noise.noise(Vector((x * 90, y * 90, 4)))

    kit = Kit(1)
    cloth(kit, "Linen", lambda u, v: Vector(((u * 2 - 1) * half, (v * 2 - 1) * half, .0016 + wave((u * 2 - 1) * half, (v * 2 - 1) * half))), 18, 18, .0009)
    pieces.append(kit.finish("Middle", materials))
    for n in range(4):
        spin = Matrix.Rotation(n * math.pi / 2, 4, "Z")

        def place(u, v, n=n, spin=spin):
            # Triângulo: v vai da dobra à ponta.
            v = min(v, .985)
            x, y = (u * 2 - 1) * half * (1 - v), v * half
            real = spin @ Vector((x, y + half, 0))
            return Vector((x, y, .0004 + wave(real.x, real.y) * ease(v * 5)))
        kit = Kit(n)
        cloth(kit, "Linen", place, 16, 14, .0009)
        for s in (-1, 1):  # barra
            kit.tube("FadedRed", [place(.5 + s * .5, v / 12) + Vector((-s * .0045, -.002, .0005)) for v in range(0, 12)], .0006, 4)
        if n == 0:  # florzinha bordada na ponta
            for k in range(5):
                a = k * TAU / 5
                c = Vector((math.cos(a) * .0042, .040 + math.sin(a) * .0042, .0012))
                kit.lathe("Thread", c, [(.0024, 0), (.0022, .0006), (.0006, .0009)], "Z", 10)
            kit.lathe("Gold", (0, .040, .0014), [(.0016, 0), (.0014, .0008), (.0003, .0010)], "Z", 10)
        flap = kit.finish(f"Flap{n + 1}", materials)
        flap.shape_key_add(name="Basis", from_mix=False)
        curl = flap.shape_key_add(name="Curl", from_mix=False)
        for i, v in enumerate(flap.data.vertices):
            t = v.co.y / half
            curl.data[i].co = v.co + Vector((0, -.010 * t * t, .017 * math.sin(t * 2.4)))
        flap.matrix_world = spin @ Matrix.Translation((0, half, .0016 + n * .0004))
        pieces.append(flap)
    return pieces


def ritual_scissors(materials):
    """Duas metades que giram em Z no parafuso, na origem. Fechada é rotação zero."""
    pieces = []
    for n, s in (("Left", -1), ("Right", 1)):
        kit = Kit(2)
        z = .0052 + s * .0011
        blade = []
        for i in range(13):
            t = i / 12
            y = -.012 + t * .080
            width = .0085 * (1 - ease((t - .35) / .65) * .93)
            back, edge = s * width, -s * .0012 * (1 - t)
            blade.append([Vector(p) for p in ((edge, y, z - .0003), (back, y, z - .0010), (back, y, z + .0010), (edge, y, z + .0003))])
        kit.loft("Blade", blade, smooth=False)
        shank = [(s * .003, -.006, z), (-s * .004, -.022, z), (-s * .010, -.036, .0055), (-s * .013, -.046, .0055)]
        kit.tube("Lacquer", shank, [.0048, .0042, .0038, .0036], 10)
        kit.tube("Lacquer", [(-s * (.0190 + .0125 * math.cos(k * TAU / 28)), -.062 - .0185 * math.sin(k * TAU / 28), .0052) for k in range(28)], .0034, 10, True)
        if s > 0:
            kit.lathe("Gold", (0, 0, .0070), [(.0034, 0), (.0034, .0008), (.0024, .0015), (.0003, .0016)], "Z", 18)
        pieces.append(kit.finish(n, materials))
    return pieces


def ritual_sack(materials):
    """Saco de arroz desamarrado. Origem no fundo, boca para +Z."""
    def ring(r, z, waves, squash=.82):
        return [Vector((math.cos(k * TAU / 40) * r * (1 + waves * math.sin(k * TAU / 40 * 7 + z * 20)), math.sin(k * TAU / 40) * r * squash * (1 + waves * math.sin(k * TAU / 40 * 7 + z * 20)), z + waves * .04 * math.sin(k * TAU / 40 * 3))) for k in range(40)]
    kit = Kit(7)
    rng = random.Random(2)
    kit.loft("Cloth", [ring(.040, .002, 0), ring(.056, .010, .01), ring(.060, .045, .02), ring(.055, .085, .03), ring(.043, .112, .06), ring(.034, .128, .08), ring(.036, .142, .08), ring(.041, .150, .08), ring(.039, .151, .08), ring(.033, .140, .08), ring(.030, .128, .08), ring(.028, .118, .08)], True, True)
    kit.loft("Rice", [ring(.030, .119, .06), ring(.031, .126, .06), ring(.018, .130, .03), ring(.004, .131, 0)], True, True)
    for _ in range(170):
        a, r = rng.uniform(0, TAU), .029 * math.sqrt(rng.random())
        grain(kit, Vector((math.cos(a) * r, math.sin(a) * r * .82, .1315 - r * .13)), rng)
    return [kit.finish("Sack", materials)]


def ritual_box(materials):
    """Caixa de costura: alfineteira, botões e um dedal."""
    kit = Kit(9)
    w, d, h, t = .15, .10, .034, .006
    kit.box("PaleWood", (0, 0, t / 2), (w, d, t), .001)
    for s in (-1, 1):
        kit.box("PaleWood", (s * (w - t) / 2, 0, h / 2), (t, d, h), .0012)
        kit.box("PaleWood", (0, s * (d - t) / 2, h / 2), (w - t * 2, t, h), .0012)
    kit.box("PaleWood", (.012, 0, h / 2 - .002), (.004, d - t * 2, h - .006), .001)
    pad(kit, "Wine", (-.034, .004, t), (.066, .066, .034), .030)
    for i in range(9):
        a, r = kit.rng.uniform(0, TAU), kit.rng.uniform(.004, .020)
        foot = Vector((-.034 + math.cos(a) * r, .004 + math.sin(a) * r, .034))
        top = foot + Vector((math.cos(a) * .006, math.sin(a) * .006, kit.rng.uniform(.010, .018)))
        kit.tube("Blade", [foot, top], .0004, 5)
        kit.lathe(("Enamel", "Thread", "BookBlue")[i % 3], top, [(.0004, -.0016), (.0017, -.0006), (.0017, .0006), (.0004, .0016)], "Z", 10)
    for i in range(7):
        c = Vector((kit.rng.uniform(.026, .058), kit.rng.uniform(-.032, .034), t + .0008 * i))
        r = kit.rng.uniform(.0055, .008)
        kit.lathe(("BlackPlastic", "Enamel", "BookBrown")[i % 3], c, [(r, 0), (r, .0014), (r * .8, .0022), (r * .7, .0015), (.0004, .0015)], "Z", 18)
    kit.lathe("Zinc", (.044, .012, .010), [(.0085, 0), (.0088, .001), (.0070, .016), (.0045, .019), (.0004, .0195)], "Z", 18)
    return [kit.finish("Box", materials)]


# --- Mãos ----------------------------------------------------------------------------

class Digit:
    """Um dedo: points vai do nó à ponta, em (x, y, z, raio); up é o rumo das costas da
    ponta, onde fica a unha. width é a largura da unha."""

    def __init__(self, points, up, width):
        spots = [Vector(p[:3]) for p in points]
        self.points, self.width = points, width
        self.tip, self.r = spots[-1], points[-1][3]
        self.way = (spots[-1] - spots[-2]).normalized()
        up = Vector(up)
        self.up = (up - self.way * up.dot(self.way)).normalized()
        self.side = self.way.cross(self.up)
        self.spread = math.asin(min(.9, width / 2 / (self.r * 1.08)))
        self.joints = []
        for i in range(1, len(spots) - 1):
            before, after = (spots[i] - spots[i - 1]).normalized(), (spots[i + 1] - spots[i]).normalized()
            along = (before + after).normalized()
            # O dedo dobra para a palma: as costas ficam do outro lado da dobra.
            back = before - after
            back = back.normalized() if back.length > .25 else self.up
            self.joints.append((spots[i], along, (back - along * back.dot(along)).normalized(), points[i][3]))

    def flesh(self, bm, step=.0012, soft=.8, bone=.34):
        """Carne em curva contínua, sem gomos: mais fina entre as juntas, com a polpa.
        soft é quanto a junta arredonda; bone, quanto o nó salta."""
        dots = [Vector(p) for p in self.points]
        dots = [dots[0] * 2 - dots[1], *dots, dots[-1] * 2 - dots[-2]]
        last = len(self.points) - 2
        for i in range(last + 1):
            a, b, c, d = dots[i:i + 4]
            count = max(2, int((c - b).to_3d().length / step))
            for k in range(count + 1):
                t = k / count
                leave, arrive = (c - a) * soft / 2, (d - b) * soft / 2
                spot = b * (2 * t ** 3 - 3 * t * t + 1) + leave * (t ** 3 - 2 * t * t + t) + c * (3 * t * t - 2 * t ** 3) + arrive * (t ** 3 - t * t)
                r = (b.w + (c.w - b.w) * t) * (1 - (.055 if i < last else .02) * math.sin(math.pi * t) ** 2)
                blob(bm, spot[:3], (r, r, r))
        for joint, _, back, r in self.joints:  # o osso do nó
            blob(bm, joint + back * r * bone, (r * .74,) * 3)
        r = self.r
        for forth, high, size in ((-.55, -.16, .97), (-.05, -.13, .95), (.22, .07, .84), (.30, -.04, .80)):
            size *= r
            blob(bm, self.tip + self.way * forth * r + self.up * high * r, (size, size, size))

    # A unha se mede em u (-1 a 1, de um lado ao outro) e s (metros, a partir da ponta do osso).
    def root(self, u):
        return self.r * -.92 + self.width * .34 * (1 - math.sqrt(max(0, 1 - min(1, abs(u)) ** 2.1)))

    def edge(self, u, free):
        return self.r * 1.10 + free - self.width * .17 * u * u

    def ray(self, u, s):
        a = u * self.spread
        out = self.up * math.cos(a) + self.side * math.sin(a)
        return self.tip - self.up * self.r * .2 + self.way * s, out

    def beside(self, p):
        """Metros até o contorno da unha: negativo debaixo dela, grande longe dela."""
        offset = p - self.tip
        high, across, s = offset.dot(self.up) + self.r * .2, offset.dot(self.side), offset.dot(self.way)
        if high <= 0 or offset.length > self.r * 3:
            return 1.0
        u = math.atan2(across, high) / self.spread
        return max((abs(u) - 1) * self.width / 2, self.root(u) - s, s - self.r * .9)


def detail(obj, digits):
    """Assenta a pele em volta das unhas e guarda, para shaders/skin.gdshader, onde ficam
    os vincos das juntas (UV: milímetros ao longo do dedo, força) e as cutículas (UV2)."""
    mesh = obj.data
    normals = [v.normal.copy() for v in mesh.vertices]
    crease, cuticle = [], []
    for v, normal in zip(mesh.vertices, normals):
        p, best, near = v.co.copy(), (0, 0), 1.0
        for digit in digits:
            near = min(near, digit.beside(p))
            for joint, along, back, r in digit.joints:
                offset = p - joint
                reach = offset.dot(along)
                if abs(reach) > .009 or offset.length > r * 1.9:
                    continue
                weight = max(0, min(1, normal.dot(back) * 1.6 - .25)) * (1 - abs(reach) / .009)
                if weight > best[1]:
                    best = (reach * 1000, weight)
        crease.append(best)
        cuticle.append(max(0, 1 - abs(near) / .003))
        if near < .0016:
            v.co += normal * .00022 * (1 - max(0, near) / .0016)
    lines, folds = mesh.uv_layers.new(name="Crease"), mesh.uv_layers.new(name="Cuticle")
    for loop in mesh.loops:
        reach, weight = crease[loop.vertex_index]
        lines.data[loop.index].uv = (reach, 1 - weight)  # o glTF vira o V
        folds.data[loop.index].uv = (cuticle[loop.vertex_index], 1)
    mesh.update()


def skin(obj, digits, materials):
    """Pele: cor mais quente nos nós e nas pontas, e o que o shader precisa saber."""
    paint = obj.data.color_attributes.new("Tint", "FLOAT_COLOR", "POINT")
    for v in obj.data.vertices:
        p = v.co.copy()
        warm = .16 + .15 * noise.noise(p * 40)
        for digit in digits:
            for joint, _, back, r in digit.joints:
                warm += .42 * max(0, 1 - (p - joint - back * r * .7).length / .012)
            warm += .34 * max(0, 1 - (p - digit.tip).length / (digit.r * 2.3))
        warm = max(0, min(1, warm))
        pale, red = Vector((.52, .33, .235)), Vector((.50, .215, .150))
        paint.data[v.index].color = (*pale.lerp(red, warm), 1)
    obj.data.color_attributes.active_color = paint
    obj.data.materials.append(materials["Skin"])
    detail(obj, digits)


def nails(name, flesh, digits, materials, free=.0011, shade=1.0, fine=1, lift=0.0, origin=None):
    """Unhas assentadas na pele de [flesh]: a placa segue o dedo e as bordas entram na
    carne, na raiz e dos lados. free é quanto passam da ponta (um número, ou um por dedo);
    origin troca a origem da malha."""
    tree = BVHTree.FromPolygons([v.co for v in flesh.data.vertices], [p.vertices for p in flesh.data.polygons])
    columns, rows = 8 * fine, 11 * fine
    bm = bmesh.new()
    tint = bm.verts.layers.float_color.new("Tint")
    lunula, bed, ivory = Vector((.90, .74, .71)), Vector((.84, .60, .56)), Vector((.95, .88, .84))
    for index, digit in enumerate(digits):
        longer = free[index] if isinstance(free, (tuple, list)) else free
        r = digit.r

        def skin_at(u, s):
            base, out = digit.ray(u, s)
            hit = tree.ray_cast(base + out * r * 2.5, -out, r * 2.5)[0]
            return (hit - base).length if hit else r * 1.1
        us = [-1 + 2 * i / columns for i in range(columns + 1)]
        ts = [j / rows for j in range(rows + 1)]
        # Da raiz até onde a carne ainda é reta; dali em diante a placa segue sozinha.
        stop = r * .30
        high = []
        for u in us:
            line = []
            for t in ts:
                s = digit.root(u) + (digit.edge(u, longer) - digit.root(u)) * t
                line.append((s, skin_at(u, min(s, stop))))
            high.append(line)
        for _ in range(3 * fine):  # alisa as facetas da pele
            flat = [[h for _, h in line] for line in high]
            for i in range(len(us)):
                for j in range(len(ts)):
                    around = [flat[max(0, i - 1)][j], flat[min(columns, i + 1)][j], flat[i][max(0, j - 1)], flat[i][min(rows, j + 1)]]
                    high[i][j] = (high[i][j][0], (flat[i][j] + sum(around) / 4) / 2)
        grid = []
        for u, line in zip(us, high):
            made = []
            for t, (s, h) in zip(ts, line):
                past = max(0, s - stop)
                h -= past * .10 + past * past * 9
                rim = min((1 - abs(u)) * digit.width / 2 + max(0, s - r * .62) * 1.2, (s - digit.root(u)) * .8)
                h += -.00034 + .00056 * ease(rim / .0016) + lift
                base, out = digit.ray(u, s)
                vert = bm.verts.new(base + out * h)
                moon = 1 - ease((s - digit.root(u * .6) - .0030 * r / .0072) / .0012)
                tip = ease((s - r * .98 + digit.width * .10 * u * u) / .0005)
                color = bed.lerp(lunula, moon * .45 * (1 - abs(u))).lerp(ivory, tip)
                vert[tint] = (*(color * shade), 1)
                made.append(vert)
            grid.append(made)
        # A espessura só aparece na ponta: a placa vira para baixo e volta.
        rims = []
        for u, made in zip(us, grid):
            _, out = digit.ray(u, 0)
            low = bm.verts.new(made[-1].co - out * .00042 - digit.way * .00005)
            back = bm.verts.new(made[-1].co - out * .00050 - digit.way * (longer + r * .35))
            for vert in (low, back):
                vert[tint] = (*(ivory * shade * .8), 1)
            rims.append([made[-1], low, back])
        made = []
        for strip in (grid, rims):
            for a, b in zip(strip, strip[1:]):
                for j in range(len(a) - 1):
                    face = bm.faces.new((a[j], b[j], b[j + 1], a[j + 1]))
                    face.smooth = True
                    face.normal_update()
                    made.append(face)
        if sum(face.normal.dot(digit.up) for face in made) < 0:
            for face in made:
                face.normal_flip()
    if origin:
        bmesh.ops.transform(bm, matrix=origin.inverted(), verts=bm.verts)
    mesh = bpy.data.meshes.new(name)
    for layer in ("Crease", "Cuticle"):
        uv = bm.loops.layers.uv.new(layer)
        for face in bm.faces:
            for loop in face.loops:
                loop[uv].uv = (0, 1)
    bm.to_mesh(mesh)
    bm.free()
    mesh.color_attributes.active_color = mesh.color_attributes["Tint"]
    mesh.materials.append(materials["Fingernail"])
    return link(name, mesh)


def sleeve(kit, start, end, radii):
    """Punho e manga, do pulso para trás."""
    points = [Vector(start).lerp(Vector(end), t) for t in (0, .04, .10, .3, .6, 1)]
    kit.tube("Indigo", points, [radii[0] * .96, radii[0] * 1.05, radii[0] * 1.03, radii[0] * 1.08, radii[1], radii[1] * 1.05], 22)
    along = (Vector(end) - Vector(start)).normalized()
    side = along.orthogonal().normalized()
    up = along.cross(side)
    middle = Vector(start).lerp(Vector(end), .10)
    kit.tube("Indigo", [middle + (side * math.cos(k * TAU / 22) + up * math.sin(k * TAU / 22)) * radii[0] * 1.05 for k in range(22)], .0014, 5, True)


NAIL_WIDTHS = (.0108, .0112, .0106, .0090, .0134)


def ritual_hand_flat(materials):
    """Mão esquerda pousada na mesa, dedos para +Y. A ponta do indicador fica na
    origem; NailTip é a unha do indicador antes do corte."""
    bm = bmesh.new()
    fingers = [
        [(.030, .088, .027, .0108), (.036, .121, .031, .0092), (.040, .146, .021, .0083), (.042, .166, .0100, .0072)],
        [(.009, .094, .029, .0110), (.009, .133, .033, .0095), (.009, .161, .021, .0085), (.009, .181, .0100, .0073)],
        [(-.012, .090, .028, .0105), (-.016, .126, .031, .0090), (-.018, .152, .020, .0081), (-.019, .171, .0098, .0070)],
        [(-.031, .079, .024, .0095), (-.040, .106, .026, .0080), (-.045, .125, .017, .0071), (-.048, .140, .0088, .0062)],
        [(.026, .028, .024, .0150), (.052, .056, .020, .0125), (.065, .083, .015, .0105), (.071, .103, .0110, .0088)],
    ]
    digits = [Digit(points, (0, 0, 1), width) for points, width in zip(fingers, NAIL_WIDTHS)]
    for digit in digits:
        digit.flesh(bm)
    for (x, y, z, r), root in zip([f[0] for f in fingers[:4]], (.012, .004, -.006, -.014)):
        chain(bm, [(root, .004, .026, .0165), (x * .9, y * .55, .0255, .0155), (x, y, z - .002, r + .001)], .003)
    blob(bm, (.020, .032, .020), (.020, .030, .016))
    blob(bm, (-.018, .036, .018), (.018, .034, .015))
    for (x, y, z, r), root in zip([f[0] for f in fingers[:4]], (.010, .004, -.004, -.012)):  # tendões
        chain(bm, [(root, .010, .0415, .0022), (x, y - .004, z + r - .0022, .0026)], .003)
    chain(bm, [(0, .004, .025, .023), (-.004, -.030, .027, .022), (-.010, -.10, .032, .027)], .004)
    hand = melt("Hand", bm, .0011, 4, 20000)
    skin(hand, digits, materials)
    plates = nails("Nails", hand, digits, materials, (-.0004, .0012, .0012, .0011, .0013), fine=2)
    # A unha inteira, um fio de cabelo acima da já cortada: não há emenda antes do
    # corte, e escondê-la mostra a curta. A origem é a linha do corte.
    index = digits[0]
    line, out = index.ray(0, index.r * 1.10)
    place = Matrix.Translation(line + out * index.r * 1.12) @ Matrix((index.side, index.way, index.up)).transposed().to_4x4()
    tip = nails("NailTip", hand, digits[:1], materials, .0022, fine=2, lift=.00007, origin=place)
    kit = Kit(2)
    sleeve(kit, (-.006, -.044, .029), (-.030, -.30, .040), (.031, .042))
    cuff = kit.finish("Sleeve", materials)
    shift = Matrix.Translation((-.042, -.170, 0))
    for obj in (hand, plates, cuff):
        obj.data.transform(shift)
    tip.matrix_world = shift @ place
    return [hand, plates, cuff, tip]


def ritual_hand_needle(materials):
    """Mão direita segurando a agulha, vinda de baixo à direita. A origem é a ponta
    da agulha; Eye é o buraco por onde passa a linha."""
    bm = bmesh.new()
    pinch = Vector((0, 0, .036))
    # Dedos descem da mão, que fica acima e à direita da agulha.
    index = [(.050, -.020, .083, .0108), (.030, .004, .088, .0094), (.012, .008, .066, .0083), (.0060, .0045, .043, .0070)]
    thumb = [(.052, -.052, .058, .0140), (.036, -.040, .052, .0118), (.018, -.022, .048, .0102), (.0055, -.0075, .039, .0084)]
    middle = [(.062, -.012, .074, .0108), (.040, .019, .074, .0094), (.024, .019, .052, .0083), (.018, .010, .036, .0072)]
    ring = [(.073, -.008, .062, .0102), (.055, .022, .058, .0090), (.040, .018, .038, .0081), (.034, .004, .028, .0070)]
    small = [(.081, -.010, .049, .0092), (.068, .015, .042, .0080), (.055, .010, .027, .0071), (.050, -.002, .021, .0062)]
    fingers = [index, middle, ring, small, thumb]
    digits = [Digit(points, away, width) for points, away, width in zip(fingers, ((.2, .75, .6), (.1, .9, .4), (.2, .9, .4), (.2, .9, .4), (-.25, -.75, .6)), (.0106, .0110, .0106, .0092, .0126))]
    for digit in digits:
        digit.flesh(bm)
    wrist = (.108, -.088, .052)
    for x, y, z, r in [f[0] for f in fingers[:4]]:
        chain(bm, [(*wrist, .0185), (x * .5 + wrist[0] * .5 - .004, y * .5 + wrist[1] * .5, z * .55 + wrist[2] * .45, .0165), (x, y, z, r + .001)], .003)
    chain(bm, [(*wrist, .018), (.076, -.070, .054, .0170), thumb[0]], .003)
    chain(bm, [(*wrist, .0205), (.126, -.118, .050, .0215), (.17, -.19, .046, .026)], .004)
    hand = melt("Hand", bm, .0011, 4, 20000)
    skin(hand, digits, materials)
    plates = nails("Nails", hand, digits, materials, .0009, fine=2)
    kit = Kit(1)
    sleeve(kit, (.128, -.122, .050), (.27, -.36, .055), (.030, .042))
    cuff = kit.finish("Sleeve", materials)
    kit = Kit(2)
    top = Vector((.0012, -.0012, .050))
    kit.tube("Blade", [(0, 0, 0), pinch * .22, pinch * .8, top - Vector((0, 0, .003)), top], [.0001, .0005, .0006, .0008, .0004], 8)
    needle = kit.finish("Needle", materials)
    return [hand, plates, cuff, needle, marker("Eye", top - Vector((0, 0, .002)))]


# --- Exportação ------------------------------------------------------------------------

def tint_skin(materials):
    """A cor da pele e a da unha vêm pintadas nos vértices."""
    for name in ("Skin", "Fingernail"):
        tint(materials[name])


def tint(material):
    nodes = material.node_tree
    paint = nodes.nodes.new("ShaderNodeVertexColor")
    paint.layer_name = "Tint"
    nodes.links.new(paint.outputs["Color"], nodes.nodes["Principled BSDF"].inputs["Base Color"])


def photograph(name, pieces, folder):
    scene = bpy.context.scene
    if scene.camera is None:
        scene.render.engine = "CYCLES"
        scene.cycles.samples, scene.cycles.use_denoising = 24, True
        scene.render.resolution_x, scene.render.resolution_y = 900, 700
        scene.world = bpy.data.worlds.new("Dark")
        scene.world.color = (.03, .03, .034)
        for position, energy in (((-.5, .3, .8), 6), ((.7, -.6, .5), 2)):
            data = bpy.data.lights.new("Lamp", "AREA")
            data.energy, data.size = energy, .15
            lamp = link("Lamp", data)
            lamp.location = position
            lamp.rotation_euler = (-Vector(position)).to_track_quat("-Z", "Y").to_euler()
        scene.camera = link("Camera", bpy.data.cameras.new("Camera"))
    for obj in bpy.data.objects:
        obj.hide_render = obj.type == "MESH" and obj not in pieces
    corners = [obj.matrix_world @ Vector(c) for obj in pieces if obj.type == "MESH" and obj.name not in ("Sleeve",) for c in obj.bound_box]
    low, high = (Vector(f(c[k] for c in corners) for k in range(3)) for f in (min, max))
    middle, size = (low + high) / 2, min((high - low).length, .30)
    scene.camera.location = middle + Vector((-.15, -.75, .95)) * size * 1.7
    scene.camera.rotation_euler = (middle - scene.camera.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera.data.lens, scene.camera.data.clip_start = 45, .005
    fills = (0, 1) if name == "ritual_doll" else (0,)
    for fill in fills:
        for obj in pieces:
            if obj.type == "MESH" and obj.data.shape_keys and "Belly" in obj.data.shape_keys.key_blocks:
                for key in ("Limbs", "Belly"):
                    obj.data.shape_keys.key_blocks[key].value = fill
        scene.render.filepath = str(Path(folder) / f"{name}{fill or ''}.png")
        bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials = make_materials()
    tint_skin(materials)
    only = ARGS[1:]
    for build in (ritual_doll, empty_doll, ritual_nail, ritual_kerchief, ritual_scissors, ritual_sack, ritual_box, ritual_hand_flat, ritual_hand_needle):
        name = build.__name__
        if only and name not in only:
            continue
        pieces = build(materials)
        bpy.context.view_layer.update()
        bpy.ops.object.select_all(action="DESELECT")
        for piece in pieces:
            piece.select_set(True)
        bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_animations=False, export_morph_normal=True)
        print("TRI", name, sum(len(p.data.polygons) for p in pieces if p.type == "MESH"))
        if ARGS:
            photograph(name, pieces, ARGS[0])
        # Nomes livres para o próximo arquivo: Hand e Nails se repetem.
        for piece in pieces:
            piece.name = f"{name}_{piece.name}"


main()
