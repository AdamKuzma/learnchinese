"""Village street furniture and small businesses, drawn at native 24px scale.

Coordinates are inclusive. The last row is the ground plane; projecting eaves
and swinging tassels don't change the position of the feet between frames.
"""

from PIL import Image, ImageDraw


INK = "#382f39"
PINE = "#25484a"
CREAM = "#fff0bb"
WHITE = "#fff9de"
SHADOW = (38, 39, 50, 72)
DEEP = (33, 29, 45, 108)
WATER = (18, 61, 77, 108)

# Shadow, body, lit face, glint. Keep the shaded faces cool, even on brass.
OAK = ("#754333", "#b96a3e", "#e8aa61", "#ffce80")
ELM = ("#58333a", "#874636", "#c37443", "#f5af60")
CANE = ("#754a32", "#b88740", "#edc66a", "#ffea99")
BAMBOO = ("#575438", "#909044", "#cbbe57", "#f5e07b")
TEAK = ("#462f39", "#6a3a38", "#9d5340", "#d17f4e")
RED = ("#822c35", "#ca3f2c", "#f86838", "#ffab54")
WINE = ("#632d42", "#a4333c", "#e95745", "#ff9660")
GOLD = ("#a95727", "#e58c29", "#ffc64b", "#ffeb89")
JADE = ("#22464a", "#27706a", "#49a586", "#8bd3a2")
BLUE = ("#293e62", "#3e6294", "#629bbb", "#99d4d8")
SLATE = ("#292d41", "#394357", "#54667a", "#85989b")
STONE = ("#504752", "#797079", "#a49a91", "#d7ccb0")
PAPER = ("#a46c48", "#d79859", "#f5cc85", "#ffedb1")
CHINA = ("#596179", "#93a9ae", "#deeadb", "#fffadc")
LEAF = ("#25484a", "#48794b", "#76a547", "#aed45b")
LOTUS = ("#7c3957", "#ce6072", "#fb9587", "#ffcd9f")
POOL = ("#1a505c", "#287886", "#56b9b7", "#a1e2d3")


class Pixel:
    def __init__(self, w, h):
        self.im = Image.new("RGBA", (w, h))
        self.d = ImageDraw.Draw(self.im)

    def box(self, x, y, r, b, fill, edge=None):
        self.d.rectangle((x, y, r, b), fill, edge)

    def oval(self, x, y, r, b, fill, edge=None):
        self.d.ellipse((x, y, r, b), fill, edge)

    def line(self, color, *xy):
        self.d.line(xy, color)

    def poly(self, fill, edge, *xy):
        self.d.polygon(xy, fill, edge)

    def dots(self, color, *xy):
        self.d.point(xy, color)

    def shadow(self, x, y, r, b):
        self.oval(x, y, r, b, SHADOW)
        self.oval(x + 3, y + 1, r - 2, b - 1, DEEP)

    def post(self, x, y, b, wood=ELM, w=5):
        a, m, l, _ = wood
        self.box(x, y, x + w - 1, b, a, INK)
        self.box(x + 1, y + 1, x + w - 3, b - 1, m)
        self.line(l, x + 1, y + 1, x + 1, b - 2)
        for t in range(y + 4, b - 2, 9):
            self.line(a, x + 2, t, x + 2, t + 1)
        if wood in (CANE, BAMBOO):
            for t in range(y + 6, b - 1, 10):
                self.line(a, x + 1, t, x + w - 2, t)
                self.line(l, x + 1, t + 1, x + w - 3, t + 1)

    def board(self, x, y, r, b, wood=OAK):
        a, m, l, hi = wood
        self.box(x, y, r, b, a, INK)
        self.box(x + 1, y + 1, r - 2, b - 2, m)
        self.line(l, x + 1, y + 1, r - 2, y + 1)
        self.line(hi, x + 1, y + 1, x + 3, y + 1)
        if b - y >= 5:
            for u in range(x + 3 + (y % 5), r - 5, 11):
                self.line(a, u, b - 2, u + 3, b - 2)
                self.dots(l, u + 2, y + 2, u + 4, b - 2)

    def nail(self, x, y):
        self.box(x, y, x + 1, y + 1, TEAK[0])
        self.dots(CREAM, x, y)

    def stamp(self, x, y, text, color):
        # Seven-pixel brush lettering, independent of installed fonts.
        for row, bits in enumerate(GLYPHS[text]):
            for col in range(7):
                if bits & (64 >> col):
                    self.dots(color, x + col, y + row)


GLYPHS = {
    "茶": (0x14, 0x7f, 0x14, 0x22, 0x5d, 0x08, 0x2a),
    "酒": (0x5f, 0x0a, 0x5f, 0x1b, 0x15, 0x31, 0x5f),
    "市": (0x08, 0x7f, 0x08, 0x3e, 0x2a, 0x2e, 0x08),
    "井": (0x14, 0x7f, 0x14, 0x14, 0x7f, 0x14, 0x24),
    "米": (0x2a, 0x1c, 0x08, 0x7f, 0x1c, 0x2a, 0x49),
    "山": (0x08, 0x08, 0x49, 0x49, 0x49, 0x49, 0x7f),
}


def roof(p, x, y, w, tile=SLATE):
    """A shallow tiled canopy with lifted ends, roll tiles and a ridge."""
    r = x + w - 1
    a, m, l, hi = tile
    p.board(x + 3, y + 9, r - 3, y + 14, TEAK)
    p.poly(m, INK, x, y + 5, x + 5, y + 6, x + 10, y + 1,
           r - 10, y + 1, r - 5, y + 6, r, y + 5, r - 2, y + 10,
           r - 7, y + 12, x + 7, y + 12, x + 2, y + 10)
    for u in range(x + 7, r - 6, 4):
        dx = 2 if u < x + w // 3 else -2 if u > r - w // 3 else 0
        p.line(a, u + dx + 1, y + 3, u + 1, y + 10)
        p.line(l, u + dx, y + 3, u, y + 10)
        p.dots(hi, u, y + 8, u + 1, y + 6)
        p.oval(u - 1, y + 9, u + 2, y + 12, l, a)
        p.dots(hi, u, y + 10)
    for tip, d in ((x, 1), (r, -1)):
        p.line(l, tip + d, y + 7, tip + 6*d, y + 9)
        p.line(hi, tip + 2*d, y + 7, tip + 4*d, y + 7)
        p.box(tip + 5*d - 1, y + 12, tip + 5*d + 1, y + 14, RED[0], INK)
        p.dots(GOLD[2], tip + 5*d, y + 13)
    p.box(x + 7, y + 1, r - 7, y + 4, m, INK)
    p.line(l, x + 8, y + 2, r - 9, y + 2)
    for u in (x + 7, r - 7):
        p.oval(u - 2, y, u + 2, y + 4, l, a)
        p.dots(hi, u - 1, y + 1)


def bench(wood, back=True):
    p = Pixel(46, 26)
    p.shadow(0, 16, 45, 25)
    for x in (6, 35):
        p.post(x, 1 if back else 10, 19, wood)
        p.post(x - 2 if x == 6 else x + 2, 16, 24, wood, 6)
    if back:
        for y in (2, 7):
            p.board(3, y, 42, y + 5, wood)
            for x in (7, 37):
                p.nail(x, y + 2)
        if wood == WINE:
            for x in (15, 22, 29):
                p.poly(GOLD[1], None, x, 4, x + 3, 7, x, 10, x - 3, 7)
                p.dots(CREAM, x, 6, x - 1, 7)
                p.dots(WINE[0], x, 7)
    for i in range(3):
        y = 12 + 2*i
        p.box(4 - i, y, 41 + i, y + 2, wood[2], wood[0])
        p.line(wood[3], 5 - i, y + 1, 12 + i, y + 1)
        p.line(wood[1], 26 - i*5, y + 1, 30 - i*5, y + 1)
    p.board(2, 18, 43, 21, wood)
    for x in (6, 38):
        p.dots(INK, x, 20)
        if back:
            p.post(x - 1, 12, 18, wood, 4)
            p.board(x - 2, 11, x + 3, 14, wood)
    return p.im


def stone_seat(round_seat):
    w = 18 if round_seat else 40
    p = Pixel(w, 17)
    p.shadow(0, 9, w - 1, 16)
    for u in ([8] if round_seat else [8, 31]):
        p.board(u - 5, 11, u + 5, 15, STONE)
        p.post(u - 3, 6, 13, STONE, 7)
    if round_seat:
        p.oval(1, 4, 15, 11, STONE[1], INK)
        p.oval(1, 1, 15, 8, STONE[2], INK)
        p.line(STONE[3], 3, 5, 5, 3, 10, 3)
    else:
        p.board(1, 5, 38, 9, STONE)
        p.poly(STONE[2], INK, 4, 1, 35, 1, 38, 6, 1, 6)
        p.line(STONE[3], 3, 5, 5, 2, 33, 2)
        p.line(STONE[1], 29, 2, 27, 4, 28, 5)
        p.dots(LEAF[1], 4, 6, 5, 6, 6, 7, 36, 7)
    p.dots(STONE[1], 10, 5, 6, 4, 12, 4)
    return p.im


def chair(kind):
    p = Pixel(20, 27)
    p.shadow(0, 17, 19, 26)
    for x in (2, 13):
        p.post(x, 10, 22)
        p.post(x, 18, 25)

    def back(y):
        for u in (2, 13):
            p.post(u, y, y + 13)
        p.post(8, y + 2, y + 12, OAK, 4)
        p.board(1, y + 1, 18, y + 5)
        p.line(CANE[2], 6, y + 3, 13, y + 3)
        p.dots(INK, 4, y + 3, 15, y + 3)

    if kind == "front":
        back(1)
    p.board(1, 15, 18, 20)
    p.box(1, 12, 18, 17, CANE[2], INK)
    for y in (13, 15):
        for x in range(3, 17, 3):
            p.dots(CANE[1], x, y, x + 1, y + 1)
    if kind == "back":
        back(6)
    if kind in ("left", "right"):
        x = 13 if kind == "left" else 2
        p.post(x, 3, 19)
        p.board(x - 1, 2, x + 5, 6)
        p.line(ELM[2], x + 4, 7, x + 4, 15)
        p.nail(x + 1, 4)
    if kind == "stool":
        return p.im.crop((0, 11, 20, 27))
    return p.im


def tea(p, x, y):
    p.oval(x - 6, y - 1, x + 7, y + 2, ELM[0])
    p.oval(x + 2, y - 6, x + 7, y - 1, None, INK)
    p.poly(JADE[2], INK, x - 2, y, x - 7, y - 5, x - 4, y - 5,
           x - 3, y - 4, x + 3, y - 4, x + 3, y)
    p.oval(x - 4, y - 6, x + 4, y + 1, JADE[1], INK)
    p.oval(x - 3, y - 7, x + 3, y - 4, JADE[2], PINE)
    p.line(GOLD[2], x - 1, y - 7, x, y - 7)
    p.dots(WHITE, x - 2, y - 3, x - 1, y - 4)
    for dx, dy in ((-10, 1), (8, 3)):
        p.oval(x + dx - 2, y + dy - 2, x + dx + 2, y + dy + 1, CHINA[2], INK)
        p.line(OAK[1], x + dx - 1, y + dy - 1, x + dx + 1, y + dy - 1)


def table(setting):
    p = Pixel(42, 30)
    p.shadow(0, 18, 41, 29)
    if setting == "go":
        p.oval(10, 17, 31, 27, STONE[1], INK)
        p.oval(10, 15, 31, 24, STONE[2], INK)
        p.post(14, 10, 23, STONE, 14)
        p.box(17, 18, 23, 21, STONE[1])
        p.oval(1, 5, 40, 19, STONE[1], INK)
        p.oval(1, 1, 40, 16, STONE[2], INK)
        p.box(11, 3, 30, 14, CANE[1], INK)
        p.box(12, 4, 29, 12, CANE[2])
        for x in range(12, 30, 3):
            p.line(CANE[1], x, 4, x, 12)
        for y in range(4, 13, 2):
            p.line(CANE[1], 12, y, 29, y)
        for x, y in ((15, 6), (21, 10), (18, 8), (24, 8)):
            p.box(x, y - 1, x + 1, y, INK)
            p.box(x, y + 1, x + 1, y + 2, WHITE)
        for x, c in ((7, INK), (34, WHITE)):
            p.oval(x - 3, 6, x + 3, 11, ELM[1], INK)
            p.oval(x - 2, 6, x + 2, 9, c, ELM[0])
    else:
        for x in (4, 32):
            p.post(x, 12, 23, TEAK, 6)
            p.post(x, 17, 28, ELM, 6)
        p.board(2, 15, 39, 21, ELM)
        p.poly(OAK[2], INK, 4, 5, 37, 5, 40, 17, 1, 17)
        for i in range(3):
            y = 6 + i*4
            p.line(OAK[3], 5 - i, y, 22 + i, y)
            p.line(OAK[1], 4 - i, y + 2, 37 + i, y + 2)
            p.line(OAK[1], 12 + 5*i, y + 1, 15 + 5*i, y + 1)
        if setting == "tea":
            p.box(13, 5, 28, 23, RED[0], INK)
            p.box(14, 6, 27, 16, WINE[2])
            p.box(14, 17, 27, 21, WINE[1])
            p.line(GOLD[2], 14, 20, 27, 20)
            for x in range(14, 28, 2):
                p.line(GOLD[1], x, 22, x, 23)
            tea(p, 21, 11)
    return p.im


def mailbox(wood):
    p = Pixel(26, 35)
    p.shadow(2, 28, 24, 34)
    p.board(6, 28, 19, 33, STONE)
    p.post(9, 12, 31, ELM, 8)
    p.board(6, 18, 19, 22, TEAK)
    p.board(4, 6, 20, 19, wood)
    p.box(6, 9, 18, 18, wood[1], wood[0])
    p.box(7, 10, 17, 11, INK)
    p.line(wood[3], 7, 12, 16, 12)
    p.box(9, 14, 15, 17, CREAM)
    p.line(PAPER[0], 9, 14, 12, 16, 15, 14)
    p.poly(ELM[1], INK, 1, 8, 6, 2, 18, 2, 23, 8)
    for u in range(6, 19, 4):
        p.line(ELM[2], u, 3, u - 2, 6)
    p.line(OAK[2], 3, 7, 21, 7)
    p.box(20, 4, 22, 14, GOLD[1], INK)
    p.box(20, 2, 25, 6, RED[1], INK)
    p.line(RED[3], 21, 3, 23, 3)
    return p.im


def postbox():
    p = Pixel(23, 36)
    p.shadow(1, 29, 22, 35)
    for w, y, b, c in ((8, 27, 33, SLATE), (7, 5, 29, JADE), (9, 4, 8, JADE)):
        p.box(11 - w, y, 11 + w, b, c[0], INK)
        p.box(12 - w, y + 1, 9 + w, b - 1, c[1])
        p.line(c[2], 13 - w, y + 1, 13 - w, b - 1)
        p.line(c[3], 13 - w, y + 1, 16 - w, y + 1)
    p.oval(2, 1, 20, 6, JADE[2], INK)
    p.line(JADE[3], 5, 4, 8, 2, 13, 2)
    p.box(6, 9, 16, 12, INK, GOLD[1])
    p.box(7, 15, 15, 26, JADE[1], PINE)
    p.box(8, 17, 14, 21, CREAM)
    p.line(GOLD[0], 8, 17, 11, 19, 14, 17)
    p.dots(GOLD[2], 13, 23, 13, 24)
    return p.im


def notice(style):
    p = Pixel(52, 46)
    p.shadow(2, 39, 50, 45)
    for x in (8, 38):
        p.post(x, 5, 43, ELM, 6)
        p.board(x - 1, 39, x + 6, 44, STONE)
    p.board(5, 11, 46, 35, TEAK)
    for y in range(14, 33, 6):
        p.board(7, y, 44, y + 6, ELM)
    for u in (6, 43):
        p.nail(u, 32)
    if style != "empty":
        for x, y, w, h, paper in ((8, 16, 11, 13, PAPER), (31, 17, 11, 15, WINE),
                                  (19, 19, 13, 14, CHINA), (29, 23, 7, 8, PAPER)):
            p.box(x + 1, y + 1, x + w, y + h, TEAK[0])
            p.box(x, y, x + w - 1, y + h - 1, paper[3], paper[1])
            p.box(x + 2, y + 3, x + w - 3, y + 3, WINE[1])
            p.dots(INK, x + w // 2, y + 1)
            for i in range(5, h - 2, 2):
                p.line(STONE[1], x + 2, y + i, x + w - 4 + i % 3, y + i)
            p.box(x + w - 4, y + h - 4, x + w - 3, y + h - 3, RED[1])
    if style == "rustic":
        p.board(4, 9, 47, 14)
        for x in (9, 39):
            p.nail(x, 11)
        return p.im.crop((0, 5, 52, 46))
    roof(p, 0, 0, 52)
    return p.im


def sign(kind):
    p = Pixel(38, 39)
    p.shadow(9, 32, 30, 38)
    p.post(16, 1, 37, ELM, 6)
    p.board(15, 31, 22, 36, STONE)
    if kind == "market":
        p.board(9, 4, 28, 21, TEAK)
        p.box(11, 6, 26, 19, WINE[1], GOLD[1])
        p.stamp(15, 9, "市", CREAM)
        p.board(7, 2, 30, 6)
        for x in (11, 26):
            p.line(RED[1], x, 22, x, 26)
            p.dots(GOLD[2], x, 23)
        return p.im.crop((6, 0, 32, 39))
    for j in range(2 if kind == "fork" else 1):
        left = j == 1 or kind == "left"
        y = 5 + j*11
        wood = JADE if left else OAK
        panel = Pixel(38, 11)
        panel.poly(wood[1], INK, 7, 0, 30, 0, 36, 5, 30, 10, 7, 10)
        panel.line(wood[2], 8, 1, 30, 1, 34, 5)
        panel.line(wood[0], 8, 9, 30, 9, 33, 6)
        panel.line(CREAM, 22, 5, 30, 5)
        panel.line(CREAM, 28, 3, 30, 5, 28, 7)
        panel.poly(wood[3], None, 9, 7, 12, 3, 14, 5, 15, 4, 17, 7)
        panel.nail(18, 3)
        panel.nail(18, 7)
        face = panel.im.transpose(Image.Transpose.FLIP_LEFT_RIGHT) if left else panel.im
        p.im.alpha_composite(face, (0, y))
    return p.im


def menu():
    p = Pixel(24, 27)
    p.shadow(0, 20, 23, 26)
    for x in (3, 16):
        p.post(x, 1, 21)
        p.post(x - 1, 8, 25, OAK)
    p.board(1, 3, 20, 21)
    p.box(3, 5, 18, 18, PINE, TEAK[0])
    p.stamp(7, 6, "茶", CREAM)
    for y in (15, 17):
        p.line(JADE[3], 5, y, 11, y)
        p.line(GOLD[2], 14, y, 16, y)
    for x in (3, 17):
        p.nail(x, 3)
    return p.im


def lantern(p, x, y, color, t, text=None):
    """Suspend a paper lantern from x,y. The tassel lags behind the ribs."""
    drift = (0, 1, 0, -1)[t]
    tail = (-1, 0, 1, 0)[t]
    a, m, l, hi = color
    p.line(INK, x, y, x + drift, y + 5)
    x += drift
    y += 5
    p.box(x - 4, y - 2, x + 4, y + 1, GOLD[1], INK)
    if text:
        p.oval(x - 6, y, x + 6, y + 17, a, INK)
        p.box(x - 6, y + 3, x + 6, y + 14, m, INK)
        p.box(x - 5, y + 2, x + 4, y + 14, l)
        p.box(x - 4, y + 1, x + 2, y + 15, hi)
        for j in (2, 4, 13, 15):
            p.line(m, x - 5, y + j, x + 5, y + j)
        p.stamp(x - 3, y + 5, text, RED[0])
        y += 17
    else:
        p.oval(x - 8, y, x + 8, y + 13, a, INK)
        p.oval(x - 7, y + 1, x + 6, y + 11, m)
        p.oval(x - 5, y + 1, x + 3, y + 10, l)
        for dx in (-1, 1):
            p.line(a, x + 3*dx, y + 1, x + 5*dx, y + 4,
                   x + 5*dx, y + 9, x + 3*dx, y + 12)
            p.line(m, x + dx, y + 1, x + 2*dx, y + 5,
                   x + 2*dx, y + 9, x + dx, y + 11)
        p.line(hi, x - 4, y + 4, x - 4, y + 7)
        p.line(CREAM if t == 1 else hi, x - 1, y + 3, x - 1, y + 6)
        p.dots(WHITE, x - 4, y + 4, x, y + 3)
        y += 13
    p.box(x - 4, y - 1, x + 4, y + 2, GOLD[1], INK)
    p.line(GOLD[3], x - 3, y, x + 2, y)
    p.line(INK, x, y + 2, x + tail, y + 5)
    x += tail
    p.oval(x - 1, y + 3, x + 1, y + 5, GOLD[2], GOLD[0])
    p.line(RED[0], x + 1, y + 5, x + drift + 1, y + 9)
    p.line(RED[2], x, y + 6, x + drift, y + 8)
    p.line(RED[1], x - 1, y + 5, x + drift - 1, y + 9)


def pendant(t, color, text=None):
    p = Pixel(20, 32 if text else 28)
    lantern(p, 10, 0, color, t, text)
    return p.im


def string_lights(t):
    p = Pixel(72, 36)
    p.line(INK, 0, 0, 14, 5, 29, 8, 42, 8, 57, 5, 71, 0)
    for i, (x, y) in enumerate(((11, 4), (36, 8), (60, 4))):
        lantern(p, x, y, GOLD if i == 1 else RED, (t + i) % 4)
    for x in (22, 49):
        p.poly(RED[1], RED[0], x - 3, 7, x + 3, 7, x, 14)
        p.dots(GOLD[2], x, 9, x, 10)
    return p.im


def lantern_post(t, double):
    p = Pixel(54, 63)
    p.shadow(15, 55, 40, 62)
    p.board(19, 55, 34, 61, STONE)
    p.post(21, 47, 58, STONE, 12)
    p.post(23, 3, 52, ELM, 8)
    for y in (9, 38, 47):
        p.board(22, y, 31, y + 3, TEAK)
        p.line(GOLD[1], 23, y + 1, 29, y + 1)
    for side in ((-1, 1) if double else (-1,)):
        edge = 26 + side*14
        p.poly(ELM[1], INK, 26, 22, edge, 9, edge, 6, 26, 16)
        p.line(OAK[2], 26, 17, edge, 7)
        lantern(p, 27 + side*16, 9, RED, t)
    p.board(4, 5, 49 if double else 34, 10, ELM)
    p.board(20, 2, 33, 6, SLATE)
    p.oval(24, 0, 29, 4, GOLD[1], INK)
    p.dots(GOLD[3], 25, 1, 26, 1)
    for u in (9, 25, 41) if double else (9, 25):
        p.nail(u, 7)
    return p.im


def lamp(style):
    h = {"street": 56, "stone": 32, "path": 21}[style]
    p = Pixel(24, h)
    p.shadow(2, h - 7, 22, h - 1)
    stone = style == "stone"
    c = STONE if stone else SLATE
    p.board(4, h - 7, 19, h - 2, c)
    if style != "path":
        p.post(8, h - 14, h - 5, c, 8)
        p.post(9, 16, h - 9, c if stone else JADE, 6)
    if style == "street":
        p.board(7, 22, 16, 26, JADE)
        p.oval(3, 16, 20, 23, None, PINE)
        p.line(GOLD[1], 8, 24, 14, 24)
    p.board(4, 15, 19, 19, c)
    p.box(5, 6, 18, 16, GOLD[1], INK)
    p.box(7, 8, 16, 14, GOLD[2])
    p.box(8, 9, 14, 13, CREAM)
    p.box(10, 10, 13, 13, WHITE)
    for u in (7, 16):
        p.line(c[0], u, 7, u, 15)
    p.poly(c[1], INK, 1, 8, 7, 4, 9, 2, 14, 2, 16, 4, 22, 8, 21, 9, 2, 9)
    p.line(c[2], 4, 7, 10, 3, 13, 3)
    p.line(c[2], 9, 7, 11, 4)
    p.line(c[3], 4, 8, 11, 8)
    p.oval(9, 0, 14, 4, c[2], INK)
    p.dots(c[3], 10, 1)
    if stone:
        p.dots(LEAF[1], 3, 8, 4, 9, 6, 8, 5, 9, 5, 10, 14, 17, 15, 17)
        p.dots(LEAF[2], 4, 8, 5, 8, 7, 8)
    return p.im


def fire(t, brazier):
    p = Pixel(32, 32)
    p.shadow(0, 23, 31, 31)
    if brazier:
        for x in (7, 20):
            p.post(x, 20, 30, SLATE)
        p.poly(SLATE[1], INK, 3, 16, 28, 16, 23, 26, 8, 26)
        p.board(2, 16, 29, 20, SLATE)
        p.line(GOLD[1], 8, 22, 23, 22)
        for x in range(10, 23, 3):
            p.dots(RED[2], x, 24)
        p.oval(4, 13, 27, 18, RED[0], INK)
    else:
        p.oval(2, 17, 29, 29, TEAK[0], INK)
        for x, y in ((10, 18), (17, 17), (23, 18), (27, 22), (26, 26),
                     (21, 28), (13, 29), (6, 27), (4, 22)):
            p.oval(x - 3, y - 2, x + 3, y + 2, STONE[1], INK)
            p.line(STONE[2], x - 2, y, x - 1, y - 1, x + 1, y - 1)
        for x, dx in ((6, 1), (25, -1)):
            p.poly(ELM[1], INK, x, 22, x + dx*15, 17, x + dx*15, 21, x, 26)
            p.oval(x - 2, 21, x + 2, 26, OAK[2], INK)
            p.line(ELM[1], x, 23, x, 24)
    if t is not None:
        y = 17 if brazier else 23
        x = (15, 17, 19, 16)[t]
        tip = y - (13, 16, 12, 14)[t]
        p.poly(RED[1], RED[0], 8, y, 6, y - 5, 9, y - 11, 11, y - 7,
               x, tip + 3, x - 2, tip, x + 3, tip + 3, 20, y - 7,
               23, y - 11, 24, y - 4, 22, y, 16, y + 2)
        p.poly(GOLD[1], None, 9, y, 8, y - 6, 12, y - 4, x + 1, tip + 4,
               18, y - 6, 21, y - 4, 22, y - 7, 22, y - 1, 17, y + 1)
        p.poly(GOLD[3], None, 10, y, 11, y - 3, 14, y - 2, x, y - 8,
               18, y - 3, 20, y - 4, 19, y, 16, y + 1)
        p.oval(13, y - 3, 17, y, WHITE)
        for i in range(3):
            u = 8 + (i*7 + t) % 16
            v = y - 10 - (t*2 + i*3) % 8
            p.dots(GOLD[2], u, v)
    return p.im


def produce(p, x, y, kind):
    if kind == "fish":
        for i in range(3):
            v = y - 4 + i*3
            p.poly(POOL[2], PINE, x - 6, v - 2, x - 2, v - 1, x + 4, v - 2,
                   x + 6, v, x + 4, v + 1, x - 2, v + 1, x - 6, v + 2)
            p.line(CHINA[2], x - 1, v, x + 3, v)
            p.dots(INK, x + 4, v - 1)
        return
    c = {"apple": RED, "orange": GOLD, "greens": LEAF,
         "peach": LOTUS, "bao": PAPER, "pear": BAMBOO}[kind]
    for dx, dy in ((-3, -4), (2, -4), (-5, -1), (0, -1), (5, -1),
                   (-3, 2), (2, 2)):
        u, v = x + dx, y + dy
        p.oval(u - 2, v - 2, u + 2, v + 2, c[2] if kind == "bao" else c[1], c[0])
        p.oval(u - 1, v - 1, u + 1, v + 1, c[3] if kind == "bao" else c[2])
        p.dots(c[3], u - 1, v)
        if kind == "greens":
            p.line(c[3], u - 2, v - 2, u, v)
            p.dots(c[3], u + 1, v - 1, u + 2, v - 2)
        elif kind == "bao":
            p.dots(WHITE, u, v - 2, u - 1, v - 1)
            p.dots(c[1], u, v - 1)
        elif (dx + dy) % 3:
            p.dots(LEAF[1], u, v - 2, u + 1, v - 3)


def weave(p, x, y, w, h):
    for i in range(0, h, 2):
        p.line(CANE[0], x, y + i, x + w - 1, y + i)
        for u in range(x + i % 4, x + w - 1, 4):
            p.line(CANE[2], u, y + i, u + 1, y + i)


def basket(p, x, y, kind, handle=False):
    # y is the base of the basket.
    if handle:
        p.oval(x - 8, y - 21, x + 8, y - 4, None, INK)
        p.oval(x - 7, y - 20, x + 7, y - 4, None, CANE[2])
        p.oval(x - 6, y - 19, x + 6, y - 4, None, CANE[0])
    p.poly(CANE[1], INK, x - 10, y - 10, x + 10, y - 10, x + 7, y - 1,
           x + 4, y, x - 4, y, x - 7, y - 1)
    weave(p, x - 6, y - 5, 13, 4)
    p.oval(x - 10, y - 14, x + 10, y - 6, CANE[2], INK)
    p.oval(x - 8, y - 13, x + 8, y - 8, ELM[0], CANE[0])
    if kind:
        produce(p, x, y - 12, kind)
    p.line(CANE[3], x - 8, y - 9, x - 5, y - 7, x + 4, y - 7)
    p.line(CANE[0], x + 5, y - 7, x + 8, y - 8)


def basket_sprite(kind):
    p = Pixel(24, 24)
    p.shadow(1, 18, 23, 23)
    basket(p, 12, 22, kind, kind in (None, "apple", "peach"))
    return p.im


def yoke():
    p = Pixel(52, 29)
    p.shadow(0, 21, 51, 28)
    for x, kind in ((11, "orange"), (40, "greens")):
        basket(p, x, 26, kind)
        for dx in (-9, 9):
            p.line(ELM[0], x, 4, x + dx, 17)
            p.line(CANE[2], x + 1, 4, x + dx + 1, 17)
    for i, c in enumerate((INK, CANE[2], CANE[1], ELM[0])):
        p.line(c, 5, i + 5, 18, i + 1, 33, i + 1, 46, i + 5)
    for x in (10, 40):
        p.box(x - 1, 2, x + 1, 7, RED[1], RED[0])
    return p.im


def barrel(top):
    p = Pixel(24, 28)
    p.shadow(0, 22, 23, 27)
    p.poly(ELM[1], INK, 2, 5, 21, 5, 22, 12, 21, 23, 18, 26, 5, 26, 2, 23, 1, 12)
    p.box(4, 6, 16, 24, OAK[1])
    for x in (4, 7, 11, 15, 18):
        dx = 1 if x < 10 else -1
        p.line(OAK[0], x + dx, 6, x, 11, x, 19, x + dx, 24)
        p.line(OAK[2] if x < 13 else ELM[2], x + 1, 10, x + 1, 18)
        p.dots(ELM[1], x + 2, x % 4 + 14)
    for y in (9, 20):
        p.poly(SLATE[1], INK, 1, y - 2, 6, y, 17, y, 22, y - 2, 22, y + 1,
               17, y + 3, 6, y + 3, 1, y + 1)
        p.line(STONE[2], 3, y, 7, y + 1, 12, y + 1)
        p.dots(CHINA[3], 6, y + 1)
    p.oval(2, 1, 21, 9, OAK[2], INK)
    p.oval(4, 2, 19, 7, ELM[0])
    if top == "water":
        p.oval(5, 3, 18, 7, POOL[1])
        p.line(POOL[2], 6, 6, 13, 6)
        p.dots(WHITE, 8, 5, 9, 5, 15, 4)
    if top == "lid":
        p.oval(4, 2, 19, 7, OAK[2], OAK[0])
        for x in (6, 10, 14):
            p.line(OAK[1], x, 6, x + 2, 3)
        p.dots(ELM[0], 14, 4, 15, 4, 14, 5)
    if top == "rice":
        p.oval(5, 2, 18, 7, CREAM)
        p.oval(8, 1, 14, 5, WHITE)
        p.dots(PAPER[1], 7, 5, 11, 6, 14, 5, 12, 3, 16, 4)
        p.box(7, 12, 15, 20, PAPER[3], OAK[0])
        p.stamp(8, 13, "米", ELM[0])
    return p.im


def crate(p, x, y):
    p.board(x, y + 4, x + 22, y + 21, ELM)
    for i in range(3):
        p.board(x + 1, y + 6 + i*4, x + 21, y + 10 + i*4)
    p.poly(OAK[2], INK, x, y + 5, x + 3, y, x + 19, y, x + 22, y + 5)
    for i in (5, 10, 15):
        p.line(OAK[1], x + i, y + 4, x + i + 2, y + 1)
    for i in (0, 18):
        p.post(x + i, y + 5, y + 21, OAK)
    for left in (True, False):
        u, d = (x + 2, 1) if left else (x + 20, -1)
        for j, c in enumerate((ELM[0], OAK[2], OAK[1], OAK[0])):
            p.line(c, u, y + 5 + j, u + d*16, y + 17 + j)
    for i in (5, 18):
        p.board(x, y + i, x + 22, y + i + 3)
        for j in (2, 19):
            p.nail(x + j, y + i + 1)


def crates(stack):
    w, h = (48, 44) if stack else (25, 24)
    p = Pixel(w, h)
    p.shadow(0, h - 8, w - 1, h - 1)
    crate(p, 1, h - 23)
    if stack:
        crate(p, 24, h - 23)
        crate(p, 12, 2)
    return p.im


def tray(p, x, y, kind):
    p.box(x - 9, y - 10, x + 9, y - 2, TEAK[0], INK)
    for dx in (-9, 7):
        p.box(x + dx, y - 11, x + dx + 2, y - 2, OAK[1], INK)
    if kind:
        produce(p, x, y - 8, kind)
    p.board(x - 9, y - 5, x + 9, y)
    p.line(ELM[0], x - 3, y - 3, x + 3, y - 3)
    for u in (x - 7, x + 6):
        p.nail(u, y - 3)


def produce_crate(kind):
    p = Pixel(22, 19)
    p.shadow(0, 13, 21, 18)
    tray(p, 11, 17, kind)
    return p.im


def pot(p, x, y, color, detail):
    """Glazed storage crock. y is the foot ring."""
    a, m, l, hi = color
    p.box(x - 5, y - 3, x + 5, y, a, INK)
    p.oval(x - 9, y - 18, x + 9, y - 1, a, INK)
    p.oval(x - 8, y - 17, x + 6, y - 3, m)
    p.oval(x - 7, y - 17, x + 3, y - 5, l)
    p.line(hi, x - 6, y - 12, x - 5, y - 14, x - 3, y - 15)
    p.dots(WHITE, x - 5, y - 13, x - 4, y - 14, x - 6, y - 10)
    p.box(x - 5, y - 19, x + 5, y - 16, m, a)
    p.oval(x - 6, y - 21, x + 6, y - 17, l, INK)
    p.oval(x - 4, y - 20, x + 4, y - 18, TEAK[0])
    p.line(hi, x - 4, y - 18, x - 1, y - 18)
    if detail == "wine":
        p.poly(RED[1], RED[0], x - 7, y - 18, x - 5, y - 22, x + 5, y - 22,
               x + 7, y - 17, x + 3, y - 18, x + 1, y - 16, x - 2, y - 18)
        p.line(GOLD[2], x - 4, y - 20, x + 4, y - 20)
        p.poly(RED[2], RED[0], x, y - 15, x + 6, y - 9, x, y - 3, x - 6, y - 9)
        p.stamp(x - 3, y - 12, "酒", INK)
    elif detail == "lotus":
        p.line(BLUE[1], x - 8, y - 11, x - 3, y - 8, x + 3, y - 8, x + 8, y - 11)
        p.line(BLUE[0], x - 6, y - 5, x, y - 4, x + 6, y - 5)
        for i in (-4, 0, 4):
            v = y - 12 + (i != 0)*2
            p.oval(x + i - 1, v - 2, x + i + 1, v + 2, BLUE[2], BLUE[1])
        p.line(BLUE[1], x - 5, y - 17, x + 5, y - 17)
    else:
        p.line(GOLD[1], x - 7, y - 7, x - 3, y - 6, x + 3, y - 6, x + 7, y - 7)
        p.line(GOLD[2], x - 5, y - 16, x + 4, y - 16)


def jar(color, detail):
    p = Pixel(22, 25)
    p.shadow(0, 18, 21, 24)
    pot(p, 11, 23, color, detail)
    return p.im


def steamer(p, x, y, count):
    for i in range(count):
        b = y - 5*i
        p.oval(x - 9, b - 6, x + 9, b, CANE[1], INK)
        p.box(x - 9, b - 7, x + 9, b - 3, CANE[1], INK)
        p.box(x - 8, b - 6, x + 8, b - 3, CANE[1])
        p.box(x - 6, b - 5, x - 2, b - 2, CANE[2])
        p.line(CANE[0], x + 3, b - 4, x + 3, b - 1)
        p.oval(x - 9, b - 10, x + 9, b - 4, CANE[2], INK)
        p.oval(x - 7, b - 9, x + 7, b - 5, ELM[0])
    produce(p, x, b - 8, "bao")
    p.line(CANE[3], x - 5, b - 5, x + 3, b - 5)


def bao_tower():
    p = Pixel(22, 27)
    p.shadow(0, 20, 21, 26)
    steamer(p, 11, 25, 3)
    return p.im


def canopy(p, color):
    # Eight stripes fanning out in perspective, each with its own valance.
    p.board(1, 16, 62, 21, ELM)
    for i in range(8):
        c = color if i % 2 == 0 else PAPER
        x = i*8
        u = 8 + i*6
        p.poly(c[2], c[0], u, 3, u + 6, 3, x + 7, 17, x, 17)
        p.line(c[3], u + 1, 5, x + 1, 15)
        p.line(c[1], u + 4, 6, x + 5, 15)
        p.line(c[1], u + 5, 9, x + 6, 15)
        p.poly(c[1], INK, x, 16, x + 7, 16, x + 7, 21,
               x + 5, 23, x + 2, 23, x, 21)
        p.box(x + 1, 17, x + 6, 20, c[2])
        p.line(c[3], x + 1, 17, x + 5, 17)
        p.line(c[3], x + 2, 21, x + 5, 21)
    p.board(6, 1, 57, 5, color)
    for x in (6, 54):
        p.box(x, 0, x + 3, 5, GOLD[1], INK)
        p.dots(GOLD[3], x + 1, 1, x + 1, 2)


def stall(kind, color):
    p = Pixel(64, 61)
    p.shadow(1, 49, 63, 60)
    for x in (6, 52):
        p.post(x, 7, 57, ELM, 6)
        p.board(x - 1, 22, x + 6, 26)
        p.board(x - 1, 52, x + 6, 58, TEAK)
    p.board(8, 29, 55, 34, TEAK)
    if kind == "tea":
        pot(p, 17, 41, TEAK, "wine")
        pot(p, 45, 41, CHINA, "lotus")
    if kind == "fish":
        for x in (16, 29, 42):
            p.line(OAK[1], x, 17, x, 27)
            p.poly(POOL[2], INK, x - 2, 24, x, 26, x + 2, 24, x + 1, 28,
                   x + 2, 31, x, 34, x - 2, 31, x - 1, 28)
            p.dots(WHITE, x - 1, 29, x - 1, 30)
    p.board(5, 39, 58, 55, ELM)
    for x in range(7, 56, 6):
        p.post(x, 42, 54, OAK, 7)
    p.board(4, 51, 59, 55)
    for x in (7, 54):
        p.nail(x, 53)
    p.poly(OAK[2], INK, 6, 35, 57, 35, 61, 43, 2, 43)
    p.board(2, 42, 61, 46)
    p.box(20, 36, 43, 57, color[0], INK)
    p.box(21, 37, 42, 42, color[2])
    p.box(21, 43, 42, 55, color[1])
    for u in (22, 41):
        p.line(GOLD[2], u, 43, u, 55)
    p.line(GOLD[2], 22, 54, 41, 54)
    for x in range(21, 43, 3):
        p.line(GOLD[1], x, 56, x, 58)
    symbol = {"bao": "米", "tea": "茶"}.get(kind, "市")
    p.stamp(28, 46, symbol, CREAM)
    if kind == "fruit":
        for x, k in zip((12, 31, 50), ("orange", "apple", "peach")):
            tray(p, x, 43, k)
    if kind == "produce":
        for x, k in zip((12, 31, 50), ("greens", "pear", "greens")):
            tray(p, x, 43, k)
    if kind == "fish":
        tray(p, 13, 43, "fish")
        basket(p, 32, 43, "fish")
        tray(p, 51, 43, "fish")
    if kind == "bao":
        for x, count in ((12, 2), (31, 1), (50, 3)):
            steamer(p, x, 43, count)
    if kind == "tea":
        tea(p, 32, 40)
    canopy(p, color)
    return p.im


def parasol(color, blossom=False):
    p = Pixel(57, 51)
    p.shadow(4, 38, 54, 50)
    p.oval(21, 42, 35, 49, STONE[1], INK)
    p.oval(22, 41, 34, 46, STONE[2], INK)
    p.post(26, 12, 46, CANE)
    for side in (-1, 1):
        p.line(OAK[0], 28, 32, 28 + 16*side, 18)
        p.line(OAK[2], 28, 31, 28 + 16*side, 17)
    rim = [(0, 18), (4, 13), (11, 9), (20, 7), (28, 6), (36, 7),
           (45, 9), (52, 13), (56, 18), (53, 22), (45, 25), (37, 27),
           (28, 28), (19, 27), (11, 25), (3, 22), (0, 18)]
    for i, ((x, y), (u, v)) in enumerate(zip(rim, rim[1:])):
        shade = (2, 2, 2, 2, 2, 1, 1, 1, 0, 1, 1, 1, 2, 2, 2, 2)[i]
        p.poly(color[shade], color[0], 28, 4, x, y, u, v)
        p.line(INK, x, y, u, v)
        p.line(color[3 if shade == 2 else 2], 28, 5, x, y - 1)
        if i >= 8 or i == 0:
            p.line(GOLD[2], x + (28 - x)//6, y - 3, u + (28 - u)//6, v - 3)
            if i % 2 == 0:
                p.line(RED[0], x, y + 1, x, y + 4)
                p.dots(GOLD[2], x, y + 2)
    if blossom:
        p.line(TEAK[0], 8, 18, 18, 15, 21, 11, 29, 11, 35, 9)
        p.line(TEAK[0], 14, 16, 21, 16, 26, 19, 35, 18)
        p.line(TEAK[0], 41, 21, 42, 16, 49, 14)
        for x, y in ((13, 14), (18, 12), (21, 17), (26, 10),
                     (29, 18), (35, 11), (43, 16), (47, 13)):
            p.oval(x - 2, y - 2, x + 2, y + 2, LOTUS[1], LOTUS[0])
            p.dots(LOTUS[3], x - 1, y, x + 1, y, x, y - 1, x, y + 1)
            p.dots(GOLD[3], x, y)
    p.oval(24, 2, 32, 7, GOLD[1], INK)
    p.box(26, 0, 30, 4, ELM[1], INK)
    p.dots(CANE[3], 27, 1, 27, 2)
    return p.im


def wheel(p, x, y, r, cart):
    p.oval(x - r, y - r, x + r, y + r, None, INK)
    p.oval(x - r + 1, y - r + 1, x + r - 1, y + r - 1, None,
           OAK[1] if cart else SLATE[2])
    for dx, dy in ((0, r - 2), (r - 2, 0), (r - 4, r - 4), (r - 4, 4 - r)):
        p.line(ELM[0] if cart else STONE[2], x - dx, y - dy, x + dx, y + dy)
    p.oval(x - 2, y - 2, x + 2, y + 2, OAK[2] if cart else CHINA[1], INK)
    p.dots(CREAM, x - 1, y - 1)


def cart(loaded):
    p = Pixel(56, 36)
    p.shadow(0, 26, 54, 35)
    wheel(p, 13, 22, 9, True)
    p.post(31, 17, 32, ELM)
    p.board(21, 11, 53, 15)
    p.box(3, 11, 35, 20, TEAK[0], INK)
    if loaded:
        basket(p, 13, 20, "orange")
        basket(p, 29, 21, "apple")
    for y in (14, 19):
        p.board(2, y, 36, y + 5)
    p.board(28, 18, 55, 22)
    for x in (3, 32):
        p.post(x, 12, 25)
        p.nail(x + 1, 17)
        p.nail(x + 1, 22)
    wheel(p, 17, 25, 10, True)
    return p.im if loaded else p.im.crop((0, 10, 56, 36))


def bicycle(color, flowers):
    p = Pixel(47, 31)
    p.shadow(0, 25, 46, 30)
    for x in (10, 36):
        wheel(p, x, 20, 9, False)
        p.line(INK, x - 8, 15, x - 6, 12, x - 3, 10, x + 4, 10, x + 8, 14)
        p.line(color[2], x - 6, 13, x - 3, 11, x + 4, 11)
    p.line(INK, 10, 20, 22, 25, 10, 23)
    for dx, c in ((1, INK), (0, color[1]), (-1, color[2])):
        p.line(c, 10 + dx, 20, 17 + dx, 11, 21 + dx, 23, 30 + dx, 10, 36 + dx, 20)
        p.line(c, 17, 11 + dx, 30, 11 + dx)
        p.line(c, 10, 20 + dx, 21, 23 + dx)
    p.line(INK, 17, 11, 16, 7)
    p.box(11, 5, 20, 8, ELM[1], INK)
    p.line(INK, 30, 11, 29, 6, 26, 4, 26, 2, 32, 2)
    p.line(STONE[2], 30, 5, 27, 3, 31, 3)
    p.oval(18, 20, 24, 26, STONE[1], INK)
    p.line(INK, 21, 23, 24, 27, 26, 27)
    p.dots(CHINA[3], 20, 21, 21, 21)
    p.line(INK, 3, 9, 13, 9, 10, 19)
    p.box(2, 8, 5, 10, RED[1], RED[0])
    p.poly(CANE[1], INK, 31, 5, 43, 5, 41, 12, 33, 12)
    weave(p, 34, 7, 7, 4)
    if flowers:
        for x, y, c in ((33, 3, LOTUS), (37, 1, GOLD), (40, 3, RED), (36, 4, LOTUS)):
            p.line(LEAF[1], x - 2, y, x, y + 2, x + 3, y)
            p.oval(x - 1, y - 1, x + 1, y + 1, c[2], c[1])
            p.dots(CREAM, x, y)
    return p.im


def ripple(p, x, y, w, t=0):
    p.oval(x, y - 5, x + w, y + 2, WATER)
    for i, (dx, dy) in enumerate(((1, -2), (5, 1), (w//3, 3), (w - 12, 1))):
        u = x + dx + (0, 1, 0, -1)[(i + t) % 4]
        p.line(POOL[2], u, y + dy, u + 6, y + dy)
        p.line(POOL[3], u + 2, y + dy, u + 3, y + dy)
        p.dots(POOL[2], u + 8, y + dy)


def oar(p, x, y):
    p.poly(OAK[2], INK, x, y, x + 8, y - 2, x + 26, y - 13,
           x + 25, y - 15, x + 7, y - 5, x + 2, y - 5)
    p.line(OAK[1], x + 2, y - 2, x + 7, y - 4)
    p.line(CANE[3], x + 9, y - 5, x + 23, y - 13)


def boat(t, kind):
    p = Pixel(76, 48)
    ripple(p, 2, 44, 71, t)
    y = 25 + (0, -1, 0, 1)[t]
    # Rising ends, inner gunwale, transverse benches.
    p.poly(ELM[0], INK, 2, y, 15, y - 3, 59, y - 3, 73, y - 1,
           71, y + 6, 62, y + 13, 14, y + 13, 4, y + 6)
    p.line(OAK[2], 5, y, 15, y - 2, 59, y - 2, 70, y)
    p.poly(TEAK[0], INK, 6, y + 1, 18, y, 59, y, 69, y + 1,
           59, y + 8, 15, y + 8)
    for u in (13, 26, 44, 57):
        p.poly(OAK[1], INK, u, y, u + 5, y, u + 3, y + 8, u - 2, y + 8)
        p.line(OAK[2], u + 1, y + 1, u, y + 6)
    if kind == "fishing":
        basket(p, 41, y + 6, "fish")
        basket(p, 57, y + 6, None)
        p.line(ELM[0], 9, y + 4, 17, y - 16, 23, y - 19, 29, y - 19)
        p.line(CANE[2], 11, y + 2, 18, y - 15, 23, y - 18)
        p.line(PINE, 29, y - 19, 29, y - 7)
        p.oval(28, y - 8, 30, y - 5, RED[2], RED[0])
    if kind == "canopy":
        # Woven bamboo cabin; its open end faces the viewer's left.
        p.poly(CANE[1], INK, 21, y + 7, 23, y - 12, 28, y - 17, 48, y - 17,
               55, y - 12, 58, y - 5, 58, y + 7)
        for j in range(-15, 6, 2):
            r = min(57, 63 + j)
            p.line(CANE[2] if j < -6 else CANE[0], 33, y + j, r, y + j)
            for i in range(38 + j % 4, r, 5):
                p.dots(CANE[3] if j < -6 else CANE[2], i, y + j)
        for x in (47, 38):
            for off, c in ((0, ELM[0]), (1, ELM[2]), (2, ELM[0])):
                u = x + off
                p.line(c, u, y - 16, u + 6, y - 11, u + 8, y - 5, u + 8, y + 6)
        p.oval(16, y - 17, 38, y + 7, ELM[1], INK)
        p.box(16, y - 5, 38, y + 6, ELM[1], INK)
        p.oval(19, y - 14, 35, y + 6, TEAK[0], INK)
        p.box(19, y - 6, 35, y + 5, TEAK[0])
        p.line(CANE[3], 17, y + 4, 17, y - 6, 19, y - 11, 24, y - 15, 29, y - 15)
        for x in (20, 30):
            p.poly(JADE[1], PINE, x, y - 10, x + 4, y - 10,
                   x + 4, y + 4, x, y + 2)
            p.line(JADE[2], x + 1, y - 9, x + 1, y + 1)
            p.line(GOLD[2], x, y - 3, x + 4, y - 3)
        p.oval(22, y - 12, 31, y - 4, RED[1], INK)
        p.oval(24, y - 11, 28, y - 6, RED[2])
        p.dots(CREAM, 25, y - 9, 25, y - 8)
        p.line(GOLD[2], 26, y - 4, 26, y - 1)
        p.line(ELM[0], 59, y + 5, 71, y - 23)
        p.line(CANE[2], 60, y + 5, 72, y - 23)
    hull = JADE if kind == "canopy" else OAK
    p.poly(hull[0], INK, 1, y - 1, 14, y + 5, 60, y + 5, 74, y - 2,
           71, y + 8, 61, y + 16, 15, y + 16, 5, y + 9)
    p.poly(hull[1], None, 3, y + 1, 14, y + 6, 60, y + 6, 72, y + 1,
           69, y + 7, 60, y + 12, 15, y + 12, 6, y + 8)
    for dy, c in ((0, hull[2]), (1, hull[3]), (4, hull[0]), (7, hull[2])):
        p.line(c, 5 + dy, y + dy + 2, 16, y + dy + 6, 60, y + dy + 6,
               70 - dy, y + dy + 1)
    for u in (15, 31, 48, 59):
        p.line(hull[0], u, y + 8, u, y + 12)
        p.dots(CANE[3], u + 1, y + 8)
    for u in (10, 64):
        p.line(INK, u, y + 4, u + 1, y + 10)
        p.line(CANE[2], u + 1, y + 4, u + 2, y + 10)
    oar(p, 18, y + 19)
    if kind == "row":
        return p.im.crop((0, 20, 76, 48))
    return p.im


def raft(cargo):
    p = Pixel(54, 39)
    ripple(p, 0, 35, 53)
    for j in range(6):
        x = 1 + j % 3
        y = 11 + 4*j
        p.board(x, y, x + 48, y + 5, BAMBOO if j % 2 else CANE)
        for u in range(x + 6 + j % 2*5, 48, 12):
            p.line(CANE[0], u, y + 1, u, y + 4)
            p.line(CANE[3], u + 1, y + 1, u + 1, y + 3)
        p.oval(x, y, x + 4, y + 5, CANE[2], INK)
        p.line(CANE[0], x + 2, y + 2, x + 2, y + 3)
    for u in (11, 40):
        p.post(u, 10, 36, ELM)
        for v in range(12, 36, 4):
            p.line(PAPER[2], u, v + 1, u + 4, v)
    if cargo:
        crate(p, 21, 1)
        basket(p, 15, 28, "fish")
    oar(p, 22, 34)
    return p.im if cargo else p.im.crop((0, 9, 54, 39))


def piling(p, x, y):
    p.post(x - 4, y - 13, y, ELM, 9)
    p.oval(x - 4, y - 15, x + 4, y - 10, OAK[2], INK)
    p.oval(x - 2, y - 14, x + 2, y - 12, None, OAK[0])
    for dy in (6, 8):
        p.line(CANE[0], x - 4, y - dy, x + 4, y - dy)
        p.line(CANE[2], x - 4, y - dy + 1, x + 2, y - dy + 1)


def mooring(rope):
    w = 48 if rope else 16
    p = Pixel(w, 21)
    ripple(p, 0, 17, w - 1)
    if rope:
        for dy, c in enumerate((INK, CANE[2], CANE[0])):
            p.line(c, 6, 8 + dy, 12, 12 + dy, 21, 14 + dy, 27, 14 + dy,
                   35, 12 + dy, 42, 8 + dy)
        piling(p, 42, 17)
    piling(p, 6 if rope else 8, 17)
    return p.im


def deck(w, h, style):
    p = Pixel(w, h)
    if style == "across":
        p.box(0, 0, w - 1, h - 1, TEAK[0])
        for x in range(0, w, 6):
            p.post(x, 0, h - 1, OAK if x % 12 else ELM, 7)
            for y in (3, h - 5):
                p.nail(x + 2, y)
        return p.im
    for y in range(0, h, 6):
        c = OAK if y % 18 else ELM
        p.board(0, y, w - 1, y + 6, c)
        for x in range(3, w - 3, 24):
            p.nail(x, y + 2)
            p.nail(x + 15, y + 2)
            u = x + 3 + (y*7 + x) % 8
            p.line(c[2], u, y + 3, u + 4, y + 3)
            p.dots(c[0], u + 2, y + 3)
            if x > 3:
                p.line(ELM[0], x - 4, y + 1, x - 4, y + 5)
    if style in ("pier", "wharf"):
        p.board(0, h - 6, w - 1, h - 1, ELM)
        for u in (4, w - 5):
            for v in (16, h - 2):
                piling(p, u, v)
        if style == "wharf":
            for i in range(3):
                p.oval(49 - i, 28 - i, 60 + i, 33 + i, None, CANE[2 - i % 2])
            p.line(CANE[2], 59, 35, 62, 39, 67, 41)
    return p.im


def drying_rack():
    p = Pixel(42, 35)
    p.shadow(0, 27, 41, 34)
    for u in (3, 34):
        p.post(u, 1, 32, CANE)
        p.board(u - 2, 29, u + 6, 33, ELM)
    p.board(1, 4, 40, 9, CANE)
    p.board(5, 24, 36, 28, ELM)
    for i, x in enumerate(range(11, 34, 5)):
        y = 10 + i % 3
        p.line(ELM[0], x, 7, x, y + 3)
        c = POOL if i % 2 else BLUE
        p.poly(c[2], INK, x - 2, y, x, y + 1, x + 2, y, x + 1, y + 4,
               x + 2, y + 8, x, y + 12, x - 2, y + 9, x - 1, y + 4)
        p.line(CHINA[2], x - 1, y + 7, x - 1, y + 9)
        p.dots(INK, x, y + 9)
    return p.im


def basin(p, x, y, w, h, deep=False):
    """Stone courses around a recessed water surface."""
    r = x + w - 1
    p.oval(x, y + h - 14, r, y + h, STONE[1], INK)
    p.box(x, y + 7, r, y + h - 7, STONE[1], INK)
    p.box(x + 1, y + 8, r - 1, y + h - 7, STONE[1])
    for i in range((h - 12)//5):
        v = y + h - 5 - i*5
        p.line(STONE[0], x + 1, v - 5, x + 7, v - 1, x + 13, v, r - 12, v,
               r - 6, v - 1, r - 1, v - 5)
        for j in range(4 + i % 2*3, w - 4, 8):
            dy = max(0, 12 - min(j, w - j))//3
            p.line(STONE[0], x + j, v - dy, x + j, v - dy + 4)
            p.line(STONE[2], x + j + 1, v - dy + 1, x + j + 4, v - dy + 1)
    p.oval(x, y, r, y + 14, STONE[2], INK)
    p.oval(x + 3, y + 2, r - 3, y + 12, INK, STONE[0])
    p.oval(x + 5, y + (7 if deep else 4), r - 5, y + 11, PINE if deep else POOL[1])
    for j in (7, 14, w - 14, w - 9):
        dy = j % 3
        p.line(POOL[1] if deep else POOL[2], x + j, y + 8 + dy, x + j + 2, y + 8 + dy)
    for u in range(x + 8, r - 4, 8):
        p.line(STONE[0], u, y + 1, u + 1, y + 2)
        p.line(STONE[0], u, y + 12, u - 2, y + 14)
    p.line(STONE[3], x + 2, y + 7, x + 4, y + 10, x + 8, y + 11)
    p.line(STONE[3], x + 12, y + 13, x + 16, y + 13)
    for u, v in ((x + 5, y + 12), (r - 9, y + 13), (r - 14, y + 14)):
        p.line(LEAF[1], u, v, u + 2, v, u + 2, v + 2)
        p.dots(LEAF[2], u, v, u + 1, v - 1)


def well(tiled):
    p = Pixel(50, 54)
    p.shadow(1, 39, 49, 53)
    for x in (8, 36):
        p.post(x, 7, 42, ELM, 6)
        p.board(x - 1, 24, x + 6, 28, TEAK)
    basin(p, 5, 28, 40, 24, True)
    p.board(7, 17, 43, 22)
    for u in range(20, 29, 2):
        p.line(CANE[0], u, 17, u + 1, 22)
        p.line(CANE[2], u + 1, 17, u + 2, 22)
    p.line(CANE[1], 24, 22, 24, 35)
    p.line(CANE[3], 25, 22, 25, 35)
    p.post(42, 16, 26)
    p.board(41, 23, 48, 27)
    p.nail(43, 18)
    if tiled:
        roof(p, 0, 1, 50, JADE)
        p.box(19, 6, 29, 16, ELM[0], INK)
        p.stamp(21, 8, "井", GOLD[2])
        return p.im
    p.board(6, 7, 43, 12, OAK)
    return p.im.crop((0, 6, 50, 54))


def fountain(t, bamboo):
    p = Pixel(48, 41)
    p.shadow(0, 30, 47, 40)
    basin(p, 2, 20, 44, 19)
    if bamboo:
        p.post(8, 2, 25, BAMBOO, 7)
        p.post(14, 8, 26, CANE)
        p.board(5, 15, 31, 20, BAMBOO)
        p.oval(28, 15, 33, 20, BAMBOO[2], INK)
        p.oval(29, 16, 32, 19, BAMBOO[0])
        for u in (9, 11, 13):
            p.line(ELM[0], u, 14, u + 3, 21)
        p.line(POOL[2], 31, 18, 33, 22, 33, 28)
        p.line(POOL[3], 30, 18, 32, 22, 32, 28)
        p.dots(WHITE, 32, 21 + t*2, 33, 21 + t)
        x = 33
    else:
        p.oval(15, 21, 32, 29, STONE[1], INK)
        p.oval(15, 20, 32, 26, STONE[2], INK)
        p.post(19, 11, 24, STONE, 10)
        p.oval(10, 8, 37, 19, STONE[1], INK)
        p.oval(10, 6, 37, 15, STONE[2], INK)
        p.oval(12, 8, 35, 13, POOL[2], POOL[0])
        p.oval(20, 5, 27, 12, JADE[1], PINE)
        p.oval(21, 6, 24, 9, JADE[3])
        for i, u in enumerate((12, 17, 28, 33)):
            dx = -2 if u < 20 else 2
            p.line(POOL[1], u, 12, u + dx, 15, u + dx, 27)
            p.line(POOL[2], u + 1, 12, u + dx + 1, 15, u + dx + 1, 27)
            for v in range(12 + (t + i) % 4, 27, 5):
                p.dots(CHINA[2], u + dx + 1, v, u + dx, v + 1)
            p.oval(u + dx - 2, 26, u + dx + 2, 28, None, POOL[3])
        for dx in (-1, 1):
            p.line(POOL[2], 23, 6, 23 + 3*dx, 2, 23 + 6*dx, 3, 23 + 8*dx, 8)
            p.dots(WHITE, 23 + (2 + t)*dx, 2, 23 + 7*dx, 5 + t)
        x = 23
    p.oval(x - t - 2, 27, x + t + 2, 30, None, POOL[3])
    p.dots(WHITE, x - 2, 27 - t % 2, x + t, 28, x + 3, 26 + t % 3)
    return p.im


def pump():
    p = Pixel(26, 34)
    p.shadow(0, 27, 25, 33)
    p.board(5, 26, 18, 32, STONE)
    p.post(8, 9, 28, JADE, 8)
    p.board(6, 23, 17, 27, JADE)
    p.board(7, 8, 16, 18, JADE)
    p.board(2, 10, 11, 14, JADE)
    p.box(2, 13, 6, 17, JADE[1], INK)
    p.line(JADE[3], 3, 13, 3, 16)
    p.post(10, 2, 10, SLATE)
    p.poly(JADE[1], PINE, 6, 2, 12, 1, 19, 5, 24, 13, 22, 15, 17, 8, 6, 5)
    p.nail(11, 3)
    p.oval(3, 21, 5, 24, POOL[3], POOL[1])
    return p.im


def fence(kind, vertical=False):
    # The endpoints repeat on a 24-pixel grid in either direction.
    c = {"rail": OAK, "picket": PAPER, "bamboo": BAMBOO, "wall": STONE}[kind]
    if vertical:
        p = Pixel(10, 40)
        p.box(2, 16, 8, 39, SHADOW)
        p.post(2, 4, 34, c, 6)
        if kind == "wall":
            p.post(1, 2, 27, SLATE, 8)
        for y in range(0, 24, 8 if kind == "picket" else 24):
            p.post(2, y, y + 15, c, 6)
            p.oval(2, y, 7, y + 3, c[2], INK)
            p.dots(c[3], 4, y + 1)
        return p.im
    p = Pixel(24, 18)
    p.box(0, 13, 23, 17, SHADOW)
    if kind == "wall":
        p.box(0, 5, 23, 16, STONE[1])
        for y in (6, 11):
            p.line(STONE[0], 0, y + 4, 23, y + 4)
            for x in range(0 if y == 6 else -4, 24, 8):
                p.line(STONE[0], x, y, x, y + 4)
                p.line(STONE[2], x + 1, y, x + 6, y)
                p.dots(STONE[2], x + 2, y + 1)
        p.box(0, 0, 23, 5, SLATE[1])
        for x in range(0, 24, 4):
            p.line(SLATE[2], x, 1, x, 4)
            p.oval(x, 3, x + 3, 6, SLATE[2], SLATE[0])
            p.dots(SLATE[3], x + 1, 4)
        p.line(INK, 0, 0, 23, 0)
        p.line(INK, 0, 16, 23, 16)
        return p.im
    for y in (4, 10):
        p.board(-2, y, 26, y + 4, ELM if kind == "picket" else c)
    for u in range(1, 24, 8 if kind == "picket" else 24):
        p.post(u, 2, 16, c, 6)
        if kind == "picket":
            p.poly(PAPER[2], INK, u, 4, u + 2, 0, u + 5, 4)
            p.line(PAPER[2], u + 1, 3, u + 1, 14)
        else:
            p.oval(u, 0, u + 5, 4, c[2], INK)
            p.dots(c[3], u + 2, 1)
        for y in (5, 11):
            if kind == "bamboo":
                p.line(ELM[0], u, y + 2, u + 5, y - 1)
                p.line(CANE[3], u, y - 1, u + 5, y + 2)
            else:
                p.nail(u + 2, y)
    return p.im


def gate():
    p = Pixel(48, 26)
    p.shadow(0, 20, 47, 25)
    for u in (1, 40):
        p.post(u, 2, 24, ELM, 7)
        p.board(u - 1, 1, u + 7, 5, SLATE)
    for u in (8, 24):
        for x in range(u, u + 16, 4):
            p.post(x, 6, 21, OAK)
        p.board(u, 7, u + 15, 11, ELM)
        p.board(u, 17, u + 15, 21, ELM)
        p.line(TEAK[0], u, 16, u + 14, 11)
        p.line(OAK[2], u, 17, u + 14, 12)
    for u in (20, 27):
        p.oval(u - 2, 10, u + 2, 14, None, GOLD[2])
        p.nail(u - 1, 9)
    return p.im


def laundry(t):
    p = Pixel(66, 42)
    p.shadow(0, 34, 65, 41)
    for x in (3, 58):
        p.post(x, 0, 39, CANE)
        p.board(x - 2, 36, x + 6, 40, STONE)
        p.board(x - 1, 4, x + 5, 8, ELM)
    p.line(INK, 5, 5, 20, 9, 32, 10, 45, 9, 60, 5)
    for i, (x, y, c) in enumerate(((11, 7, BLUE), (27, 10, CHINA), (43, 9, WINE))):
        dx = (0, 2, 1, -1)[(i + t) % 4]
        if i == 1:
            p.poly(c[2], c[0], x, y, x + 13, y, x + 13 + dx, y + 17,
                   x + 8 + dx, y + 16, x + dx, y + 17)
            for u in (3, 9):
                p.line(c[1], x + u, y + 1, x + u + dx, y + 15)
            p.line(BLUE[2], x + dx + 1, y + 14, x + dx + 12, y + 14)
        else:
            p.poly(c[2], c[0], x - 2, y + 7, x, y, x + 5, y, x + 6, y + 2,
                   x + 8, y, x + 12, y, x + 15, y + 7, x + 11, y + 9,
                   x + 10, y + 7, x + 11 + dx, y + 15, x + 1 + dx, y + 15,
                   x + 2, y + 7, x + 1, y + 9)
            p.line(c[1], x + 9, y + 5, x + 9 + dx, y + 14)
            p.line(c[3], x + 4, y + 5, x + 4 + dx, y + 12)
            p.line(CREAM, x + 3, y + 1, x + 6, y + 4, x + 9, y + 1)
            p.line(c[1], x + 2 + dx, y + 14, x + 10 + dx, y + 14)
        for u in (x + 1, x + 11):
            p.line(OAK[0], u, y - 2, u, y + 2)
            p.line(OAK[2], u - 1, y - 2, u - 1, y + 1)
    return p.im


def logs():
    p = Pixel(38, 25)
    p.shadow(0, 17, 37, 24)
    for row in range(3):
        for i in range(4 - row):
            x = 5 + i*8 + row*4
            y = 19 - row*6
            p.poly(ELM[1], INK, x - 3, y - 3, x + 2, y - 6, x + 7, y - 6,
                   x + 8, y - 1, x + 4, y + 3, x, y + 4)
            p.line(OAK[2], x + 1, y - 4, x + 4, y - 5)
            p.oval(x - 4, y - 3, x + 4, y + 4, OAK[2], INK)
            p.oval(x - 2, y - 2, x + 2, y + 2, CANE[2], OAK[1])
            p.dots(OAK[0], x, y, x + 2, y + 2)
    return p.im


def tool(kind):
    p = Pixel(20, 35)
    p.shadow(0, 29, 19, 34)
    for dx, c in enumerate((INK, OAK[2], ELM[1], INK)):
        p.line(c, 12 + dx, 2, 5 + dx, 29)
    if kind == "spade":
        p.poly(OAK[1], INK, 10, 1, 18, 1, 17, 5, 14, 7, 11, 6)
        p.box(12, 3, 15, 4, TEAK[0])
        p.poly(SLATE[2], INK, 2, 22, 12, 24, 11, 29, 6, 33, 2, 31)
        p.line(CHINA[1], 3, 24, 3, 30, 5, 31)
        p.line(SLATE[1], 7, 23, 6, 29)
    if kind == "rake":
        p.board(0, 24, 15, 28, OAK)
        for u in range(1, 16, 3):
            p.line(INK, u, 28, u - 1, 32)
            p.line(STONE[2], u + 1, 28, u, 31)
    if kind == "broom":
        p.poly(CANE[1], INK, 0, 31, 6, 20, 11, 21, 12, 33)
        for u in (2, 5, 8, 11):
            p.line(CANE[2], u, 31, 8, 22)
        p.line(RED[0], 5, 22, 11, 23)
        p.line(RED[1], 5, 23, 11, 24)
    return p.im


def watering_can():
    p = Pixel(27, 20)
    p.shadow(3, 14, 26, 19)
    p.oval(16, 5, 25, 15, None, INK)
    p.oval(17, 6, 24, 14, None, JADE[2])
    p.oval(9, 0, 20, 13, None, PINE)
    p.oval(10, 1, 19, 13, None, JADE[2])
    p.poly(JADE[1], PINE, 2, 6, 11, 11, 11, 16, 2, 8)
    p.oval(0, 4, 5, 9, GOLD[2], INK)
    p.dots(ELM[1], 2, 7, 3, 6)
    p.oval(8, 12, 21, 18, JADE[1], INK)
    p.box(8, 7, 21, 16, JADE[1], INK)
    p.box(10, 8, 14, 16, JADE[2])
    p.line(JADE[3], 11, 9, 11, 13)
    p.oval(8, 5, 21, 9, PINE, INK)
    p.line(JADE[3], 10, 8, 15, 9)
    return p.im


def bin_sprite(c):
    p = Pixel(21, 26)
    p.shadow(0, 20, 20, 25)
    p.board(3, 5, 17, 24, c)
    for x in range(5, 17, 3):
        p.line(c[0], x, 9, x, 21)
        p.line(c[2], x + 1, 9, x + 1, 21)
    p.box(5, 10, 15, 17, c[1], c[0])
    p.line(CREAM, 8, 15, 10, 11, 12, 15, 8, 15)
    p.box(1, 5, 19, 8, c[1], INK)
    p.oval(1, 1, 19, 7, c[2], INK)
    p.oval(4, 2, 16, 5, INK, c[0])
    p.line(c[3], 4, 5, 9, 6)
    return p.im


def milestone():
    p = Pixel(24, 29)
    p.shadow(0, 22, 23, 28)
    p.board(2, 21, 21, 26, STONE)
    p.poly(STONE[1], INK, 4, 22, 5, 6, 8, 2, 14, 1, 18, 5, 19, 22)
    p.poly(STONE[2], None, 5, 20, 6, 6, 9, 3, 13, 2, 15, 5, 15, 20)
    p.line(STONE[3], 6, 14, 6, 6, 9, 3, 13, 3)
    p.stamp(7, 7, "山", RED[0])
    p.line(STONE[0], 8, 16, 13, 16)
    p.dots(STONE[0], 9, 18, 11, 18, 13, 18)
    for x, y in ((6, 20), (17, 22), (19, 24), (8, 3)):
        p.oval(x - 2, y - 1, x + 2, y + 1, LEAF[1])
        p.dots(LEAF[2], x - 1, y, x, y - 1, x + 1, y)
    return p.im


def wishes(t):
    p = Pixel(54, 48)
    p.shadow(1, 40, 52, 47)
    for x in (5, 43):
        p.post(x, 7, 44, WINE, 6)
        p.board(x - 1, 41, x + 6, 46, STONE)
    for row in (0, 1):
        y = 12 + row*12
        p.board(7, y, 46, y + 4, ELM)
        for i, c in enumerate((RED, PAPER, WINE, GOLD, RED, PAPER)):
            x = 11 + i*5 + row
            v = y + 5 + i % 2
            dx = (0, 1, 0, -1)[(i + t + row) % 4]
            p.line(GOLD[1], x + 2, y + 2, x + 2, v)
            p.poly(c[2], c[0], x, v, x + 4, v, x + 4 + dx, v + 8, x + dx, v + 8)
            p.dots(TEAK[0], x + 2, v + 1, x + 2, v + 3, x + 2 + dx, v + 5)
            p.line(c[3], x + 1 + dx, v + 6, x + 3 + dx, v + 6)
            p.line(RED[1], x + 2 + dx, v + 9, x + 2*dx + 2, v + 11)
    roof(p, 0, 0, 54)
    return p.im


def cage(t):
    p = Pixel(22, 31)
    p.oval(8, 0, 13, 6, None, INK)
    p.oval(1, 5, 20, 27, None, INK)
    p.oval(2, 6, 19, 26, None, CANE[2])
    for x in range(3, 19, 3):
        p.line(CANE[0], x, 13, x, 26)
        p.line(CANE[1], x, 13, 10 + (x - 10)//2, 7)
    p.line(TEAK[0], 3, 22, 18, 22)
    x = (10, 10, 13, 12)[t]
    y = (18, 17, 18, 16)[t]
    dx = 1 if t < 2 else -1
    p.poly(PINE, None, x, y, x - 6*dx, y - 2, x - 2*dx, y + 2)
    p.oval(x - 3, y - 3, x + 3, y + 3, JADE[1], PINE)
    p.oval(x - 2, y, x + 2, y + 3, GOLD[2])
    p.oval(x - 2, y - 4, x + 2, y, JADE[2], PINE)
    p.dots(INK, x + dx, y - 2)
    p.dots(GOLD[1], x + 3*dx, y - 1)
    for x in (1, 5, 16, 20):
        p.line(CANE[2], x, 13, x, 26)
    p.board(0, 11, 21, 14, CANE)
    p.board(0, 25, 21, 29, OAK)
    p.board(7, 4, 14, 7, OAK)
    return p.im


def tanghulu():
    p = Pixel(34, 48)
    p.shadow(1, 40, 33, 47)
    p.post(14, 15, 43, CANE, 6)
    for i, x in enumerate((4, 30, 11, 23, 17)):
        y = (12, 12, 5, 5, 2)[i]
        p.line(ELM[0], x, y, 17, 32)
        p.line(CANE[2], x + 1, y + 2, 18, 32)
        for j in range(4):
            u = x + (17 - x)*j//5
            v = y + 4*j
            p.oval(u - 2, v - 2, u + 2, v + 2, RED[1], RED[0])
            p.dots(RED[2], u, v, u, v - 1)
            p.dots(CREAM, u - 1, v - 1)
    p.board(11, 25, 22, 30, WINE)
    p.poly(CANE[1], INK, 7, 34, 26, 34, 23, 44, 10, 44)
    weave(p, 11, 37, 12, 6)
    p.board(6, 32, 27, 36, CANE)
    p.poly(RED[1], RED[0], 17, 32, 22, 37, 17, 42, 12, 37)
    p.dots(GOLD[2], 16, 37, 17, 36, 18, 37, 17, 38)
    return p.im


def bun_cart(t):
    p = Pixel(54, 55)
    p.shadow(1, 44, 53, 54)
    p.post(42, 15, 51, ELM)
    p.board(34, 30, 53, 34)
    p.board(5, 29, 44, 45, WINE)
    p.box(23, 33, 41, 43, WINE[0], GOLD[1])
    p.stamp(29, 35, "米", CREAM)
    p.board(3, 27, 47, 32, OAK)
    p.post(41, 4, 28, ELM)
    p.board(31, 2, 49, 6, TEAK)
    p.box(33, 6, 40, 16, WINE[1], INK)
    p.line(GOLD[2], 35, 7, 35, 14)
    p.line(CREAM, 37, 7, 37, 14)
    steamer(p, 13, 29, 3)
    steamer(p, 31, 29, 1)
    wheel(p, 13, 43, 11, True)
    for i, (x, y) in enumerate(((9, 4), (16, 4), (30, 13), (34, 14))):
        a, b = (0, 1, 0, -1)[(i + t) % 4], (1, 0, -1, 0)[(i + t) % 4]
        p.line((255, 254, 234, 208), x, y + 2, x + a, y, x + b, y - 2)
        p.dots((255, 253, 225, 145), x + b + 1, y - 3, x + b, y - 4)
    return p.im


def lotus_bowl():
    p = Pixel(32, 25)
    p.shadow(0, 18, 31, 24)
    p.board(8, 18, 23, 22, BLUE)
    p.oval(2, 2, 29, 21, CHINA[1], INK)
    p.oval(3, 3, 24, 19, CHINA[2])
    p.oval(1, 2, 30, 14, CHINA[2], INK)
    p.oval(3, 3, 28, 12, POOL[1], BLUE[1])
    for x in (6, 12, 18, 24):
        y = 17 if x in (12, 18) else 15
        p.line(BLUE[1], x - 2, y - 1, x, y + 1, x + 2, y - 1)
        p.dots(BLUE[2], x, y - 1)
    for x, y in ((9, 7), (13, 10), (23, 8)):
        p.oval(x - 3, y - 2, x + 3, y + 1, LEAF[2], LEAF[0])
        p.line(LEAF[3], x - 1, y - 1, x + 1, y - 1)
    p.poly(LOTUS[2], LOTUS[0], 11, 4, 15, 5, 16, 0, 18, 4, 22, 2,
           20, 6, 18, 8, 14, 8)
    p.line(LOTUS[3], 16, 3, 17, 6, 19, 5)
    p.dots(GOLD[2], 16, 6, 17, 6)
    return p.im


def scarecrow():
    p = Pixel(38, 47)
    p.shadow(6, 39, 32, 46)
    p.post(16, 13, 45, ELM, 6)
    p.board(1, 20, 36, 24, CANE)
    for u in (5, 29):
        p.box(u, 18, u + 4, 26, RED[1], INK)
    p.poly(BLUE[1], INK, 5, 17, 31, 17, 33, 27, 26, 28, 25, 25, 27, 35,
           20, 34, 18, 36, 11, 34, 12, 25, 11, 28, 5, 28)
    p.line(BLUE[3], 6, 19, 12, 19, 18, 26, 25, 18, 30, 18)
    p.line(BLUE[2], 12, 32, 25, 32)
    p.box(20, 26, 24, 30, OAK[2], ELM[0])
    p.line(ELM[0], 21, 27, 23, 29)
    p.oval(11, 5, 26, 20, PAPER[2], INK)
    p.dots(INK, 15, 13, 15, 14, 22, 13, 22, 14, 17, 16, 18, 17, 19, 17, 20, 16)
    p.line(RED[2], 13, 15, 15, 15)
    p.line(RED[2], 22, 15, 24, 15)
    p.board(12, 19, 25, 22, WINE)
    p.poly(RED[1], RED[0], 22, 21, 27, 17, 33, 19, 30, 21, 33, 23, 26, 22)
    p.poly(CANE[1], INK, 4, 10, 17, 1, 21, 1, 33, 10, 27, 12, 10, 12)
    for x in range(9, 31, 5):
        p.line(CANE[2], x, 10, 19, 3)
    p.line(CANE[3], 8, 10, 24, 10)
    return p.im


def frames(draw, *args):
    return [draw(t, *args) for t in range(4)]


def build(emit):
    def add(key, name, image, block=(0, 0), *, layer="decor", **opts):
        emit("s_" + key, name, category, image, layer=layer, block=block, **opts)

    category = "Village"
    for key, name, wood in (("oak", "Oak", OAK), ("bamboo", "Bamboo", BAMBOO),
                            ("red", "Vermilion", WINE)):
        add("bench_" + key, name + " bench", bench(wood), (38, 11))
    add("bench_low", "Low teahouse bench", bench(ELM, False).crop((0, 9, 46, 26)), (38, 11))
    add("bench_stone", "Stone garden bench", stone_seat(False), (36, 10))
    add("stool_stone", "Round stone stool", stone_seat(True), (14, 10))
    add("stool_cane", "Woven stool", chair("stool"), (16, 10))
    add("chair", "Courtyard chair", chair("front"), (16, 10))
    add("chair_back", "Courtyard chair · back", chair("back"), (16, 10))
    add("chair_right", "Courtyard chair · right", chair("right"), (16, 10))
    add("chair_left", "Courtyard chair · left", chair("left"), (16, 10))
    add("table", "Courtyard table", table("bare"), (34, 15))
    add("table_tea", "Jade tea service", table("tea"), (34, 15))
    add("table_go", "Stone Go table", table("go"), (32, 15))
    add("mailbox_red", "Red letter box", mailbox(RED), (12, 7))
    add("mailbox_jade", "Jade letter box", mailbox(JADE), (12, 7))
    add("postbox", "Enamel postbox", postbox(), (15, 9))
    add("notice_board", "Village notices", notice("roof"), (36, 8))
    add("notice_empty", "Empty notice board", notice("empty"), (36, 8))
    add("notice_rustic", "Farm bulletin board", notice("rustic"), (36, 8))
    add("sign_fork", "Crossroads sign", sign("fork"), (9, 6))
    add("sign_left", "Trail sign · left", sign("left"), (9, 6))
    add("sign_right", "Trail sign · right", sign("right"), (9, 6))
    add("sign_market", "Market sign", sign("market"), (9, 6))
    add("milestone", "Mountain trail marker", milestone(), (16, 8))
    add("wish_rack", "Fluttering wishes", frames(wishes), (45, 8))
    add("birdcage", "Hanging songbird cage", frames(cage), fps=2)
    add("bicycle", "Jade bicycle", bicycle(JADE, False), (39, 7))
    add("bicycle_flowers", "Bicycle with flowers", bicycle(RED, True), (39, 7))
    add("clothesline", "Laundry in the breeze", frames(laundry), (61, 6), fps=3)
    add("firewood", "Stacked firewood", logs(), (31, 11))
    add("bin_jade", "Green street bin", bin_sprite(JADE), (15, 10))
    add("bin_slate", "Slate street bin", bin_sprite(SLATE), (15, 10))
    add("hearth", "Cold fire ring", fire(None, False).crop((0, 15, 32, 32)), (27, 13))

    category = "Lighting"

    def light(key, name, image, block=(0, 0), radius=60, color="#ffbb66", night=True, fps=3):
        add(key, name, image, block, layer="lighting", light=color, radius=radius, night=night, fps=fps)

    for key, name, color, glow in (("red", "Persimmon", RED, "#ff9251"),
                                   ("gold", "Honey", GOLD, "#ffcc68"),
                                   ("jade", "Jade", JADE, "#87e5b2")):
        light("lantern_" + key, name + " lantern", frames(pendant, color), color=glow, radius=44)
    light("lantern_tea", "Paper tea lantern", frames(pendant, PAPER, "茶"), radius=45)
    light("lantern_wine", "Paper wine lantern", frames(pendant, PAPER, "酒"), radius=45)
    light("lantern_string", "Festival lantern string", frames(string_lights), radius=75)
    light("lantern_post", "Hanging street lantern", frames(lantern_post, False), (13, 8))
    light("lantern_post_double", "Twin street lanterns", frames(lantern_post, True), (13, 8), 79)
    light("streetlight", "Jade streetlight", lamp("street"), (12, 7), 72)
    light("lamp_stone", "Mossy stone lantern", lamp("stone"), (14, 8), 47)
    light("lamp_path", "Low path light", lamp("path"), (14, 8), 40)
    light("campfire", "Campfire", frames(fire, False), (27, 13), 70, "#ff9249", False, 6)
    light("brazier", "Courtyard brazier", frames(fire, True), (20, 10), 58, "#ff9e55", False, 6)

    category = "Market"
    add("menu", "Chalk tea menu", menu(), (17, 8))
    add("crate", "Shipping crate", crates(False), (21, 16))
    add("crates", "Stacked crates", crates(True), (44, 16))
    for key, name in (("lid", "Sealed"), ("open", "Open"), ("water", "Rainwater"), ("rice", "Rice")):
        add("barrel_" + key, name + " barrel", barrel(key), (19, 14))
    add("basket", "Woven handbasket", basket_sprite(None), (17, 10))
    for kind, name in (("apple", "Apple"), ("peach", "Peach"), ("orange", "Mandarin"),
                       ("pear", "Pear"), ("greens", "Cabbage"), ("fish", "Fish")):
        add("basket_" + kind, name + " basket", basket_sprite(kind), (17, 10))
        add("crate_" + kind, name + " crate", produce_crate(kind), (18, 10))
    add("yoke", "Peddler’s baskets", yoke(), (48, 12))
    add("steamer", "Bamboo bun steamers", bao_tower(), (18, 12))
    add("jar_wine", "Sealed wine jar", jar(TEAK, "wine"), (15, 11))
    add("jar_porcelain", "Lotus porcelain jar", jar(CHINA, "lotus"), (15, 11))
    add("jar_celadon", "Celadon jar", jar(JADE, "plain"), (15, 11))
    add("jar_clay", "Fired clay jar", jar(OAK, "plain"), (15, 11))
    for key, name, c in (("fruit", "Fruit", WINE), ("produce", "Greengrocer’s", JADE),
                         ("bao", "Steamed bun", RED), ("fish", "Fish", BLUE),
                         ("tea", "Tea", JADE), ("empty", "Empty market", SLATE)):
        add("stall_" + key, name + " stall", stall(key, c), (54, 20))
    add("cart", "Wooden handcart", cart(False), (34, 14))
    add("cart_fruit", "Fruit handcart", cart(True), (34, 14))
    add("cart_bao", "Steaming bun cart", frames(bun_cart), (42, 13), fps=4)
    add("tanghulu", "Candied hawthorn stand", tanghulu(), (18, 11))
    add("parasol_plum", "Plum blossom parasol", parasol(PAPER, True), (13, 7))
    for key, name, c in (("red", "Red", RED), ("jade", "Jade", JADE), ("gold", "Golden", GOLD)):
        add("parasol_" + key, name + " market parasol", parasol(c), (13, 7))

    category = "Riverside"
    for key, name in (("row", "Rowboat"), ("fishing", "Fishing skiff"), ("canopy", "Canal ferry")):
        add("boat_" + key, name, frames(boat, key), (60, 18), fps=2)
    add("raft", "Bamboo raft", raft(False), (48, 22))
    add("raft_cargo", "Cargo raft", raft(True), (48, 22))
    add("mooring", "Mooring post", mooring(False), (9, 6))
    add("mooring_rope", "Quayside rope", mooring(True), (44, 6))
    add("fish_rack", "Drying fish", drying_rack(), (35, 8))
    add("planks", "Dock planks", deck(24, 24, "along"), layer="ground")
    add("planks_cross", "Crosswise planks", deck(24, 24, "across"), layer="ground")
    add("dock", "Wide landing dock", deck(72, 48, "wharf"), layer="ground")
    add("pier", "Narrow fishing pier", deck(24, 48, "pier"), layer="ground")
    add("gangway", "Plank footbridge", deck(72, 24, "across"), layer="ground")

    category = "Garden"
    add("well", "Jade roof well", well(True), (38, 20))
    add("well_rustic", "Farm well", well(False), (38, 20))
    add("fountain", "Courtyard fountain", frames(fountain, False), (41, 17), fps=5)
    add("bamboo_spring", "Bamboo spring", frames(fountain, True), (41, 17), fps=5)
    add("pump", "Hand pump", pump(), (14, 8))
    for key, name in (("rail", "Split rail fence"), ("picket", "Picket fence"),
                      ("bamboo", "Bamboo fence"), ("wall", "Tiled stone wall")):
        add("fence_" + key, name, fence(key), (24, 6))
        add("fence_" + key + "_side", name + " · side", fence(key, True), (8, 24))
    add("garden_gate", "Garden gate", gate(), (48, 7))
    add("lotus_bowl", "Porcelain lotus bowl", lotus_bowl(), (23, 12))
    add("scarecrow", "Smiling scarecrow", scarecrow(), (10, 7))
    add("watering_can", "Jade watering can", watering_can(), (17, 9))
    for key, name in (("spade", "Garden spade"), ("rake", "Garden rake"), ("broom", "Straw broom")):
        add(key, name, tool(key), (9, 5))
