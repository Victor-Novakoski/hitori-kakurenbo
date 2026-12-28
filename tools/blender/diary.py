"""Modela o diário dela, a folha solta e a luminária do respiro, e desenha as páginas.

Uso: blender --background --factory-startup --python tools/blender/diary.py -- [pasta de fotos]

Modelos em assets/furniture/, com as regras de furniture.py. As páginas saem em
assets/diary/*.webp: letra e desenhos riscados por código, sem fonte nem material
de terceiros. scripts/diary.gd põe a página no modelo (superfície "Page") e na tela.

Cada folha traz no canto uma letra do nome dela e tantas flores quanto o lugar da
letra. O nome inteiro não aparece em nenhuma: é o jogador que monta.
"""
import math
import sys
import unicodedata
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from furniture import main  # noqa: E402
from props import BLACK, BLUE, BROWN, GREEN, GREY, RED, YELLOW, Page, slab  # noqa: E402

OUT = Path(__file__).resolve().parents[2] / "assets" / "diary"
WIDTH, HEIGHT = 720, 1000
PENCIL = (.13, .12, .14)
PINK = (.62, .22, .30)

# Traços de cada letra: x-altura 1, haste até 2, perna até -.9. O último número é o avanço.
ROUND_O = [(.45, 1), (.1, .7), (.12, .2), (.45, 0), (.82, .3), (.8, .8), (.45, 1)]
DOT = [(.16, 1.42), (.19, 1.48)]
LETTERS = {
    "a": ([[(.8, .85), (.4, 1), (.05, .6), (.1, .15), (.45, 0), (.8, .4)], [(.82, 1), (.8, .4), (.95, 0)]], 1.12),
    "b": ([[(.1, 2), (.1, 0)], [(.1, .6), (.5, 1), (.85, .55), (.5, 0), (.1, .2)]], 1.05),
    "c": ([[(.8, .8), (.45, 1), (.08, .5), (.4, 0), (.85, .2)]], 1.0),
    "d": ([[(.8, .8), (.4, 1), (.05, .5), (.4, 0), (.8, .3)], [(.82, 2), (.84, 0)]], 1.12),
    "e": ([[(.1, .5), (.8, .58), (.6, 1), (.2, .9), (.07, .4), (.4, 0), (.85, .15)]], 1.05),
    "f": ([[(.75, 1.9), (.45, 2), (.35, 1.5), (.35, 0)], [(.05, 1), (.7, 1)]], .85),
    "g": ([[(.8, .8), (.4, 1), (.05, .55), (.4, .1), (.8, .4)], [(.82, 1), (.8, -.5), (.4, -.9), (.05, -.6)]], 1.08),
    "h": ([[(.1, 2), (.1, 0)], [(.1, .6), (.5, 1), (.78, .7), (.8, 0)]], 1.05),
    "i": ([[(.16, 1), (.17, 0)], DOT], .45),
    "j": ([[(.3, 1), (.3, -.5), (0, -.8)], [(.3, 1.42), (.33, 1.48)]], .55),
    "l": ([[(.15, 2), (.15, .2), (.32, 0)]], .5),
    "m": ([[(.1, 1), (.1, 0)], [(.1, .7), (.4, 1), (.6, .7), (.6, 0)], [(.6, .7), (.9, 1), (1.1, .7), (1.12, 0)]], 1.4),
    "n": ([[(.1, 1), (.1, 0)], [(.1, .6), (.5, 1), (.78, .7), (.8, 0)]], 1.05),
    "o": ([ROUND_O], 1.05),
    "p": ([[(.1, 1), (.1, -.9)], [(.1, .7), (.5, 1), (.85, .5), (.5, 0), (.1, .2)]], 1.05),
    "q": ([[(.8, .8), (.4, 1), (.05, .5), (.4, 0), (.8, .3)], [(.82, 1), (.82, -.9)]], 1.1),
    "r": ([[(.1, 1), (.1, 0)], [(.1, .55), (.35, .95), (.65, .92)]], .8),
    "s": ([[(.7, .85), (.35, 1), (.12, .75), (.6, .4), (.6, .08), (.1, .05)]], .9),
    "t": ([[(.35, 1.6), (.35, .2), (.65, 0)], [(.05, 1), (.65, 1)]], .8),
    "u": ([[(.1, 1), (.12, .3), (.4, 0), (.75, .3)], [(.78, 1), (.8, 0)]], 1.05),
    "v": ([[(.05, 1), (.4, 0)], [(.4, 0), (.78, 1)]], .92),
    "x": ([[(.05, 1), (.75, 0)], [(.75, 1), (.05, 0)]], .92),
    "z": ([[(.08, 1), (.75, 1)], [(.75, 1), (.08, 0)], [(.08, 0), (.8, 0)]], .95),
    ".": ([[(.12, .02), (.15, .08)]], .45),
    ",": ([[(.18, .1), (.05, -.3)]], .45),
    "!": ([[(.15, 2), (.14, .55)], [(.14, .05), (.16, .1)]], .45),
    "?": ([[(.05, 1.6), (.4, 2), (.72, 1.6), (.35, 1.05), (.34, .55)], [(.34, .05), (.36, .1)]], .9),
    " ": ([], .75),
}
MARKS = {"\u0301": [(.4, 1.3), (.62, 1.65)], "\u0302": [(.18, 1.28), (.42, 1.6), (.68, 1.28)], "\u0303": [(.08, 1.35), (.3, 1.55), (.5, 1.38), (.74, 1.55)], "\u0327": [(.45, 0), (.52, -.25), (.25, -.42)]}
CAPITALS = {
    "A": [[(.05, 0), (.5, 1)], [(.5, 1), (.95, 0)], [(.22, .38), (.8, .38)]],
    "I": [[(.5, 1), (.5, 0)], [(.2, 1), (.8, 1)], [(.2, 0), (.8, 0)]],
    "K": [[(.12, 1), (.12, 0)], [(.85, 1), (.14, .42)], [(.36, .6), (.9, 0)]],
    "R": [[(.12, 1), (.12, 0)], [(.12, .97), (.7, .95), (.8, .72), (.6, .5), (.14, .48)], [(.4, .48), (.9, 0)]],
}


def curve(points, steps=5):
    """Traço contínuo que passa por todos os pontos."""
    if len(points) < 3:
        return points
    ends = [points[0], *points, points[-1]]
    path = []
    for a, b, c, d in zip(ends, ends[1:], ends[2:], ends[3:]):
        for i in range(steps):
            t = i / steps
            path.append(tuple(.5 * (2 * q + (r - p) * t + (2 * p - 5 * q + 4 * r - s) * t * t + (3 * q - p - 3 * r + s) * t ** 3) for p, q, r, s in zip(a, b, c, d)))
    return path + [points[-1]]


class Leaf(Page):
    """Folha de caderno pautada, com a borda esquerda rasgada."""

    def __init__(self, seed, ruled=True):
        super().__init__(WIDTH, HEIGHT, seed, (.70, .66, .55))
        self.solid = np.ones((HEIGHT, WIDTH), dtype=bool)
        edge = .020 + .010 * np.sin(self.y * 23 + seed) + .006 * np.sin(self.y * 71 + seed * 2) + .003 * np.sin(self.y * 190)
        self.solid &= self.x > edge
        # Dobras: a folha já foi amassada.
        for angle, off in ((.35 + seed * .4, .45), (1.7 + seed * .3, .62)):
            far = self.x * math.cos(angle) + self.y * math.sin(angle) - off
            self.pixels *= (1 - .10 * np.exp(-(far / .003) ** 2) + .05 * np.exp(-((far - .006) / .005) ** 2))[..., None]
        if ruled:
            for i in range(14):
                self.line([(0, .80 - i * .058), (1, .80 - i * .058)], (.42, .50, .60), .0022, .5)

    def line(self, points, color, width=.012, strength=.9):
        """O mesmo risco de Page, mexendo só no pedaço do papel por onde ele passa."""
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            ax, bx = ax * self.wide, bx * self.wide
            low_x, high_x = (max(0, int((f(ax, bx) + s * (width + .01)) * self.h)) for f, s in ((min, -1), (max, 1)))
            low_y, high_y = (max(0, int((f(ay, by) + s * (width + .01)) * self.h)) for f, s in ((min, -1), (max, 1)))
            area = np.s_[low_y:high_y, low_x:high_x]
            x, y = self.x[area], self.y[area]
            dx, dy = bx - ax, by - ay
            t = np.clip(((x - ax) * dx + (y - ay) * dy) / max(dx * dx + dy * dy, 1e-9), 0, 1)
            near = np.hypot(x - ax - t * dx, y - ay - t * dy)
            mask = (np.clip((width / 2 - near) / .002 + .5, 0, 1) * (self.tooth[area] > .15) * strength)[..., None]
            # Emendas do mesmo traço não escurecem em dobro.
            self.pixels[area] = np.minimum(self.pixels[area], self.pixels[area] * (1 - mask) + np.array(color) * mask)

    def write(self, text, x, y, size, color=PENCIL):
        """Letra de criança: cada uma com seu tamanho, sua altura e sua inclinação."""
        for char in text:
            base, *marks = unicodedata.normalize("NFD", char)
            strokes, advance = LETTERS[base]
            if base == "i" and marks:
                strokes = strokes[:1]
            grow, lift, lean = size * self.rng.normal(1, .07), self.rng.normal(0, size * .09), self.rng.normal(.03, .06)
            for stroke in (*strokes, *(MARKS[m] for m in marks)):
                wobbly = [(px + self.rng.normal(0, .025), py + self.rng.normal(0, .025)) for px, py in stroke]
                self.line([((x + (px + py * lean) * grow) / self.wide, y + lift + py * grow) for px, py in curve(wobbly)], color, .0062, .92)
            x += advance * size * 1.08 + self.rng.normal(0, size * .05)
        return x

    def lines(self, text, top=0):
        for i, row in enumerate(text.strip().split("\n")):
            end = self.write(row, .062 + self.rng.normal(0, .004), .803 - (top + i) * .058, .0205)
            if end > self.wide - .015:
                raise ValueError("linha comprida demais: " + row)

    def flower(self, x, y, size, color=PINK):
        for i in range(5):
            a = i * math.tau / 5 + self.rng.uniform(0, .5)
            self.line([(x + math.cos(a) * size * r / self.wide, y + math.sin(a) * size * r) for r in (.45, 1)], color, size * .62)
        self.line([(x, y), (x + .001, y)], YELLOW, size * .7)

    def flowers(self, x, y, count, gap=.062, size=.015):
        for i in range(count):
            self.flower(x + (i - (count - 1) / 2) * gap, y + self.rng.normal(0, .002), size)

    def letter(self, char, place, color):
        """A letra do canto, com as flores que dizem o lugar dela."""
        for turn in range(2):
            for stroke in CAPITALS[char]:
                self.shaky([(.77 + px * .105, .895 + py * .078) for px, py in curve(stroke)], color, .012)
        self.flowers(.82, .866, place)

    def tear(self, x, y, wide, tall):
        """Arranca um pedaço do papel, em volta de (x, y)."""
        far = (((self.y - y) / tall) ** 4 + ((self.x / self.wide - x) / wide) ** 4) ** .25
        rim = 1 + .09 * np.sin(self.x * 41 + self.y * 30) + .06 * np.sin(self.x * 97 - self.y * 60) + .03 * np.sin(self.x * 230)
        self.pixels[(far < rim * 1.07) & (far > rim)] = (.80, .77, .68)
        self.solid &= far > rim

    def save(self, name):
        rgba = np.ones((self.h, self.w, 4), dtype=np.float32)
        rgba[..., :3] = np.clip(self.pixels, 0, 1)
        rgba[..., 3] = self.solid
        image = bpy.data.images.new(name, self.w, self.h, alpha=True)
        image.pixels.foreach_set(rgba.ravel())
        OUT.mkdir(parents=True, exist_ok=True)
        image.file_format = "WEBP"
        image.save(filepath=str(OUT / f"{name}.webp"), quality=88)


# --- As páginas ----------------------------------------------------------------

def diary():
    """A que sobrou no diário. O nome foi arrancado junto com um pedaço."""
    leaf = Leaf(1)
    leaf.lines("o meu nome é")
    leaf.lines("eu sei que você lê escondido.\nnão faz mal.\nentão eu escrevo pra você.\n\ncada folha tem\numa letra minha.\npra saber a ordem\né só contar as flores.", 3)
    leaf.tear(.71, .82, .22, .034)
    leaf.flowers(.5, .16, 3, .12, .020)
    leaf.save("diary")


def cabana():
    leaf = Leaf(2)
    leaf.letter("A", 1, RED)
    leaf.lines("choveu o dia inteiro.\na gente fez cabana\ncom o lençol da mamãe.\nvocê era o monstro.\ndepois eu quis ser também.\naí tinha dois monstros\ne ninguém pra fugir.")
    leaf.shaky([(.12, .07), (.50, .33), (.90, .07)], GREY, .012)
    leaf.shaky([(.50, .33), (.50, .29), (.40, .07)], GREY, .008)
    leaf.shaky([(.50, .29), (.61, .07)], GREY, .008)
    leaf.scribble(.08, .94, .035, .062, GREEN, 5)
    for x, color, dress in ((.45, BLUE, False), (.56, RED, True)):
        leaf.person(x, .07, .15, color, dress, BLACK)
    leaf.save("cabana")


def lenco():
    """De antes daquela noite: o segredo que quem joga prometeu guardar."""
    leaf = Leaf(3)
    leaf.letter("K", 2, GREEN)
    leaf.lines("vou contar só pra você.\nunha cortada a gente guarda\nno lenço da mamãe.\nninguém pode pegar.\nquem pega pode chamar\na gente.\n\nvocê prometeu não contar\ne não mexer.")
    leaf.shaky([(.24, .09), (.40, .24), (.76, .22), (.66, .06), (.24, .09)], RED, .010)
    leaf.shaky([(.30, .10), (.42, .21), (.70, .20), (.62, .08), (.30, .10)], RED, .005)
    for x, y in ((.44, .13), (.52, .16)):
        leaf.shaky([(x, y), (x + .03, y + .014), (x + .06, y)], PENCIL, .007)
    leaf.save("lenco")


def ultima():
    leaf = Leaf(4)
    leaf.letter("A", 3, BLUE)
    leaf.lines("hoje eu fui a última.\nquando já acharam todo mundo\na casa fica quieta demais.\nparece que a brincadeira\nacabou e ninguém veio\nme avisar.\n\nse for eu de novo\nvem logo, tá?")
    leaf.save("ultima")


def achou():
    """Quase só desenho: a porta do armário aberta, e as duas mãos."""
    leaf = Leaf(5, False)
    leaf.letter("R", 4, BROWN)
    leaf.scribble(.06, .95, .13, .19, YELLOW, 6)
    leaf.shaky([(.48, .19), (.48, .76), (.90, .76), (.90, .19), (.48, .19)], BROWN, .016)
    # O escuro de dentro para em volta dela.
    leaf.scribble(.51, .88, .65, .74, BLACK, 9)
    leaf.scribble(.80, .88, .22, .64, BLACK, 26)
    leaf.shaky([(.48, .19), (.36, .14), (.36, .80), (.48, .76)], BROWN, .016)
    for i in range(9):
        leaf.shaky([(.375, .21 + i * .062), (.465, .235 + i * .058)], BROWN, .008)
    hands = (.49, .36)
    leaf.person(.20, .17, .46, BLUE, False, BLACK, (None, hands))
    leaf.person(.655, .20, .40, RED, True, BLACK, (hands, None))
    leaf.write("achou!", .22, .055, .030)
    leaf.save("achou")


def luz():
    leaf = Leaf(6)
    leaf.letter("I", 5, YELLOW)
    leaf.lines("a vovó escolheu o meu nome.\nela disse que é uma luz\npequena, dessas que a gente\ndeixa acesa de noite\npra quem ainda não voltou.\n\neu gostei.")
    for turn in range(2):
        leaf.shaky([(.42, .10), (.42, .29), (.58, .29), (.58, .10), (.42, .10)], BROWN, .010)
    leaf.scribble(.45, .55, .12, .27, YELLOW, 10)
    leaf.shaky([(.38, .30), (.50, .35), (.62, .30), (.38, .30)], BROWN, .010)
    for i in range(12):
        a = i * math.tau / 12
        leaf.shaky([(.5 + math.cos(a) * .15 / leaf.wide, .20 + math.sin(a) * .15), (.5 + math.cos(a) * .19 / leaf.wide, .20 + math.sin(a) * .18)], YELLOW, .008)
    leaf.save("luz")


def convite():
    """Só desenho. Um cresceu e traz uma luz na mão; o outro continua do mesmo tamanho."""
    leaf = Leaf(7, False)
    leaf.scribble(.06, .95, .27, .32, GREEN, 6)
    leaf.shaky([(.44, .72), (.44, .90), (.74, .90), (.74, .72), (.44, .72)], BLACK, .012)
    leaf.scribble(.47, .71, .74, .88, GREY, 13)
    leaf.shaky([(.57, .90), (.48, .96)], BLACK, .007)
    leaf.shaky([(.62, .90), (.72, .97)], BLACK, .007)
    leaf.person(.24, .31, .47, BLUE, False, BLACK, (None, (.43, .47)))
    for end in ((.70, .36), (.72, .42), (.72, .48), (.70, .54)):
        leaf.shaky([(.44, .47), end], YELLOW, .010)
    leaf.person(.80, .31, .27, RED, True, BLACK, face=False)
    for i in range(5):
        x = .15 + i * .175
        leaf.shaky([(x - .055, .135), (x + .055, .137)], PENCIL, .009)
        leaf.flowers(x, .095, min(i + 1, 3), .050, .0125)
        leaf.flowers(x, .055, i - 2, .050, .0125)
    leaf.save("convite")


# --- Modelos --------------------------------------------------------------------

def sheet(kit, place, columns=10, rows=12):
    """Folha com a página inteira: place recebe u para a direita e v para cima."""
    index = kit.slot("Page")
    grid = [[kit.bm.verts.new(place(u / columns, v / rows)) for u in range(columns + 1)] for v in range(rows + 1)]
    for v in range(rows):
        for u in range(columns):
            corners = ((u, v), (u + 1, v), (u + 1, v + 1), (u, v + 1))
            face = kit.bm.faces.new([grid[b][a] for a, b in corners])
            face.material_index, face.smooth = index, True
            for loop, (a, b) in zip(face.loops, corners):
                loop[kit.uv].uv = (a / columns, b / rows)


def diary_page(kit):
    """Folha arrancada, deitada, com as pontas um pouco levantadas."""
    sheet(kit, lambda u, v: Vector(((u - .5) * .158, (v - .5) * .22, .002 + .016 * (abs(u - .45) * 1.7) ** 3 + .010 * max(0, u + v - 1.45) ** 1.5 + .0015 * math.sin(v * 9))))


def diary_book(kit):
    """Caderno aberto: à esquerda a capa por dentro, no meio os tocos das folhas."""
    for s in (-1, 1):
        kit.box("Wine", (s * .084, 0, .003), (.166, .236, .005), .002)
        kit.box("Wax", (s * .082, 0, .009 if s > 0 else .0065), (.150, .216, .009 if s > 0 else .003), .001)
    kit.box("Wine", (0, 0, .004), (.012, .236, .007), .002)
    sheet(kit, lambda u, v: Vector((.004 + u * .152, (v - .5) * .218, .0150 + .008 * math.sin(min(u * 2.2, 1) * math.pi))), 14, 4)
    for i in range(9):  # folhas arrancadas
        y = -.108
        lean = -.4 + i * .1
        while y < .100:
            step = kit.rng.uniform(.010, .026)
            tall = kit.rng.uniform(.006, .017)
            middle = Vector((-.003 + math.sin(lean) * tall / 2, y + step / 2, .010 + math.cos(lean) * tall / 2))
            kit.box("Wax", middle, (.0007, step, tall), 0, (kit.rng.uniform(-.1, .1), lean, 0))
            y += step


def night_lamp(kit):
    """Luminária de papel de cabeceira. "Glow" é o papel, aceso pelo jogo."""
    kit.loft("Wood", [slab(0, 0, w, w, .006, z) for w, z in ((.056, 0), (.060, .003), (.060, .014), (.056, .017))])
    kit.box("Glow", (0, 0, .095), (.088, .088, .150), .002)
    for x in (-1, 1):
        for y in (-1, 1):
            kit.box("Wood", (x * .047, y * .047, .095), (.008, .008, .165), .001)
    for z in (.022, .095, .172):
        for s in (-1, 1):
            kit.box("Wood", (0, s * .047, z), (.094, .005, .006), .001)
            kit.box("Wood", (s * .047, 0, z), (.005, .094, .006), .001)
    kit.tube("Iron", [(-.03, 0, .176), (-.026, 0, .20), (0, 0, .215), (.026, 0, .20), (.03, 0, .176)], .0022, 6)


def materials():
    made = {}
    for name, color in (("Page", (.62, .58, .48)), ("Glow", (.8, .7, .5))):
        made[name] = bpy.data.materials.new(name)
        made[name].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*color, 1)
    return made


if __name__ == "__main__":
    for draw in (diary, cabana, lenco, ultima, achou, luz, convite):
        draw()
    main([diary_page, diary_book, night_lamp], {"diary_page": (.45, .0), "diary_book": (.55, .02), "night_lamp": (.5, .09)}, materials)
