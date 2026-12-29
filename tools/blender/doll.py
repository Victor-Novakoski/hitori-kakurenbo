"""Modela o boneco de pano e exporta assets/doll/doll.glb.

Uso: blender --background --factory-startup --python tools/blender/doll.py -- [pasta de fotos]

No Blender a frente é -Y e o alto é +Z; o glTF vira isso em +Z e +Y no Godot.
Head, ArmLeft e ArmRight têm a origem no pivô que scripts/doll.gd gira.
Tudo é gerado aqui: nenhuma imagem ou modelo de terceiros.
"""
import math
import random
import sys
import tempfile
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "doll" / "doll.glb"
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PIVOTS = {"Body": (0, 0, 0), "ArmLeft": (-.1, 0, .71), "ArmRight": (.1, 0, .71), "Head": (0, 0, .76)}
TRIANGLES = {"Body": 5000, "ArmLeft": 2200, "ArmRight": 2200, "Head": 2200}
TEXTURE_SIZE = 2048
VOXEL = .0026
EYE = Vector((.027, 0, .862))
SCAR = [(.012, .60), (.004, .56), (-.007, .52), (.003, .48), (-.004, .44), (.006, .405)]

random.seed(7)


# --- Formas ------------------------------------------------------------------

def chain(bm, points, step=.006):
    """Enchimento: esferas ao longo de um caminho de (x, y, z, raio)."""
    for a, b in zip(points, points[1:]):
        count = max(1, int((Vector(b[:3]) - Vector(a[:3])).length / step))
        for i in range(count + 1):
            t = i / count
            blob(bm, [a[k] + (b[k] - a[k]) * t for k in range(3)], [a[3] + (b[3] - a[3]) * t] * 3)


def blob(bm, center, radii):
    made = bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)["verts"]
    for v in made:
        v.co = Vector((v.co.x * radii[0] + center[0], v.co.y * radii[1] + center[1], v.co.z * radii[2] + center[2]))


def shape_body(bm):
    # Barriga pesada de arroz, peito murcho, ombros caídos.
    blob(bm, (.006, -.026, .462), (.086, .078, .092))
    blob(bm, (-.003, -.002, .56), (.07, .054, .11))
    blob(bm, (0, .004, .66), (.076, .044, .07))
    chain(bm, [(-.082, 0, .698, .026), (.082, 0, .706, .026)])
    chain(bm, [(0, .004, .70, .036), (0, .004, .765, .027)])
    chain(bm, [(-.05, 0, .41, .036), (-.058, -.006, .235, .025), (-.052, .002, .215, .021), (-.05, .008, .06, .021), (-.05, .004, .026, .022), (-.04, -.04, .02, .017)])
    chain(bm, [(.052, 0, .41, .036), (.04, -.012, .24, .025), (.042, 0, .22, .021), (.066, .008, .06, .021), (.068, .004, .026, .022), (.092, -.03, .02, .017)])


def shape_arm(bm, side):
    # Compridos demais: as mãos passam dos joelhos.
    wrist = Vector((side * .165, -.012, .245))
    chain(bm, [(side * .084, 0, .704, .025), (side * .118, .002, .60, .022), (side * .134, .006, .475, .0175), (side * .14, .002, .455, .019), (side * .16, -.008, .28, .0165), (*wrist, .012)])
    chain(bm, [(*wrist, .015), (side * .168, -.016, .205, .018), (side * .169, -.02, .185, .0175)], .004)
    for i, length in enumerate([.082, .106, .098, .07]):
        y = -.041 + i * .0145
        chain(bm, [(side * .169, y, .19, .0075), (side * (.173 + .004 * (i % 2)), y - .003 + .002 * i, .19 - length * .55, .0066), (side * .165, y - .008 + .004 * i, .19 - length, .0052)], .003)


def shape_head(bm):
    # Saco comprido, mais cheio embaixo, sem queixo nem boca.
    blob(bm, (.003, 0, .872), (.076, .074, .088))
    blob(bm, (-.003, -.004, .835), (.071, .07, .07))
    chain(bm, [(0, .002, .81, .042), (0, .003, .75, .024)])


def ridge(p, freq, offset):
    return 1 - abs(noise.noise(Vector((p.x * freq[0], p.y * freq[1], p.z * freq[2])) + Vector(offset)))


def wrinkle(name, p):
    """Quanto o pano sobe ou desce em cada ponto, em metros."""
    height = noise.noise(p * 14 + Vector((3, 1, 9))) * .0055
    height += noise.noise(p * 38) * .0016
    height += (ridge(p, (26, 26, 11), (5, 2, 0)) ** 6) * .0026
    height -= (ridge(p, (13, 13, 40), (1, 7, 3)) ** 10) * .003
    angle = math.atan2(p.y, p.x - PIVOTS[name][0] if name != "Head" else p.x)
    pleats = math.sin(angle * 15 + noise.noise(p * 20) * 2.5)
    if name in ("Body", "Head"):
        height += pleats * .0034 * math.exp(-((p.z - .765) / .035) ** 2)
    if name == "Body":
        reach = abs(p.x - scar_x(p.z)) if .39 < p.z < .615 and p.y < 0 else 1
        height -= .006 * math.exp(-(reach / .005) ** 2)
        height += .0035 * math.exp(-((reach - .013) / .008) ** 2)
        pucker = math.sin(p.z * 300 + noise.noise(p * 25) * 2)
        height += pucker * .0016 * math.exp(-((reach - .02) / .018) ** 2)
    if name == "Head" and p.y < 0:
        for side in (1, -1):
            away = math.hypot(p.x - side * EYE.x, p.z - EYE.z)
            height -= .007 * math.exp(-(away / .02) ** 2)
    return height


def scar_x(z):
    for (x0, z0), (x1, z1) in zip(SCAR, SCAR[1:]):
        if z1 <= z <= z0:
            return x1 + (x0 - x1) * (z - z1) / (z0 - z1)
    return SCAR[0][0] if z > SCAR[0][1] else SCAR[-1][0]


def dirt(name, p):
    """Sujeira de 0 a 1 e mancha avermelhada de 0 a 1."""
    grime = .5 + .55 * noise.fractal(p * 7 + Vector((2, 8, 1)), .6, 2.1, 5)
    blotch = noise.fractal(p * 4.2 + Vector((9, 4, 6)), .5, 2.0, 4)
    grime += .55 * max(0, min(1, (blotch - .12) * 9)) * .7
    grime += .55 * math.exp(-((blotch - .12) / .02) ** 2) * .5  # contorno de água seca
    grime += .55 * max(0, 1 - p.z / .2) if name == "Body" else 0
    grime += .75 * max(0, 1 - (p.z - .08) / .16) if name.startswith("Arm") else 0
    rust = 0
    if name == "Body" and p.y < 0 and .3 < p.z < .64:
        away = abs(p.x - scar_x(p.z)) + max(0, p.z - .60) + max(0, .40 - p.z) * .25
        rust = math.exp(-(away / (.02 + .012 * noise.noise(p * 30))) ** 2)
    if name == "Head" and p.y < 0 and p.z < EYE.z + .01:
        # Escorrido debaixo do olho.
        away = abs(p.x - EYE.x + .004 * noise.noise(Vector((0, 0, p.z * 40))))
        grime += .45 * math.exp(-(away / .005) ** 2) * max(0, 1 - (EYE.z - p.z) / .11)
    return max(0, min(1, grime)), max(0, min(1, rust))


def new_object(name, mesh):
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def apply_all(obj):
    graph = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(graph))
    obj.modifiers.clear()
    obj.data = mesh


def sculpt(name, build):
    bm = bmesh.new()
    build(bm)
    mesh = bpy.data.meshes.new(name + "High")
    bm.to_mesh(mesh)
    bm.free()
    high = new_object(name + "High", mesh)
    remesh = high.modifiers.new("Remesh", "REMESH")
    remesh.mode = "VOXEL"
    remesh.voxel_size = VOXEL
    smooth = high.modifiers.new("Smooth", "SMOOTH")
    smooth.factor = .5
    smooth.iterations = 4 if name.startswith("Arm") else 9
    apply_all(high)
    mesh = high.data
    normals = [v.normal.copy() for v in mesh.vertices]
    paint = mesh.color_attributes.new("dirt", "FLOAT_COLOR", "POINT")
    for v, normal in zip(mesh.vertices, normals):
        spot = v.co.copy()
        grime, rust = dirt(name, spot)
        paint.data[v.index].color = (grime, rust, 0, 1)
        v.co = spot + normal * wrinkle(name, spot)
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.update()
    return high


# --- Materiais ---------------------------------------------------------------

def plain(name, color, rough):
    material = bpy.data.materials.new(name)
    material.use_backface_culling = True
    shader = material.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = rough
    return material


def raw_cloth():
    """Pano de algodão cru, só para assar a textura."""
    material = plain("RawCloth", (1, 1, 1), 1)
    nodes, links = material.node_tree.nodes, material.node_tree.links
    shader = nodes["Principled BSDF"]
    where = nodes.new("ShaderNodeTexCoord")
    paint = nodes.new("ShaderNodeAttribute")
    paint.attribute_name = "dirt"
    split = nodes.new("ShaderNodeSeparateColor")
    links.new(paint.outputs["Color"], split.inputs["Color"])
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (.17, .125, .075, 1)
    ramp.color_ramp.elements[1].color = (.018, .012, .008, 1)
    middle = ramp.color_ramp.elements.new(.5)
    middle.color = (.095, .068, .04, 1)
    links.new(split.outputs["Red"], ramp.inputs["Fac"])
    stain = nodes.new("ShaderNodeMix")
    stain.data_type = "RGBA"
    stain.inputs["B"].default_value = (.035, .007, .005, 1)
    links.new(ramp.outputs["Color"], stain.inputs["A"])
    links.new(split.outputs["Green"], stain.inputs["Factor"])
    # Trama: fios deitados e em pé.
    total = None
    for axis in ("X", "Z"):
        wave = nodes.new("ShaderNodeTexWave")
        wave.bands_direction = axis
        wave.inputs["Scale"].default_value = 230
        wave.inputs["Distortion"].default_value = 1.6
        wave.inputs["Detail Scale"].default_value = .6
        links.new(where.outputs["Object"], wave.inputs["Vector"])
        if total is None:
            total = wave
        else:
            join = nodes.new("ShaderNodeMath")
            join.operation = "MULTIPLY"
            links.new(total.outputs["Fac"], join.inputs[0])
            links.new(wave.outputs["Fac"], join.inputs[1])
            total = join
    shade = nodes.new("ShaderNodeMapRange")
    shade.inputs["To Min"].default_value = .74
    shade.inputs["To Max"].default_value = 1.15
    links.new(total.outputs[0], shade.inputs["Value"])
    tint = nodes.new("ShaderNodeVectorMath")
    tint.operation = "SCALE"
    links.new(stain.outputs["Result"], tint.inputs[0])
    links.new(shade.outputs["Result"], tint.inputs["Scale"])
    links.new(tint.outputs["Vector"], shader.inputs["Base Color"])
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Distance"].default_value = .0004
    bump.inputs["Strength"].default_value = .7
    links.new(total.outputs[0], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], shader.inputs["Normal"])
    return material


def image_node(material, image, color=True):
    node = material.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    if not color:
        image.colorspace_settings.name = "Non-Color"
    return node


def hair_material():
    """Fios desenhados: cheios na raiz, ralos na ponta."""
    width, height, columns = 512, 1024, 4
    rng = np.random.default_rng(3)
    alpha = np.zeros((height, width))
    tone = np.full((height, width), .003)
    along = np.linspace(0, 1, height)  # 0 = ponta (embaixo da imagem)
    cell = width // columns
    xs = np.arange(cell)
    for column in range(columns):
        for _ in range(120):
            root = rng.uniform(5, cell - 5)
            middle = cell / 2
            tip = middle + (root - middle) * rng.uniform(.35, 1.05)
            path = tip + (root - tip) * np.clip(along * 1.6, 0, 1) + rng.uniform(0, 2.5) * np.sin(along * rng.uniform(3, 9) + rng.uniform(0, 6))
            end = rng.uniform(0, .3) ** 1.4
            thick = rng.uniform(.6, 1.5) * np.clip((along - end) * 9, 0, 1)
            cover = np.clip(thick[:, None] - np.abs(xs[None, :] - path[:, None]) + .5, 0, 1)
            shade = rng.uniform(.001, .009)
            block = slice(column * cell, (column + 1) * cell)
            tone[:, block] = np.where(cover > .4, shade, tone[:, block])
            alpha[:, block] = np.maximum(alpha[:, block], cover)
    pixels = np.ones((height, width, 4), dtype=np.float32)
    encoded = np.where(tone < .0031308, tone * 12.92, 1.055 * np.power(tone, 1 / 2.4) - .055)
    for channel, warmth in enumerate((1.06, .98, .94)):
        pixels[..., channel] = encoded * warmth
    pixels[..., 3] = alpha
    image = bpy.data.images.new("hair", width, height, alpha=True)
    image.pixels.foreach_set(pixels.ravel())
    image.pack()
    material = plain("Hair", (0, 0, 0), .44)
    material.use_backface_culling = False
    material.node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = .22
    texture = image_node(material, image)
    shader = material.node_tree.nodes["Principled BSDF"]
    links, nodes = material.node_tree.links, material.node_tree.nodes
    links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    cut = nodes.new("ShaderNodeMath")  # o exportador lê isto como recorte (MASK)
    cut.operation = "GREATER_THAN"
    cut.inputs[1].default_value = .4
    links.new(texture.outputs["Alpha"], cut.inputs[0])
    links.new(cut.outputs[0], shader.inputs["Alpha"])
    return material


# --- Costura, olho e cabelo --------------------------------------------------

def thread(bm, points, radius, sides=5):
    """Linha grossa que passa pelos pontos."""
    rings = []
    for i, point in enumerate(points):
        along = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
        side = along.orthogonal().normalized()
        up = along.cross(side)
        rings.append([bm.verts.new(point + (side * math.cos(k * math.tau / sides) + up * math.sin(k * math.tau / sides)) * radius) for k in range(sides)])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])


def stitch(bm, tree, start, end, radius, lift=.0022):
    """Um ponto de costura: sai do pano, passa por cima e entra de novo."""
    points = []
    for i in range(5):
        t = i / 4
        spot, normal, _, _ = tree.find_nearest(start.lerp(end, t))
        points.append(spot + normal * (math.sin(t * math.pi) * lift * 1.5 - .0008 + radius * .6))
    thread(bm, points, radius)


def z_low(i):
    return i < 5


def on_front(tree, x, z, side=-1):
    hit, normal, _, _ = tree.ray_cast(Vector((x, side * .5, z)), Vector((0, -side, 0)))
    return hit, normal


def part(name, bm, material, pivot):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(material)
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    return new_object(name, mesh)


def sew(trees, red, dark):
    parts = {"Body": [], "ArmLeft": [], "ArmRight": [], "Head": []}
    bm = bmesh.new()
    z = SCAR[0][1] + .004
    flip = 1
    while z > SCAR[-1][1] - .004:
        reach = random.uniform(.011, .019)
        tilt = random.uniform(-.007, .007)
        x = scar_x(z)
        a, _ = on_front(trees["Body"], x - reach, z + tilt)
        b, _ = on_front(trees["Body"], x + reach, z - tilt)
        stitch(bm, trees["Body"], a, b, .0017)
        if flip % 4 == 0:
            a, _ = on_front(trees["Body"], x - reach * .8, z - .008)
            b, _ = on_front(trees["Body"], x + reach, z + .007)
            stitch(bm, trees["Body"], a, b, .0016, .0032)
        flip += 1
        z -= random.uniform(.0095, .0155)
    # A linha não foi cortada: sobra pendurada.
    start, _ = on_front(trees["Body"], scar_x(.40), .402)
    tail = [start + Vector((.0015 * math.sin(i * 1.1), -.003 - .010 * math.sin(min(i, 5) / 5 * math.pi / 2), -.013 * i)) for i in range(15)]
    thread(bm, tail, .0013)
    parts["Body"].append(part("ScarThread", bm, red, None))
    # Emendas do corpo e a costura do pescoço, na linha velha.
    bm = bmesh.new()
    for side in (-1, 1):
        for i in range(17):
            z = .40 + i * .0175
            hit, _, _, _ = trees["Body"].ray_cast(Vector((side * .5, .004, z)), Vector((-side, 0, 0)))
            if hit and abs(hit.x) < .11:
                stitch(bm, trees["Body"], hit + Vector((0, -.008, .003)), hit + Vector((0, .008, -.003)), .0011)
        for i in range(8):
            hit, _ = on_front(trees["Body"], side * (.052 if z_low(i) else .049), .07 + i * .02)
            if hit and i not in (3, 6):
                stitch(bm, trees["Body"], hit + Vector((-.006, 0, .002)), hit + Vector((.006, 0, -.002)), .0011)
    parts["Body"].append(part("BodyThread", bm, dark, None))
    for name, side in (("ArmLeft", -1), ("ArmRight", 1)):
        bm = bmesh.new()
        for z, x, radius in ((.462, .137, .021), (.247, .165, .016)):  # amarrado no cotovelo e no pulso
            for turn in range(2):
                ring = []
                for k in range(13):
                    angle = k * math.tau / 12
                    guess = Vector((side * x + math.cos(angle) * radius, math.sin(angle) * radius - .004, z + turn * .003 + .002 * math.sin(angle)))
                    spot, normal, _, _ = trees[name].find_nearest(guess)
                    ring.append(spot + normal * .0009)
                thread(bm, ring, .0013, 4)
        for i in range(9):
            hit, _ = on_front(trees[name], side * (.108 + i * .0028), .65 - i * .021)
            if hit:
                stitch(bm, trees[name], hit + Vector((-.006, 0, .003)), hit + Vector((.006, 0, -.003)), .0011)
        parts[name].append(part(name + "Thread", bm, dark, None))
    bm = bmesh.new()
    for i in range(11):
        hit, _ = on_front(trees["Head"], -.004 + .002 * math.sin(i), .925 - i * .0125)
        if hit:
            stitch(bm, trees["Head"], hit + Vector((-.006, 0, .002)), hit + Vector((.006, 0, -.002)), .0011)
    # O outro olho caiu: ficou só a linha.
    for a, b in (((-.034, .868), (-.022, .856)), ((-.021, .869), (-.034, .855))):
        stitch(bm, trees["Head"], on_front(trees["Head"], *a)[0], on_front(trees["Head"], *b)[0], .0012)
    parts["Head"].append(part("HeadThread", bm, dark, None))
    return parts


def button_eye(tree, black, dark):
    hit, _ = on_front(tree, EYE.x, EYE.z)
    center = hit + Vector((0, -.0065, 0))
    facing = Vector((.08, -1, -.1)).normalized()  # torto: olha um pouco para baixo
    right = facing.cross(Vector((0, 0, 1))).normalized()
    up = right.cross(facing)
    bm = bmesh.new()
    profile = [(0, -.001), (.0105, -.001), (.0125, .0022), (.0150, .0026), (.0168, .001), (.0168, -.002), (.0145, -.004), (0, -.004)]
    rings = []
    for radius, out in profile:
        count = 1 if radius == 0 else 20
        rings.append([bm.verts.new(center + facing * out + (right * math.cos(k * math.tau / 20) + up * math.sin(k * math.tau / 20)) * radius) for k in range(count)])
    for a, b in zip(rings, rings[1:]):
        for k in range(20):
            corners = [a[k % len(a)], a[(k + 1) % len(a)], b[(k + 1) % len(b)], b[k % len(b)]]
            bm.faces.new(list(dict.fromkeys(corners)))
    eye = part("Eye", bm, black, None)
    bm = bmesh.new()
    for s in (-1, 1):
        a = center + facing * .0002 + right * .0045 * s + up * .0045
        b = center + facing * .0002 - right * .0045 * s - up * .0045
        thread(bm, [a, a.lerp(b, .5) + facing * .0016, b], .0011)
    # A linha está cedendo.
    low = center - up * .012 - facing * .002
    thread(bm, [low + Vector((.0012 * math.sin(i), -.001, -.006 * i)) for i in range(8)], .0008, 4)
    return [eye, part("EyeThread", bm, dark, None)]


def hair(material):
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    crown = Vector((0, .004, .868))
    radii = Vector((.086, .084, .1))

    def path(azimuth, start, length, layer, width):
        """azimuth 0 = frente. Desce colado na cabeça e depois cai reto."""
        points, outs = [], []
        polar, segments = start, 18
        position, away = None, 0
        sway = random.uniform(-.008, .008)
        step = length / segments
        for i in range(segments + 1):
            direction = Vector((math.sin(azimuth), -math.cos(azimuth), 0))
            if polar < math.pi / 2:
                grow = 1 + layer * min(1, (polar - start) / .5) / .09
                position = crown + Vector((direction.x * math.sin(polar) * radii.x, direction.y * math.sin(polar) * radii.y, math.cos(polar) * radii.z)) * grow
                out = Vector((direction.x * math.sin(polar), direction.y * math.sin(polar), math.cos(polar) * .8)).normalized()
                polar += step / .092
            else:
                position = position + Vector((sway * step * 4, 0, -step))
                out = direction
                fall = max(0, min(1, (.80 - position.z) / .1))
                if fall > 0:  # passa na frente ou atrás dos ombros, nunca dentro deles
                    limit = .070 + .012 * abs(math.sin(azimuth * 5))
                    if abs(position.x) > limit:
                        position.x += (math.copysign(limit, position.x) - position.x) * .4 * fall
                    face = -1 if direction.y < .1 else 1
                    want = face * (.074 + layer + .012 * fall)
                    if abs(position.y) < abs(want) or position.y * face < 0:
                        position.y += (want - position.y) * .75 * fall
            spot = position.copy()
            if spot.y < 0 and spot.z < .97:  # a fresta do olho
                open_by = min(1, (.97 - spot.z) / .085) * (1 if spot.z > .82 else max(.15, 1 - (.82 - spot.z) / .13))
                offset = spot.x - EYE.x
                clear = .0085 + width * .5
                away = away or math.copysign(1, offset)  # cada mecha escolhe um lado e fica nele
                offset *= away
                if offset < clear * 2.5:  # empurra sem amontoar tudo na borda
                    spot.x += away * (clear + max(0, offset) * .6 - offset) * open_by
            points.append(spot)
            outs.append(out)
        for _ in range(2):
            points = [points[0], *[(a + b * 2 + c) / 4 for a, b, c in zip(points, points[1:], points[2:])], points[-1]]
        return points, outs

    def side_of_gap(azimuth):
        return math.cos(azimuth) > 0 and math.sin(azimuth) * radii.x > EYE.x

    # Cabelo sujo gruda: as mechas vizinhas vão para o mesmo ponto na descida.
    guides = []
    for i in range(30):
        azimuth = (i + random.uniform(-.4, .4)) / 30 * math.tau - math.pi
        guides.append((azimuth, path(azimuth, .3, .62, .007, .012)[0]))

    def guide_at(azimuth, z):
        near = [g for g in guides if side_of_gap(g[0]) == side_of_gap(azimuth)]
        line = min(near, key=lambda g: abs((g[0] - azimuth + math.pi) % math.tau - math.pi))[1]
        for a, b in zip(line, line[1:]):
            if b.z <= z <= a.z:
                return a.lerp(b, (a.z - z) / max(a.z - b.z, 1e-6))
        return None

    def lock(azimuth, start, length, layer, width, cling=.7):
        points, outs = path(azimuth, start, length, layer, width)
        segments = len(points) - 1
        phase, curl = random.uniform(0, math.tau), random.uniform(.001, .0045)
        for i, point in enumerate(points):
            t = i / segments
            pull = cling * max(0, min(1, (t - .3) / .6)) ** 1.3
            target = guide_at(azimuth, point.z) if pull else None
            if target:
                point.x += (target.x - point.x) * pull
                point.y += (target.y - point.y) * pull * .6
            side = outs[i].cross(Vector((0, 0, 1)))
            points[i] = point + side * math.sin(phase + t * 7) * curl * t
        column = random.randrange(4) / 4
        rows = []
        for i, point in enumerate(points):
            t = i / segments
            along = (points[min(i + 1, segments)] - points[max(i - 1, 0)]).normalized()
            across = along.cross(outs[i]).normalized()
            out = across.cross(along).normalized()
            if out.dot(outs[i]) < 0:
                out = -out
            half = width * .5 * (.55 + .45 * min(1, t * 5)) * (1 - .93 * max(0, (t - .3) / .7) ** 1.4)
            rows.append([(bm.verts.new(point + across * half * s + out * (.0035 * (1 - s * s))), (column + .125 + s * .12, 1 - t)) for s in (-1, 0, 1)])
        for a, b in zip(rows, rows[1:]):
            for k in range(2):
                corners = [a[k], a[k + 1], b[k + 1], b[k]]
                face = bm.faces.new([c[0] for c in corners])
                face.smooth = True
                for loop, corner in zip(face.loops, corners):
                    loop[uv].uv = corner[1]

    # Camadas de dentro para fora; atrás é mais comprido.
    for layer, count, start in ((.002, 60, 1.0), (.005, 84, .62), (.008, 92, .3), (.010, 74, .06)):
        for i in range(count):
            azimuth = (i + random.uniform(-.35, .35)) / count * math.tau
            azimuth = (azimuth + math.pi) % math.tau - math.pi
            front = math.cos(azimuth)
            if start > .5 and abs(math.sin(azimuth) * .08 - EYE.x) < .03 and front > 0:
                continue  # nada nasce em cima do olho
            total = (.38 if front > 0 else .48) + random.triangular(-.17, .08, .02) - start * .08
            lock(azimuth, start + random.uniform(-.08, .08), total, layer + random.uniform(-.001, .002), random.uniform(.015, .029))
    # Fios soltos quebram o contorno.
    for _ in range(70):
        lock(random.uniform(-math.pi, math.pi), random.uniform(.05, .5), random.uniform(.25, .58), random.uniform(.010, .021), random.uniform(.003, .007), random.uniform(0, .35))
    mesh = bpy.data.meshes.new("Hair")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(material)
    return new_object("Hair", mesh)


# --- Versão leve e textura ---------------------------------------------------

def select(objects, active):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = active


def lighten(name, high):
    low = new_object(name, high.data.copy())
    reduce = low.modifiers.new("Reduce", "DECIMATE")
    reduce.ratio = TRIANGLES[name] / (len(high.data.polygons) * 2)
    apply_all(low)
    for attribute in list(low.data.color_attributes):
        low.data.color_attributes.remove(attribute)
    low.data.polygons.foreach_set("use_smooth", [True] * len(low.data.polygons))
    return low


def bake(highs, lows):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.render.bake.use_selected_to_active = True
    scene.render.bake.cage_extrusion = .008
    scene.render.bake.max_ray_distance = .02
    scene.render.bake.margin = 6
    select(lows.values(), lows["Body"])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(70), island_margin=.003)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(margin=.003)
    bpy.ops.object.mode_set(mode="OBJECT")
    cloth = plain("Cloth", (1, 1, 1), .95)
    images = {key: bpy.data.images.new("doll_" + key, TEXTURE_SIZE, TEXTURE_SIZE) for key in ("color", "ao", "normal")}
    targets = {key: image_node(cloth, image, key == "color") for key, image in images.items()}
    for low in lows.values():
        low.data.materials.clear()
        low.data.materials.append(cloth)
    for key, kind, samples in (("color", "DIFFUSE", 4), ("ao", "AO", 24), ("normal", "NORMAL", 4)):
        scene.cycles.samples = samples
        cloth.node_tree.nodes.active = targets[key]
        for index, (name, low) in enumerate(lows.items()):
            for other in highs.values():
                other.hide_render = other is not highs[name]
            for other in lows.values():
                other.hide_render = other is not low
            select([highs[name], low], low)
            options = {"pass_filter": {"COLOR"}} if kind == "DIFFUSE" else {}
            bpy.ops.object.bake(type=kind, use_clear=index == 0, **options)
    for obj in (*highs.values(), *lows.values()):
        obj.hide_render = False
    color = np.empty(TEXTURE_SIZE ** 2 * 4, dtype=np.float32)
    shade = np.empty_like(color)
    images["color"].pixels.foreach_get(color)
    images["ao"].pixels.foreach_get(shade)
    color = color.reshape(-1, 4)
    color[:, :3] *= .35 + .65 * shade.reshape(-1, 4)[:, :1]
    images["color"].pixels.foreach_set(color.ravel())
    # PNG destas texturas passa de 10 MB; em JPEG a diferença não aparece.
    with tempfile.TemporaryDirectory() as folder:
        for key in ("color", "normal"):
            image = images[key]
            image.filepath_raw = str(Path(folder) / f"doll_{key}.jpg")
            image.file_format = "JPEG"
            image.save(quality=90)
            image.pack()
    nodes, links = cloth.node_tree.nodes, cloth.node_tree.links
    nodes.remove(targets["ao"])
    shader = nodes["Principled BSDF"]
    links.new(targets["color"].outputs["Color"], shader.inputs["Base Color"])
    bump = nodes.new("ShaderNodeNormalMap")
    links.new(targets["normal"].outputs["Color"], bump.inputs["Color"])
    links.new(bump.outputs["Normal"], shader.inputs["Normal"])


def assemble(lows, parts):
    for name, low in lows.items():
        select([low, *parts[name]], low)
        bpy.ops.object.join()
        pivot = Vector(PIVOTS[name])
        low.data.transform(Matrix.Translation(-pivot))
        low.location = pivot
        low.data.name = name


# --- Formas que mexem (shape keys), para scripts/doll.gd ----------------------

def ease(t):
    t = max(0, min(1, t))
    return t * t * (3 - 2 * t)


def lean(p, side):
    """Peso numa perna só: o quadril vai para um lado e o peito cai para o outro."""
    t = max(0, (p.z - .40) / .36)
    hip = math.sin(math.pi * max(0, min(1, p.z / .70)))
    return p + Vector((.050 * t * t - .016 * hip, 0, -.006 * t * t))


def slump(p, side):
    """O tronco pende para a frente, como se a barriga pesasse."""
    t = max(0, (p.z - .40) / .36)
    return p + Vector((0, -.055 * t * t, -.010 * t * t))


def breathe(p, side):
    """O pano enche na barriga e no peito."""
    belly = math.exp(-((p.z - .50) / .09) ** 2) * ease((.115 - abs(p.x)) / .05)
    out = Vector((p.x, p.y, 0))
    return p + out.normalized() * .010 * belly if out.length > .001 else p


def step(p, side):
    """Uma perna inteira balança do quadril, sem joelho."""
    much = ease((.41 - p.z) / .09) * ease((p.x * side + .006) / .016)
    y, z = p.y, p.z - .42
    c, s = math.cos(.42 * much), math.sin(.42 * much)
    return Vector((p.x, y * c + z * s, .42 + z * c - y * s))


def grip(p, side):
    """Os dedos se fecham para dentro."""
    k = ease((.195 - p.z) / .10)
    return p + Vector((-side * .042 * k * k, 0, .030 * k * k))


def fall_x(p, side):
    """O cabelo cai de lado: 1 de peso é uma queda de 45 graus."""
    return p + Vector((ease((.90 - p.z) / .16) * max(0, .84 - p.z), 0, 0))


def fall_front(p, side):
    return p + Vector((0, -ease((.90 - p.z) / .16) * max(0, .84 - p.z), 0))


def made_of(low, word):
    """Índices dos vértices do material cujo nome começa com word."""
    slots = {i for i, m in enumerate(low.data.materials) if m.name.startswith(word)}
    return {v for face in low.data.polygons if face.material_index in slots for v in face.vertices}


def reshape(lows):
    """Depois de juntar tudo: cada forma leva pano, costura e linha juntos."""
    for name, shapes in (("Body", (("Lean", lean, 0), ("Slump", slump, 0), ("Breath", breathe, 0), ("StepLeft", step, -1), ("StepRight", step, 1))), ("ArmLeft", (("Grip", grip, -1),)), ("ArmRight", (("Grip", grip, 1),)), ("Head", (("FallX", fall_x, 0), ("FallFront", fall_front, 0)))):
        low, pivot = lows[name], Vector(PIVOTS[name])
        low.shape_key_add(name="Basis", from_mix=False)
        loose, hair_only = made_of(low, "RedThread"), made_of(low, "Hair") if name == "Head" else None
        for shape, move, side in shapes:
            key = low.shape_key_add(name=shape, from_mix=False)
            for i, v in enumerate(low.data.vertices):
                # A linha pendurada não vai com a perna, e só o cabelo cai.
                if (move is step and i in loose) or (hair_only is not None and i not in hair_only):
                    continue
                key.data[i].co = move(v.co + pivot, side) - pivot
            key.value = 0


# --- Fotos -------------------------------------------------------------------

def photograph(folder):
    scene = bpy.context.scene
    scene.cycles.samples = 24
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = 560, 800
    scene.view_settings.exposure = .3
    world = bpy.data.worlds.new("Dark")
    scene.world = world
    world.color = (.01, .012, .016)
    floor = bpy.data.meshes.new("Floor")
    floor.from_pydata([(-4, -4, 0), (4, -4, 0), (4, 4, 0), (-4, 4, 0)], [], [(0, 1, 2, 3)])
    floor.materials.append(plain("Floor", (.09, .06, .04), .7))
    new_object("Floor", floor)

    def lamp(position, energy, color, size, target=(0, 0, .55)):
        data = bpy.data.lights.new("Lamp", "AREA")
        data.energy, data.color, data.size = energy, color, size
        obj = new_object("Lamp", data)
        obj.location = position
        obj.rotation_euler = (Vector(target) - Vector(position)).to_track_quat("-Z", "Y").to_euler()

    lamp((-.5, -2.2, 1.5), 34, (1, .93, .84), .25)
    lamp((1.5, 1.2, 1.5), 26, (.55, .7, 1), .5)
    camera = new_object("Camera", bpy.data.cameras.new("Camera"))
    scene.camera = camera
    bpy.data.objects["Head"].rotation_euler.y = -.2  # como scripts/doll.gd inclina
    for name, position, target, lens in (
        ("frente", (0, -2.3, .75), (0, 0, .53), 65), ("lado", (-1.9, -1.35, .8), (0, 0, .53), 65),
        ("costas", (.9, 2.1, .9), (0, 0, .53), 65), ("rosto", (.12, -.75, .88), (.03, 0, .80), 70), ("barriga", (-.18, -.8, .55), (0, 0, .47), 70)):
        camera.location = position
        camera.data.lens = lens
        camera.rotation_euler = (Vector(target) - Vector(position)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = str(Path(folder) / f"{name}.png")
        bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    shapes = {"Body": shape_body, "ArmLeft": lambda bm: shape_arm(bm, -1), "ArmRight": lambda bm: shape_arm(bm, 1), "Head": shape_head}
    highs = {name: sculpt(name, build) for name, build in shapes.items()}
    cloth = raw_cloth()
    for high in highs.values():
        high.data.materials.append(cloth)
    lows = {name: lighten(name, high) for name, high in highs.items()}
    bake(highs, lows)
    trees = {name: BVHTree.FromPolygons([v.co for v in low.data.vertices], [p.vertices for p in low.data.polygons]) for name, low in lows.items()}
    red, dark = plain("RedThread", (.32, .006, .008), .8), plain("OldThread", (.028, .02, .014), .95)
    parts = sew(trees, red, dark)
    parts["Head"] += button_eye(trees["Head"], plain("Button", (.006, .005, .005), .16), dark)
    parts["Head"].append(hair(hair_material()))
    for high in highs.values():
        bpy.data.objects.remove(high)
    assemble(lows, parts)
    reshape(lows)
    select(lows.values(), lows["Body"])
    OUT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", use_selection=True, export_yup=True, export_image_format="AUTO", export_animations=False, export_morph_normal=True)
    for low in lows.values():
        low.data.calc_loop_triangles()
        print("TRI", low.name, len(low.data.loop_triangles))
    if ARGS:
        photograph(ARGS[0])


main()
