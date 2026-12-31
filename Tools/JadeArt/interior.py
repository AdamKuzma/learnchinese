"""Jade village interiors. All measurements are in native 1x pixels.

Front elevations have vertical sides; horizontal circles project to ellipses.
Recipes share small construction details (joinery, pottery, cloth, etc.) so
the loose props look the same when they're part of a furnished piece.
"""

from math import cos, pi, sin

from PIL import Image, ImageDraw


INK = "#382f39"
TEAK = ("#562f31", "#754333", "#935038", "#b96a3e", "#d98a4b", "#e8aa61")
ELM = ("#674034", "#895133", "#b46c3f", "#d5924c", "#edb768", "#ffda90")
ROSE = ("#482938", "#663236", "#863a38", "#aa4e38", "#ce7040", "#ef9b53")
GOLD = ("#854735", "#d58a39", "#ffce64", "#fff1a1")
JADE = ("#25484a", "#306464", "#398581", "#55a69a", "#84cbbb", "#b7e5c7")
RED = ("#6c2a3b", "#95303b", "#bf3938", "#de503b", "#f77b45", "#ffa661")
BLUE = ("#293f5c", "#34587c", "#4c7e9d", "#71a3b5", "#a2cfce", "#d7e9d4")
IVORY = ("#8c6353", "#b48b6b", "#d2ae83", "#e6cc97", "#f8e2af", "#fff2cc")
PLUM = ("#53334d", "#75405b", "#99536a", "#bc7080", "#df9a94", "#ffd1b1")
CELADON = ("#415653", "#71887c", "#9db09a", "#bdd0b1", "#dce2bf", "#fff5cc")
CHINA = ("#455062", "#6c8290", "#9ab3b5", "#bfd4cd", "#e4ecda", "#fffbe0")
IRON = ("#242635", "#373746", "#515261", "#6c7076", "#929697", "#c0c5b8")
LEAF = ("#25484a", "#345939", "#48794b", "#76a547", "#aed45b", "#e0ea7c")
CREAM = IVORY[-1]
SHADOW = (45, 26, 39, 72)


class Sprite:
    """Inclusive line endpoints, width/height for everything else."""

    def __init__(self, w, h):
        self.image = Image.new("RGBA", (w, h))
        self.draw = ImageDraw.Draw(self.image)

    def p(self, x, y, c):
        self.draw.point((x, y), c)

    def l(self, c, *points):
        self.draw.line(points, fill=c)

    def poly(self, c, *points, edge=None):
        self.draw.polygon(points, fill=c, outline=edge)

    def r(self, x, y, w, h, c, edge=None):
        assert w > 0 and h > 0
        self.draw.rectangle((x, y, x+w-1, y+h-1), fill=c, outline=edge)

    def o(self, x, y, w, h, c, edge=None):
        assert w > 0 and h > 0
        self.draw.ellipse((x, y, x+w-1, y+h-1), fill=c, outline=edge)

    def cut(self, x, y, w, h, c, edge=None):
        """Square corners snipped by a single pixel."""
        a, b = x+w-1, y+h-1
        self.poly(c, x+1, y, a-1, y, a, y+1, a, b-1, a-1, b,
                  x+1, b, x, b-1, x, y+1, edge=edge)

    def paste(self, other, x, y):
        self.image.alpha_composite(other.image, (x, y))

    def shadow(self, x, y, w, h):
        self.o(x, y, w, h, SHADOW)


def grain(s, x, y, w, h, wood, tone=3):
    """Irregular short streaks, with the occasional split in a growth ring."""
    for dy in range(h):
        n = 53 * (y+dy) + 59 * x + 13 * w
        for dx in range((n ^ (n >> 2)) % 12, w, 13 + n % 7):
            n = (n * 2039 + dx * 17) % 997
            size = min(2 + n % 6, w - dx)
            s.r(x+dx, y+dy, size, 1, wood[tone + (1 if n % 3 else -1)])
            if size >= 5 and dy and n % 4 == 0:
                s.r(x+dx+2, y+dy-1, 2, 1, wood[tone-1])


def plank(s, x, y, w, depth, wood=TEAK):
    """Polished top, dark bevel, bead along the front."""
    s.cut(x, y, w, depth+3, wood[1], INK)
    s.cut(x+1, y+1, w-2, depth, wood[4])
    grain(s, x+2, y+2, w-4, depth-2, wood, 4)
    s.l(wood[5], x+1, y+depth-1, x+1, y+2, x+2, y+1, x+w-3, y+1)
    s.r(x+2, y+depth, w-4, 1, wood[5])
    s.r(x+2, y+depth+1, w-4, 1, wood[2])
    s.r(x+3, y+depth+1, w//3, 1, wood[3])


def panel(s, x, y, w, h, wood=TEAK):
    s.r(x, y, w, h, wood[2], wood[0])
    s.l(wood[4], x+1, y+h-2, x+1, y+1, x+w-2, y+1)
    if w >= 8 and h >= 7:
        s.r(x+2, y+2, w-4, h-4, wood[3], wood[1])
        grain(s, x+3, y+3, w-6, h-6, wood, 3)
        s.r(x+3, y+h-3, w-6, 1, wood[4])


def pull(s, x, y):
    s.r(x-1, y, 3, 3, TEAK[0])
    s.r(x-1, y, 3, 1, GOLD[1])
    s.p(x, y, GOLD[3])
    s.p(x, y+1, GOLD[2])


def leg(s, x, y, h, wood=TEAK):
    s.r(x, y, 4, h, wood[1], INK)
    s.r(x+1, y+1, 1, h-2, wood[3])
    s.r(x, y+h-3, 4, 1, wood[0])
    s.p(x+1, y+h-3, wood[4])


def flower(s, x, y, petals=RED, heart=GOLD[2]):
    for dx, dy in ((0, -2), (2, -1), (1, 1), (-1, 1), (-2, -1)):
        s.r(x+dx, y+dy, 2, 2, petals[4 if dx <= 0 else 3])
    s.r(x, y, 2, 1, heart)


def diamond(s, x, y, rx, ry, fill, edge=None):
    s.poly(fill, x, y-ry, x+rx, y, x, y+ry, x-rx, y, edge=edge)


def cloth(s, x, y, w, h, pal):
    s.cut(x, y, w, h, pal[1], INK)
    s.cut(x+1, y+1, w-3, h-3, pal[3])
    s.l(pal[4], x+1, y+h-4, x+1, y+2, x+2, y+1, x+w-4, y+1)
    s.l(pal[2], x+3, y+h-3, x+w-4, y+h-3, x+w-3, y+h-4, x+w-3, y+3)
    s.r(x+3, y+2, max(1, w//4), 1, pal[4])
    s.p(x+2, y+2, pal[5])


def cushion(s, x, y, pal):
    cloth(s, x, y, 11, 10, pal)
    diamond(s, x+5, y+4, 3, 2, pal[2], IVORY[3])
    s.p(x+5, y+4, GOLD[3])


def rug(w, h, pal, round_mat=False):
    s = Sprite(w, h)
    cx, cy = w//2, h//2
    if round_mat:
        for j, c in enumerate((INK, ELM[2], ELM[5], ELM[3], pal[1], pal[4], pal[2])):
            s.o(j*2, j, w-4*j, h-2*j, c)
        for i in range(16):
            a = i*pi/8
            x, y = cx + round(cos(a)*(cx-8)), cy + round(sin(a)*(cy-5))
            s.l(ELM[1], x, y, x+round(6*cos(a)), y+round(3*sin(a)))
        for i in range(8):
            a = pi*i/4
            x, y = cx+round(cos(a)*8), cy+round(sin(a)*5)
            diamond(s, x, y, 6, 3, pal[4], pal[0])
        diamond(s, cx, cy, 6, 3, ELM[5], ELM[2])
        return s
    for y in range(1, h-1, 2):
        for x in (0, w-4):
            s.r(x, y, 4, 2, IVORY[0])
            s.r(x+y%3//2, y, 3, 1, IVORY[4])
    for j, c in enumerate((INK, pal[1], IVORY[3], pal[2], pal[2], pal[1], IVORY[3], pal[0], pal[2])):
        s.cut(3+j, j, w-6-2*j, h-2*j, c)
    for x in range(8, w-7, 4):
        for y in (4, h-5):
            s.r(x, y-1, 2, 2, pal[4])
            s.p(x-1, y, IVORY[4])
    for y in range(8, h-7, 4):
        for x in (7, w-8):
            s.r(x-1, y, 2, 2, pal[4])
    for y in range(10, h-9, 4):
        for x in range(13+y%8, w-12, 8):
            s.p(x, y, pal[3])
            s.p(x+1, y, pal[1])
    for x in (14, w-15):
        for y in (11, h-12):
            flower(s, x, y, IVORY, pal[1])
    for sign in (-1, 1):
        diamond(s, cx+sign*(cx-19), cy, 7, 5, pal[1], pal[3])
        diamond(s, cx+sign*(cx-19), cy, 4, 3, pal[4], IVORY[3])
    for rx, ry, c in ((18, 11, pal[0]), (16, 10, IVORY[3]), (14, 9, pal[1]),
                      (11, 7, pal[3]), (9, 6, pal[2])):
        diamond(s, cx, cy, rx, ry, c)
    for dx, dy in ((0, -5), (0, 5), (8, 0), (-8, 0)):
        diamond(s, cx+dx, cy+dy, 2, 1, IVORY[4])
    flower(s, cx, cy, IVORY, pal[0])
    return s


def sofa(pal, single=False):
    w = 30 if single else 54
    s = Sprite(w, 36)
    s.shadow(1, 24, w-1, 12)
    for x in (3, w-7):
        leg(s, x, 25, 10)
    s.cut(1, 1, w-2, 31, TEAK[2], INK)
    s.r(2, 28, w-4, 1, TEAK[5])
    panel(s, 4, 29, w-8, 3)
    cells = 1 if single else 3
    span = (w-6)//cells
    for i in range(cells):
        x = 3 + i*span
        cloth(s, x, 0, span+1, 19, pal)
        for dx in (span//3, 2*span//3):
            s.r(x+dx, 7, 2, 2, pal[2])
            s.p(x+dx+1, 9, pal[4])
        cloth(s, x, 16, span+1, 12, pal)
        s.r(x+2, 23, span-4, 1, pal[4])
        s.r(x+3, 25, span-5, 1, pal[2])
    cushion(s, 6, 10, RED if pal == JADE else JADE)
    if not single:
        cushion(s, w-17, 9, IVORY)
    for x in (0, w-7):
        cloth(s, x, 11, 7, 18, pal)
        s.r(x+1, 20, 5, 1, pal[4])
        s.cut(x+1, 21, 5, 6, pal[2], pal[0])
        s.p(x+2, 22, pal[5])
    return s


def chair(style):
    if style == "stool":
        s = Sprite(17, 16)
        s.shadow(1, 10, 16, 6)
        for x in (3, 10):
            leg(s, x, 4, 11)
        s.o(0, 2, 17, 9, TEAK[2], INK)
        s.o(0, 0, 17, 9, TEAK[4], INK)
        s.o(2, 1, 13, 6, ELM[4], ELM[5])
        s.l(ELM[3], 5, 2, 5, 5, 11, 5, 11, 2)
        return s
    side = style in ("left", "right")
    w = 18 if side else 20
    s = Sprite(w, 31)
    s.shadow(1, 22, w-1, 9)
    for x in (2, w-6):
        leg(s, x, 14, 11)
        leg(s, x, 19, 11)
    s.r(5, 25, w-10, 2, TEAK[1])
    s.r(5, 25, w-10, 1, TEAK[4])

    def back(y):
        for x in (1, 15):
            leg(s, x, y+1, 16)
        panel(s, 6, y+3, 8, 11)
        if style == "front":
            diamond(s, 9, y+8, 2, 2, GOLD[2])
        else:
            s.r(4, y+11, 12, 3, TEAK[3], TEAK[0])
            s.r(5, y+12, 6, 1, TEAK[4])
        plank(s, 0, y, 20, 3)
    if style == "front":
        back(0)
    plank(s, 0, 14, w, 7)
    s.cut(2, 15, w-4, 6, JADE[3], JADE[0])
    s.r(4, 16, w-8, 1, JADE[4])
    if style == "back":
        back(8)
        s.image = s.image.crop((0, 8, w, 31))
    if side:
        x = 0 if style == "right" else w-5
        for y in (1, 7):
            leg(s, x, y, 16)
        plank(s, x, 0, 5, 8)
        s.r(x+1, 9, 2, 8, TEAK[3])
        s.r(x+1, 12, 1, 3, TEAK[5])
    return s


def table(w, h, depth, wood=TEAK):
    s = Sprite(w, h)
    s.shadow(2, h-depth//2-2, w-2, depth//2+2)
    for x in (3, w-7):
        leg(s, x, 3, h-depth+1, wood)
        leg(s, x, depth+1, h-depth-2, wood)
    panel(s, 4, depth+1, w-8, 6, wood)
    for x in (7, w-8):
        d = 1 if x == 7 else -1
        s.l(wood[1], x, depth+8, x+3*d, depth+6)
        s.p(x+d, depth+7, wood[4])
    plank(s, 0, 0, w, depth, wood)
    return s


def tea(s, x, y):
    """Lidded clay teapot and two porcelain cups on a lacquer tray."""
    s.cut(x, y+7, 24, 9, ROSE[1], INK)
    s.cut(x+1, y+8, 22, 6, ROSE[2], ROSE[4])
    s.r(x+2, y+14, 20, 1, GOLD[1])
    s.o(x+15, y+3, 6, 6, None, INK)
    s.l(INK, x+10, y+8, x+7, y+4, x+5, y+4)
    s.l(ROSE[4], x+10, y+7, x+7, y+3, x+5, y+3)
    s.o(x+8, y+2, 10, 9, ROSE[2], INK)
    s.o(x+9, y+3, 7, 6, ROSE[3])
    s.r(x+10, y+5, 2, 2, ROSE[5])
    s.cut(x+9, y+1, 8, 3, ROSE[4], ROSE[0])
    s.r(x+12, y, 2, 2, ROSE[0])
    for dx, dy in ((3, 8), (16, 9)):
        s.cut(x+dx, y+dy, 5, 5, CHINA[3], CHINA[0])
        s.r(x+dx, y+dy, 5, 1, CHINA[5])
        s.r(x+dx+1, y+dy+1, 3, 1, ELM[2])
        s.p(x+dx+1, y+dy+2, CHINA[5])


def dining(style):
    s = Sprite(52, 36)
    s.shadow(5, 20, 46, 16)
    s.o(12, 25, 28, 10, TEAK[2], INK)
    s.o(12, 24, 28, 8, TEAK[4], TEAK[0])
    s.cut(19, 17, 14, 13, TEAK[2], INK)
    panel(s, 21, 20, 10, 9)
    s.o(3, 7, 46, 19, TEAK[2], INK)
    for x in range(11, 43, 5):
        s.r(x, 20 if x in (11, 41) else 22, 2, 2, GOLD[1])
    for y, c, edge in ((5, TEAK[2], INK), (3, TEAK[4], INK), (2, TEAK[4], TEAK[0])):
        s.o(0, y, 52, 20, c, edge)
    s.o(2, 3, 48, 18, None, TEAK[5])
    s.o(5, 4, 42, 15, None, TEAK[3])
    grain(s, 9, 7, 34, 10, TEAK, 4)
    if style == "tea":
        s.o(10, 5, 32, 14, JADE[1], IVORY[4])
        tea(s, 14, 1)
    if style == "meal":
        plate(s, 26, 13, "dumplings")
        for x in (6, 38):
            bowl(s, x, 6, "rice")
            s.l(ROSE[0], x+1, 15, x+10, 17)
            s.l(ROSE[1], x+1, 17, x+10, 19)
    return s


def books(s, x, bottom, w):
    colors = (JADE, RED, ELM, BLUE, IVORY, PLUM, JADE, BLUE)
    i = bottom % 5
    while w > 1:
        pal = colors[i % len(colors)]
        bw = min(w, 3 + i % 2)
        h = 7 + (i*7 + bottom) % 4
        y = bottom-h+1
        s.r(x, y, bw, h, pal[1])
        s.r(x, y, bw-1, h-1, pal[3])
        s.r(x, y+1, bw-1, 1, pal[5])
        s.r(x, bottom-2, bw-1, 1, GOLD[2])
        s.r(x+bw-1, y, 1, h, INK)
        x, w, i = x+bw, w-bw, i+1


def stack(s, x, bottom, count):
    for i, pal in enumerate((RED, JADE, BLUE, ELM)[:count]):
        dx = x + i % 2
        y = bottom-4*i-3
        s.r(dx, y, 12, 4, pal[1], INK)
        s.r(dx+1, y, 10, 1, pal[3])
        s.r(dx+3, y+1, 8, 2, IVORY[3])
        s.r(dx+3, y+1, 6, 1, IVORY[5])
        s.p(dx+1, y+1, pal[4])


def case(w, h, depth, wood=TEAK):
    s = Sprite(w, h)
    s.shadow(2, h-8, w-2, 8)
    for x in (3, w-7):
        leg(s, x, h-9, 8, wood)
    s.r(1, depth, w-2, h-depth-5, wood[2], INK)
    s.r(3, depth+2, w-6, h-depth-10, wood[0], wood[1])
    for x in (2, w-4):
        s.r(x, depth+2, 1, h-depth-8, wood[4])
    s.r(2, h-7, w-4, 1, wood[4])
    plank(s, 0, 0, w, depth, wood)
    return s


def bookcase(style):
    s = case(44, 55, 5)
    for i, y in enumerate((20, 34, 48)):
        s.r(4, y-4, 36, 4, TEAK[1])
        s.r(3, y, 38, 2, TEAK[3])
        s.r(3, y, 38, 1, TEAK[5])
        if style == "library":
            if i == 1:
                stack(s, 6, y-1, 2)
                books(s, 23, y-1, 16)
            else:
                books(s, 5, y-1, 18 + 7*i)
                if not i:
                    vase(s, 31, y-1, CHINA)
        else:
            for x in (10, 22, 34):
                if i == 0:
                    vase(s, x, y-1, CELADON if x == 22 else CHINA)
                elif i == 1:
                    jar(s, x, y-1, RED if x == 10 else JADE)
                else:
                    bowl(s, x-4, y-8, "empty")
                    bowl(s, x-4, y-12, "empty")
    return s


def cabinet(style, w=44, h=27, wood=TEAK):
    s = case(w, h, 6, wood)
    mid = w//2
    for x in (4, mid):
        if style == "drawers":
            for y in range(9, h-9, 8):
                panel(s, x, y, mid-4, 8, wood)
                pull(s, x+mid//2-2, y+3)
        else:
            panel(s, x, 9, mid-4, h-16, wood)
            if style == "wardrobe":
                panel(s, x+2, 12, mid-8, h-23, wood)
                for y in (15, h-15):
                    diamond(s, x+mid//2-2, y, 3, 2, wood[1], wood[4])
            pull(s, mid-3 if x == 4 else mid+2, h//2)
    if style == "wardrobe":
        s.o(mid-5, h//2-3, 10, 9, GOLD[1], TEAK[0])
        s.o(mid-4, h//2-2, 8, 7, GOLD[0], GOLD[2])
        s.r(mid-1, h//2-3, 2, 9, TEAK[0])
        for x in (mid-3, mid+2):
            pull(s, x, h//2)
    if style == "hanging":
        s.image = s.image.crop((0, 0, w, h-4))
    return s


def desk():
    s = Sprite(50, 38)
    s.paste(table(50, 30, 11), 0, 8)
    for y in (21, 28):
        panel(s, 30, y, 15, 8)
        pull(s, 37, y+3)
    s.r(4, 21, 25, 3, TEAK[1])
    s.r(4, 21, 25, 1, TEAK[4])
    pull(s, 16, 22)
    stack(s, 4, 14, 3)
    s.poly(IVORY[1], 20, 10, 33, 11, 30, 19, 17, 18)
    s.poly(CREAM, 20, 9, 33, 10, 30, 18, 17, 17)
    for i in range(4):
        s.r(22-i, 11+i, 6-i, 1, IVORY[2])
    s.l(INK, 26, 17, 35, 12)
    s.l(ELM[2], 28, 16, 36, 12)
    for dx in (-4, 1, 3):
        s.l(TEAK[0], 41, 10, 41+dx, abs(dx)-1)
        s.r(41+dx, abs(dx)-1, 2, 2, INK)
    s.cut(38, 7, 7, 8, JADE[2], INK)
    s.r(39, 8, 5, 1, JADE[5])
    s.r(39, 10, 1, 3, JADE[4])
    return s


def tv():
    s = Sprite(36, 25)
    s.shadow(3, 20, 31, 5)
    s.cut(9, 20, 18, 4, IRON[2], INK)
    s.r(14, 17, 8, 5, IRON[1])
    s.cut(0, 0, 36, 21, IRON[1], INK)
    s.r(2, 1, 32, 1, IRON[3])
    s.r(2, 2, 32, 16, BLUE[0], IRON[0])
    s.poly("#3d566b", 3, 3, 22, 3, 8, 16, 3, 16)
    s.poly("#537184", 3, 3, 11, 3, 3, 11)
    s.l("#466378", 13, 16, 26, 3)
    s.r(16, 19, 4, 1, IRON[4])
    s.p(32, 19, RED[4])
    return s


def curtain(w, h, pal):
    s = Sprite(w, h)
    s.r(1, 1, w-2, 3, TEAK[3], INK)
    for x in (0, w-5):
        s.o(x, 0, 5, 5, GOLD[1], INK)
        s.p(x+1, 1, GOLD[3])
    tie = 3*h//5
    for y in range(3, h):
        span = 6 + ((tie-y)**2 * (w//2-8)) // (tie-3)**2
        for i in range(span):
            fold = i*16//span
            for x in (2+i, w-3-i):
                c = pal[(1, 3, 4, 3, 2)[fold % 5]]
                if i in (0, span-1) or y in (h-1, 3):
                    c = INK
                elif y in (h-4, h-3) or i == span-2:
                    c = GOLD[1 if y == h-3 else 2]
                elif y < 7 or y == tie+2:
                    c = pal[1]
                s.p(x, y, c)
    for x in (2, w-8):
        s.r(x, tie-1, 6, 3, GOLD[1], TEAK[0])
        s.r(x+1, tie, 4, 1, GOLD[3])
    for x in (8, w-9):
        s.l(GOLD[1], x, tie, x, tie+5)
        s.cut(x-1, tie+4, 3, 5, GOLD[2], GOLD[0])
    return s


def bed(pal, double=False, canopy=False):
    w = 50 if double else 32
    wood = ROSE if canopy else TEAK
    s = Sprite(w, 52)
    s.shadow(1, 42, w-1, 10)
    s.cut(0, 0, w, 48, wood[2], INK)
    for x in (1, w-5):
        leg(s, x, 37, 14, wood)
        leg(s, x, 2, 16, wood)
        s.cut(x-1, 0, 6, 5, wood[4], wood[0])
        s.p(x+1, 1, GOLD[3])
    panel(s, 5, 1, w-10, 13, wood)
    for x in range(w//2-6, w//2+7, 6):
        diamond(s, x, 6, 3, 2, wood[1], wood[5])
    cloth(s, 1, 10, w-2, 35, IVORY)
    for x in ((4, 25) if double else (5,)):
        cloth(s, x, 9, 22, 12, IVORY)
        s.cut(x+2, 10, 17, 8, IVORY[4])
        s.r(x+4, 10, 11, 1, IVORY[5])
        for dx in (2, 17):
            s.r(x+dx, 12, 1, 5, IVORY[2])
            s.p(x+dx+1, 15, IVORY[5])
    cloth(s, 0, 19, w, 26, pal)
    for x in range(4, w-3, 8):
        s.l(pal[2], x, 24, x-1, 33, x, 40, x, 42)
        s.r(x+1, 37, 1, 5, pal[4])
    for y, start in ((28, 7), (34, 12)):
        for x in range(start, w-4, 10):
            flower(s, x, y, IVORY, pal[0])
            s.l(pal[1], x-2, y+2, x-4, y+1)
            s.p(x+3, y-2, pal[5])
    s.r(2, 38, w-5, 1, pal[4])
    s.r(2, 39, w-5, 1, pal[2])
    s.r(2, 41, w-5, 1, IVORY[3])
    cloth(s, 1, 18, w-2, 7, pal)
    s.r(3, 21, w-6, 1, IVORY[4])
    for x in range(4, w-4, 4):
        s.p(x, 21, pal[1])
        s.p(x+1, 22, pal[5])
    s.r(1, 45, w-2, 1, wood[4])
    s.r(2, 46, w-4, 1, wood[1])
    if not canopy:
        return s
    surround = Sprite(w+8, 68)
    surround.paste(s, 4, 16)
    for x in (3, w+1):
        leg(surround, x, 2, 64, ROSE)
    surround.paste(curtain(w+8, 60, RED), 0, 0)
    for x in range(7, w, 7):
        surround.l(GOLD[0], x, 6, x, 10)
        surround.r(x-1, 10, 3, 3, GOLD[1])
        surround.p(x, 10, GOLD[3])
    plank(surround, 0, 0, w+8, 5, ROSE)
    return surround


def glass(s, x, y, w, h, wood):
    for i, c in enumerate((INK, wood[4], wood[2], wood[0], BLUE[2], BLUE[4])):
        s.o(x+i, y+i, w-2*i, h-2*i, c)
    s.l(BLUE[5], x+5, y+h//2, x+w//2, y+5)
    s.l(CHINA[5], x+6, y+h//2+2, x+w//2+2, y+5)
    s.l(BLUE[3], x+w//2, y+h-6, x+w-6, y+h//2)
    s.r(x+w//2-2, y+1, 5, 1, wood[5])
    s.r(x+1, y+h//2-2, 1, 4, wood[5])


def vanity(standing):
    if standing:
        s = Sprite(24, 42)
        s.shadow(1, 35, 23, 7)
        for x in (0, 20):
            leg(s, x, 14, 27)
            pull(s, x+1, 19)
        s.r(3, 34, 18, 3, TEAK[3], INK)
        glass(s, 2, 0, 20, 36, TEAK)
    else:
        s = Sprite(38, 48)
        glass(s, 6, 0, 26, 29, ROSE)
        s.paste(cabinet("drawers", 38, 24, ROSE), 0, 24)
        for x, pal in ((4, PLUM), (10, JADE), (30, IVORY)):
            y = 19+x % 3
            s.cut(x, y+2, 5, 7, pal[3], INK)
            s.r(x+1, y, 3, 3, GOLD[2], TEAK[0])
            s.r(x+1, y+4, 1, 2, pal[5])
    return s


def linen(pals):
    s = Sprite(19, 6*len(pals)+3)
    s.shadow(0, 6*len(pals)-1, 19, 4)
    for i, pal in enumerate(pals):
        x, y = i % 2, 6*(len(pals)-i-1)
        cloth(s, x, y, 18, 8, pal)
        s.r(x+4, y+1, 1, 5, pal[1])
        s.r(x+5, y+1, 1, 5, IVORY[4])
        s.r(x+14, y+4, 3, 1, pal[1])
    return s


def landscape():
    s = Sprite(42, 26)
    panel(s, 0, 0, 42, 26, ROSE)
    for x in (0, 41):
        for y in (0, 25):
            s.p(x, y, (0, 0, 0, 0))
            s.p(1 if x == 0 else 40, 1 if y == 0 else 24, GOLD[2])
    s.r(3, 3, 36, 20, IVORY[4], GOLD[2])
    s.o(27, 5, 6, 6, RED[3])
    s.poly(CELADON[3], 4, 12, 11, 6, 16, 12, 20, 9, 27, 16, 4, 16)
    s.poly(JADE[3], 4, 15, 8, 11, 13, 15, 17, 13, 23, 16, 4, 17)
    s.poly(JADE[2], 19, 17, 25, 13, 28, 15, 35, 10, 37, 12, 37, 17)
    s.poly(JADE[0], 28, 17, 33, 15, 37, 12, 37, 17)
    for x, y, w in ((8, 14, 8), (12, 15, 7), (21, 16, 10), (9, 17, 4)):
        s.r(x, y, w, 1, IVORY[4])
    s.r(4, 18, 34, 4, CELADON[3])
    s.r(21, 19, 6, 1, CREAM)
    s.l(INK, 16, 18, 17, 19, 21, 19, 22, 18)
    s.p(19, 17, RED[1])
    s.l(INK, 5, 21, 13, 21, 8, 19, 5, 19)
    s.l(TEAK[0], 8, 19, 9, 14, 7, 11)
    for x, y in ((5, 10), (9, 12), (5, 14)):
        s.o(x, y, 5, 2, JADE[0])
    s.r(35, 5, 2, 3, RED[2])
    return s


def scroll():
    s = Sprite(19, 37)
    s.l(TEAK[1], 3, 5, 9, 0, 15, 5)
    s.r(2, 5, 15, 31, JADE[2], JADE[0])
    for y in (4, 34):
        s.cut(0, y, 19, 3, ELM[4], INK)
    s.r(4, 9, 11, 22, CREAM, GOLD[2])
    s.l(INK, 6, 29, 8, 24, 7, 21, 10, 15, 9, 12)
    s.l(TEAK[1], 8, 24, 12, 21, 12, 18)
    s.l(INK, 8, 19, 5, 15)
    for x, y in ((6, 15), (11, 13), (11, 19), (8, 22)):
        s.o(x-1, y-1, 3, 3, RED[3])
        s.p(x, y, GOLD[2])
    s.r(11, 27, 2, 2, RED[2])
    return s


def blessing():
    s = Sprite(23, 23)
    diamond(s, 11, 11, 11, 11, RED[2], RED[0])
    diamond(s, 11, 11, 9, 9, RED[3], GOLD[1])
    # 福, rendered directly at sprite resolution to avoid system fonts.
    for y, row in enumerate(("01000111111", "00100000000", "00000111110",
                             "11110100010", "00100111110", "01000000000",
                             "01110111111", "11010100101", "01000111111",
                             "01000100101", "01000111111")):
        for x, bit in enumerate(row):
            if bit == "1":
                s.p(6+x, 6+y, GOLD[3])
    return s


def knot():
    s = Sprite(15, 30)
    s.l(RED[0], 7, 0, 5, 4, 7, 6, 9, 4, 7, 0)
    for i, j in ((0, 0), (4, 0), (0, 4), (4, 4)):
        diamond(s, 5+i, 9+j, 5, 5, None, RED[0])
        diamond(s, 5+i, 9+j, 4, 4, None, RED[3])
    for x in (3, 7, 11):
        s.r(x-1, 10, 2, 2, GOLD[2])
    s.r(6, 17, 3, 4, GOLD[2], TEAK[1])
    for x in (5, 8):
        s.cut(x, 20, 3, 10, RED[3], RED[1])
        s.p(x+1, 22, GOLD[2])
    return s


def clock(wall):
    s = Sprite(17, 18 if wall else 15)
    if not wall:
        for x in (1, 10):
            s.o(x, 0, 6, 5, RED[3], INK)
            s.r(x+1, 12, 3, 3, INK)
    y = 8
    for r, c in ((8 if wall else 6, INK), (7 if wall else 5, TEAK[3] if wall else RED[3]),
                 (6 if wall else 4, GOLD[2]), (5 if wall else 4, CREAM)):
        s.o(8-r, y-r, r*2+1, r*2+1, c)
    if wall:
        for i in range(12):
            s.p(8+round(4.5*cos(pi*i/6)), y+round(4.5*sin(pi*i/6)), TEAK[1])
    s.l(INK, 6, y-2, 8, y, 11, y-2)
    s.p(8, y, RED[2])
    return s


def vase(s, x, y, pal):
    """Blue and white or celadon, 11 x 12, centered at base."""
    s.r(x-3, y-2, 7, 3, pal[2], INK)
    s.o(x-5, y-8, 11, 8, pal[2], INK)
    s.o(x-4, y-8, 8, 7, pal[4])
    s.r(x-2, y-10, 5, 4, pal[3], INK)
    s.r(x-1, y-9, 3, 4, pal[4])
    s.cut(x-3, y-11, 7, 3, pal[5], INK)
    s.r(x-1, y-10, 3, 1, pal[1])
    accent = BLUE[1] if pal == CHINA else JADE[2]
    s.l(accent, x-4, y-6, x-2, y-3, x, y-5, x+2, y-3, x+4, y-6)
    s.r(x-1, y-7, 3, 1, accent)
    s.r(x-3, y-6, 1, 2, pal[5])
    s.r(x-2, y-1, 4, 1, pal[3])


def jar(s, x, y, pal):
    s.cut(x-4, y-8, 9, 9, pal[1], INK)
    s.cut(x-3, y-7, 6, 7, pal[3])
    s.r(x-3, y-6, 1, 4, pal[4])
    s.cut(x-4, y-10, 9, 4, ELM[3], INK)
    s.r(x-2, y-9, 5, 1, ELM[5])
    diamond(s, x, y-4, 2, 2, IVORY[4])
    s.p(x, y-4, RED[2])


def bowl(s, x, y, filling):
    s.o(x, y+2, 10, 8, CHINA[2], INK)
    s.o(x+1, y+3, 6, 5, CHINA[4])
    s.o(x, y+2, 10, 5, CHINA[3], CHINA[0])
    s.o(x+1, y+3, 8, 3, CHINA[5])
    s.r(x+3, y+8, 4, 1, BLUE[1])
    if filling == "rice":
        s.o(x+1, y, 8, 6, CREAM, IVORY[2])
        s.r(x+3, y+1, 3, 1, CHINA[5])
        s.p(x+3, y+3, IVORY[2])
        s.p(x+6, y+2, IVORY[2])
    if filling == "noodles":
        s.o(x+1, y+2, 8, 4, ELM[2])
        s.l(CREAM, x+2, y+4, x+3, y+2, x+5, y+4, x+7, y+2)
        s.p(x+6, y+4, LEAF[2])
        s.p(x+4, y+4, RED[3])


def plate(s, x, y, topping):
    s.o(x-9, y-4, 19, 10, CHINA[2], INK)
    s.o(x-9, y-5, 19, 9, CHINA[4], CHINA[0])
    s.o(x-7, y-4, 15, 7, CHINA[3], BLUE[2])
    s.o(x-6, y-3, 13, 5, CHINA[5])
    if topping == "dumplings":
        for dx, dy in ((-6, -4), (-1, -5), (2, -3), (-4, -1)):
            s.cut(x+dx, y+dy, 6, 4, IVORY[4], ELM[2])
            s.r(x+dx+1, y+dy, 3, 2, CREAM)
            s.p(x+dx+2, y+dy, IVORY[2])
    elif topping == "oranges":
        for dx, dy in ((-3, -7), (-6, -4), (1, -4), (-2, -2)):
            s.o(x+dx, y+dy, 6, 5, "#ed802b", ROSE[2])
            s.r(x+dx+1, y+dy+1, 2, 1, GOLD[2])
            s.p(x+dx+3, y+dy, LEAF[2])


def pot(s, x, y, kind):
    """22 x 14; the same cookware fits the cooker and the worktop."""
    wok = kind == "wok"
    pal = IRON if wok else ROSE if kind == "clay" else CHINA
    s.cut(x, y+4, 22, 5, None, INK)
    s.o(x+3, y+4, 16, 10, pal[1], INK)
    if not wok:
        s.r(x+3, y+4, 16, 7, pal[2], INK)
        s.cut(x+4, y+5, 12, 7, pal[3])
        s.r(x+5, y+6, 2, 5, pal[4])
        s.r(x+8, y+7, 1, 5, pal[4])
    s.o(x+2, y+2, 18, 8, pal[1], INK)
    s.o(x+3, y+2, 16, 7, pal[2], pal[4])
    if wok:
        s.o(x+5, y+3, 12, 5, pal[1])
        s.r(x+8, y+6, 5, 1, pal[3])
        s.p(x+4, y+4, pal[5])
    else:
        s.o(x+4, y+1, 14, 7, pal[3], pal[1])
        s.r(x+6, y+3, 3, 1, pal[5])
        s.r(x+9, y, 4, 4, pal[1], INK)
        s.r(x+10, y+1, 2, 1, pal[4])


def steamer():
    s = Sprite(20, 17)
    s.shadow(1, 11, 19, 6)
    for y in (5, 1):
        s.o(0, y+3, 20, 8, ELM[3], INK)
        s.r(0, y+3, 20, 5, ELM[3])
        for x in (0, 2, 4, 13, 16, 19):
            s.r(x, y+3, 1, 5, INK if x in (0, 19) else ELM[1])
        s.r(6, y+8, 7, 1, ELM[4])
    s.o(0, 0, 20, 10, ELM[4], INK)
    s.o(2, 1, 16, 8, ELM[2], ELM[5])
    for x, y in ((4, 1), (10, 1), (7, 4)):
        s.o(x, y, 6, 5, IVORY[5], IVORY[1])
        s.r(x+2, y+1, 2, 1, IVORY[2])
    return s


def produce(kind):
    s = Sprite(24, 17)
    s.shadow(1, 11, 23, 6)
    s.o(0, 4, 24, 12, ELM[2], INK)
    s.o(0, 3, 24, 10, ELM[1], ELM[5])
    for i, x in enumerate((5, 11, 18, 8, 15)):
        y = (2 if i < 3 else 6) - i % 2
        if kind == "greens":
            for dx in (-2, 2, 0):
                sy = y + (2 if dx else 0)
                s.o(x+dx-2, sy, 5, 6, LEAF[3], LEAF[1])
                s.l(LEAF[4], x+dx-1, sy+1, x+dx, sy+3)
                s.l(CELADON[4], x, y+7, x+dx, sy+4)
        elif kind == "radish":
            s.o(x-3, y+1, 7, 7, IVORY[5], TEAK[1])
            s.r(x-1, y+1, 4, 2, RED[3])
            s.l(LEAF[2], x-2, y-1, x, y+1, x+2, y)
        else:
            s.o(x-3, y, 7, 6, ELM[3], TEAK[0])
            s.r(x-1, y+4, 3, 3, IVORY[4])
            s.r(x-2, y+1, 3, 1, ELM[5])
    for x in range(1, 23):
        y = 12 - (x-12)**2//28
        s.r(x, y, 1, 2, ELM[4])
        s.p(x, y-1, TEAK[0])
        s.p(x, y, ELM[5 if x % 3 else 2])
        s.p(x, y+2, ELM[1])
    return s


def board():
    s = Sprite(23, 13)
    plank(s, 0, 2, 23, 8, ELM)
    s.r(2, 5, 2, 3, ELM[0])
    s.l(LEAF[1], 6, 5, 16, 9, 19, 8)
    s.l(LEAF[3], 7, 4, 17, 8, 19, 7)
    for x, y in ((7, 7), (10, 8), (12, 6), (9, 4)):
        s.o(x, y, 4, 3, RED[4], RED[1])
        s.p(x+1, y+1, GOLD[2])
    s.l(TEAK[1], 13, 3, 21, 0)
    s.l(TEAK[0], 14, 3, 21, 1)
    s.o(11, 1, 5, 4, ELM[2], TEAK[0])
    return s


def rack(style):
    s = Sprite(33, 19)
    s.cut(0, 0, 33, 4, TEAK[3], INK)
    s.r(2, 1, 29, 1, TEAK[5])
    for x in (2, 30):
        s.p(x, 2, GOLD[1])
    if style == "towels":
        for x, pal, h in ((4, JADE, 17), (18, IVORY, 14)):
            cloth(s, x, 1, 11, h, pal)
            s.r(x+3, 3, 1, h-4, pal[2])
            s.r(x+1, h-3, 8, 1, pal[5])
            s.r(x+1, h-2, 8, 1, pal[1])
    elif style == "chili":
        for i, x in enumerate((5, 12, 19, 26)):
            s.l(TEAK[0], x, 1, x, 14)
            for j in range(3-i%2):
                for dx in (-1, 1):
                    y = 5+j*4
                    s.l(RED[0], x, y, x+dx*2, y+1, x+dx, y+5)
                    s.r(x+dx, y+1, 1, 3, RED[3])
                    s.p(x+dx, y+1, RED[5])
                    s.p(x, y, LEAF[2])
    else:
        for i, x in enumerate((5, 12, 20, 27)):
            pal = ELM if i == 1 else IRON
            s.r(x-1, 2, 3, 12, pal[4], INK)
            s.p(x, 2, GOLD[3])
            if i == 2:
                s.cut(x-2, 11, 5, 7, pal[4], INK)
                s.r(x, 13, 1, 3, pal[2])
            else:
                s.o(x-3, 10, 7, 7+i%2, pal[3], INK)
                s.r(x-1, 11, 3, 1, pal[5])
                if i == 3:
                    s.r(x-1, 13, 3, 3, pal[1])
    return s


def tap(s, x, y):
    s.cut(x, y+5, 5, 5, IRON[4], INK)
    s.r(x+5, y+3, 1, 2, CHINA[4])
    s.l(INK, x, y+7, x, y+1, x+1, y, x+6, y, x+7, y+1, x+7, y+5)
    s.l(INK, x+3, y+6, x+3, y+3, x+4, y+3, x+4, y+5, x+7, y+5)
    s.l(CHINA[3], x+2, y+7, x+2, y+2, x+6, y+2, x+6, y+4)
    s.l(CHINA[5], x+1, y+6, x+1, y+1, x+6, y+1)


def basin(s, x, y, w, h, pal=CHINA):
    for i, c in enumerate((pal[0], pal[5], pal[1], pal[2])):
        s.cut(x+i, y+i, w-2*i, h-2*i, c)
    s.r(x+4, y+h-4, w-8, 1, pal[3])
    s.r(x+w//2-1, y+h//2, 3, 1, pal[0])
    s.r(x+2, y+h-2, w-4, 1, pal[4])


def kitchen(mode):
    w = 48 if mode in ("prep", "double") else 24
    top = {"sink": 6, "wok": 7, "prep": 8}.get(mode, 0)
    s = Sprite(w, top+28)
    s.paste(case(w, 28, 8, ELM), 0, top)
    for x in range(3, w-3, w//2-3):
        panel(s, x, top+11, w//2-3, 11, ELM)
        pull(s, x+w//4-2, top+14)
    if mode == "sink":
        basin(s, 2, top, 20, 9)
        tap(s, 6, 0)
    elif mode == "prep":
        s.paste(board(), 2, top-4)
        s.paste(produce("greens"), 24, 0)
    elif mode in ("oven", "wok"):
        s.cut(0, top, w, 12, IRON[3], INK)
        for x in (2, 13):
            s.o(x, top+2, 9, 6, IRON[0], IRON[5])
            s.o(x+2, top+3, 5, 4, IRON[2], IRON[1])
        s.r(1, top+9, 22, 15, IRON[4], INK)
        s.cut(3, top+14, 18, 9, IRON[1], INK)
        s.poly(IRON[2], 4, top+15, 12, top+15, 7, top+21, 4, top+21)
        s.r(5, top+15, 14, 1, IRON[5])
        for x in (4, 10, 16):
            s.cut(x, top+10, 4, 3, RED[3] if x == 4 else IRON[4], INK)
        if mode == "wok":
            pot(s, 1, 0, "wok")
    return s


def fridge():
    s = Sprite(24, 45)
    s.shadow(1, 38, 23, 7)
    s.cut(0, 0, 24, 44, JADE[0], INK)
    s.cut(1, 1, 22, 8, CELADON[4])
    s.r(3, 1, 18, 1, CELADON[5])
    for y, h in ((6, 13), (19, 24)):
        cloth(s, 0, y, 24, h, CELADON)
        s.cut(2, y+3, 4, h//2+1, JADE[1], INK)
        s.r(3, y+4, 1, h//2-1, CHINA[5])
    s.r(11, 22, 8, 10, IVORY[0])
    s.r(10, 22, 8, 9, CREAM)
    for y in (25, 27, 29):
        s.r(11, y, 5-y%3, 1, IVORY[2])
    s.o(12, 21, 4, 3, RED[3], RED[0])
    s.r(13, 9, 7, 2, JADE[2])
    return s


def tub():
    s = Sprite(48, 31)
    s.shadow(2, 20, 46, 11)
    for x in (6, 37):
        leg(s, x, 21, 9)
    s.cut(3, 9, 42, 18, CHINA[1], INK)
    s.cut(4, 10, 38, 15, CHINA[3])
    s.cut(6, 15, 30, 9, CHINA[4])
    s.r(7, 19, 3, 4, CHINA[5])
    s.cut(0, 5, 48, 14, CHINA[2], INK)
    s.cut(1, 6, 46, 11, CHINA[5])
    s.cut(3, 7, 42, 9, JADE[1])
    s.cut(4, 9, 40, 6, JADE[3])
    for x, y, w in ((5, 11, 7), (13, 13, 6), (27, 11, 9), (33, 13, 8)):
        s.r(x, y, w, 1, JADE[4])
        s.p(x+1, y, CHINA[5])
    for x, y, size in ((8, 12, 3), (10, 10, 4), (14, 11, 2), (35, 10, 3), (38, 9, 4)):
        s.o(x, y, size, size, CHINA[4], CHINA[5])
    tap(s, 3, 0)
    cloth(s, 29, 14, 12, 11, PLUM)
    s.r(31, 21, 8, 1, IVORY[4])
    return s


def toilet():
    s = Sprite(20, 30)
    s.shadow(1, 23, 19, 7)
    cloth(s, 1, 0, 18, 15, CHINA)
    s.r(2, 5, 16, 1, CHINA[1])
    s.r(3, 6, 12, 1, CHINA[5])
    s.r(8, 2, 4, 2, IRON[3])
    s.cut(4, 17, 12, 12, CHINA[2], INK)
    s.r(5, 20, 7, 7, CHINA[4])
    s.o(1, 12, 18, 14, CHINA[3], INK)
    for x, y, w, h, c in ((0, 10, 20, 13, INK), (1, 11, 18, 11, CHINA[5]),
                          (3, 12, 14, 8, CHINA[1]), (4, 14, 12, 6, CHINA[3]),
                          (6, 16, 8, 4, JADE[4])):
        s.o(x, y, w, h, c)
    s.r(7, 16, 4, 1, CHINA[5])
    return s


def shower():
    s = Sprite(32, 52)
    s.shadow(1, 44, 31, 8)
    s.cut(0, 35, 32, 16, CHINA[2], INK)
    basin(s, 0, 34, 32, 14)
    s.r(7, 4, 3, 33, CHINA[4], INK)
    s.cut(7, 5, 11, 4, CHINA[3], INK)
    s.cut(13, 7, 8, 5, CHINA[3], INK)
    s.r(12, 11, 10, 2, IRON[1])
    s.r(14, 9, 3, 1, CHINA[5])
    for x in range(13, 21, 2):
        s.p(x, 12, CHINA[3])
    s.r(6, 26, 8, 3, IRON[4], INK)
    for x in (4, 11):
        s.o(x, 25, 5, 5, RED[4] if x == 4 else BLUE[3], INK)
        s.p(x+1, 26, CREAM)
    for x in (0, 29):
        s.r(x, 2, 3, 44, IRON[4], INK)
    s.r(1, 1, 30, 3, CHINA[3], INK)
    pane = Sprite(11, 40)
    pane.r(0, 0, 11, 40, (144, 218, 212, 106))
    s.paste(pane, 18, 4)
    s.r(17, 4, 1, 41, IRON[2])
    for y in (7, 13, 32):
        s.l(CHINA[4], 19, y+8, 27, y)
    s.r(19, 21, 3, 10, CHINA[3], INK)
    return s


def bath_cabinet():
    s = Sprite(27, 45)
    s.paste(case(27, 45, 5, CELADON), 0, 0)
    s.paste(linen((JADE, IVORY)), 4, 8)
    s.r(3, 21, 21, 2, CELADON[4])
    for x, y, pal in ((5, 26, JADE), (11, 28, PLUM), (17, 25, IVORY)):
        s.cut(x, y, 5, 38-y, pal[3], INK)
        s.r(x+1, y-2, 3, 3, pal[5], INK)
        s.r(x+1, y+3, 3, 2, CREAM)
    s.r(3, 38, 21, 1, CELADON[5])
    return s


def foliage(s, x, y, dx, dy, pal=LEAF):
    """Pointed leaf with two shades and a broken sunlit rib."""
    sign = -1 if dx < 0 else 1
    mx = x+dx//2
    my = y+dy//2
    tx, ty = x+dx, y+dy
    s.poly(pal[2], x, y, mx-2*sign, my-3, tx, ty,
           mx+2*sign, my+2, edge=pal[0])
    s.l(pal[3], x, y, mx, my-1, tx, ty)
    s.l(pal[4], mx-sign, my-2, mx+sign, my-2)


def planter(s, x, y, pal):
    s.shadow(x-7, y-4, 16, 5)
    s.cut(x-6, y-11, 13, 11, pal[2], INK)
    s.cut(x-5, y-10, 9, 8, pal[3])
    s.r(x-4, y-8, 2, 5, pal[4])
    s.r(x-3, y-7, 1, 2, pal[5])
    s.r(x-5, y-3, 10, 1, pal[1])
    s.cut(x-7, y-12, 15, 5, pal[3], INK)
    s.o(x-7, y-14, 15, 5, TEAK[0], pal[1])
    s.r(x-5, y-10, 9, 1, pal[5])


def houseplant(style):
    if style == "blossoms":
        s = Sprite(23, 29)
        s.l(INK, 11, 18, 10, 10, 5, 6, 6, 2)
        s.l(TEAK[1], 11, 17, 13, 10, 18, 5, 21, 5)
        s.l(TEAK[0], 13, 10, 12, 4)
        for x, y in ((4, 5), (11, 3), (18, 5), (14, 11), (8, 10)):
            flower(s, x, y, PLUM if x % 2 else RED)
        s.p(17, 2, RED[3])
        s.p(3, 9, RED[3])
        s.shadow(6, 25, 12, 4)
        vase(s, 11, 27, CHINA)
    elif style == "pine":
        s = Sprite(32, 27)
        s.shadow(4, 22, 26, 5)
        s.cut(5, 18, 22, 8, JADE[1], INK)
        s.r(7, 22, 17, 2, JADE[3])
        s.cut(4, 17, 24, 5, TEAK[0], JADE[0])
        s.r(6, 20, 20, 1, JADE[4])
        for i, c in enumerate((INK, TEAK[2], TEAK[4])):
            s.l(c, 14+i, 19, 19+i, 15, 12+i, 11, 16+i, 5)
        s.l(INK, 15, 12, 8, 13, 6, 9)
        s.l(INK, 17, 14, 24, 12, 25, 8)
        for x, y in ((7, 9), (17, 4), (24, 9)):
            for dx, dy in ((-7, -1), (0, -2), (-3, -4)):
                s.o(x+dx, y+dy, 8, 5, LEAF[2], LEAF[0])
                s.o(x+dx+1, y+dy, 5, 3, LEAF[3])
                s.r(x+dx+1, y+dy+1, 2, 1, LEAF[4])
    elif style == "bamboo":
        s = Sprite(26, 44)
        planter(s, 13, 43, CHINA)
        for x, y in ((9, 10), (16, 5), (13, 16)):
            s.r(x-1, y, 3, 31-y, LEAF[3], LEAF[0])
            for j in range(y, 29, 7):
                s.r(x-1, j, 3, 1, LEAF[4])
                s.r(x-1, j+1, 3, 1, LEAF[1])
                foliage(s, x, j, 8 if j % 2 else -8, -4)
                foliage(s, x, j, 6 if j % 2 else -6, 2)
    else:
        s = Sprite(24, 27)
        planter(s, 12, 26, ROSE)
        for dx, dy in ((-6, -12), (3, -14), (10, -10), (-11, -8), (0, -9),
                       (11, -4), (-9, -2), (5, -5), (-6, 3), (8, 3)):
            foliage(s, 12, 14, dx, dy)
    return s


def screen():
    s = Sprite(56, 43)
    s.shadow(0, 36, 56, 7)
    for i in range(3):
        x, y = 18*i, (0 if i == 1 else 3)
        for dx in (1, 15):
            leg(s, x+dx, y+30, 9, ROSE)
        panel(s, x, y, 20, 36, ROSE)
        s.r(x+3, y+3, 14, 27, IVORY[4], GOLD[1])
        for j in (6, 11, 16, 21, 26):
            s.r(x+4, y+j, 12, 1, IVORY[3])
        for j in (7, 12):
            s.r(x+j, y+4, 1, 25, IVORY[3])
        s.r(x+4, y+32, 12, 1, GOLD[1])
    s.o(32, 8, 7, 7, RED[3])
    s.l(INK, 6, 31, 11, 24, 10, 19, 15, 14, 14, 10)
    s.l(TEAK[1], 11, 24, 15, 23)
    s.l(INK, 22, 21, 27, 20, 31, 15, 30, 10)
    s.l(TEAK[1], 25, 20, 23, 12)
    s.l(INK, 40, 29, 48, 21, 45, 13)
    for x, y in ((8, 19), (12, 12), (13, 23), (25, 12), (29, 18), (30, 9),
                 (43, 23), (47, 19), (44, 13)):
        flower(s, x, y, PLUM if x % 2 else RED)
    return s


def go():
    s = Sprite(25, 19)
    plank(s, 0, 0, 25, 16, ELM)
    for i in range(7):
        s.r(3+i*3, 2, 1, 13, TEAK[2])
        s.r(3, 2+i*2, 19, 1, TEAK[2])
    for x, y, light in ((1, 1, False), (3, 1, True), (1, 2, True), (2, 2, False),
                        (4, 4, True), (5, 4, False), (2, 5, False), (5, 5, True)):
        s.o(2+x*3, 1+y*2, 3, 3, CREAM if light else INK)
        s.p(3+x*3, 1+y*2, CHINA[5] if light else IRON[3])
    return s


def pipa():
    s = Sprite(14, 33)
    s.shadow(1, 29, 13, 4)
    s.r(5, 2, 4, 21, ELM[3], INK)
    s.cut(4, 0, 6, 7, ROSE[2], INK)
    for y in (1, 4):
        s.r(3, y, 8, 1, INK)
        s.p(4, y, GOLD[2])
    s.poly(ELM[4], 5, 13, 8, 13, 13, 23, 13, 27, 10, 31, 3, 31, 0, 27, 0, 23, edge=INK)
    s.o(1, 19, 12, 11, ELM[5], ELM[3])
    s.r(3, 26, 8, 2, TEAK[1])
    s.r(6, 6, 1, 21, IVORY[5])
    s.r(8, 13, 1, 14, TEAK[3])
    for y in range(8, 23, 3):
        s.r(5, y, 4, 1, TEAK[1])
    s.p(3, 23, RED[2])
    s.p(10, 23, RED[2])
    return s


def luggage():
    s = Sprite(25, 19)
    s.shadow(1, 14, 24, 5)
    s.cut(8, 0, 9, 6, None, INK)
    s.r(10, 1, 5, 1, TEAK[3])
    cloth(s, 0, 3, 25, 15, TEAK)
    s.r(1, 9, 23, 1, TEAK[0])
    s.r(1, 10, 22, 1, TEAK[4])
    for x in (4, 17):
        s.r(x, 3, 4, 14, TEAK[1], INK)
        s.r(x+1, 4, 1, 4, TEAK[4])
        s.r(x, 9, 4, 4, GOLD[1], TEAK[0])
        s.p(x+1, 10, GOLD[3])
    pull(s, 12, 9)
    return s


def slippers():
    s = Sprite(17, 13)
    for x, y in ((0, 0), (9, 1)):
        s.cut(x, y, 8, 12, TEAK[2], INK)
        s.cut(x+1, y, 6, 11, IVORY[3])
        cloth(s, x, y, 8, 8, RED)
        s.r(x+2, y+4, 4, 1, GOLD[2])
        s.r(x+3, y+3, 2, 1, IVORY[5])
    return s


def notebook():
    s = Sprite(21, 13)
    s.cut(0, 2, 21, 11, JADE[1], INK)
    for x in (1, 11):
        s.cut(x, 0, 9, 11, IVORY[5], IVORY[1])
        for y in (2, 4, 6, 8):
            s.r(x+2, y, 4+(x+y)%3, 1, IVORY[2])
    s.r(10, 5, 1, 8, RED[2])
    s.l(INK, 13, 9, 19, 4)
    s.l(ELM[3], 15, 8, 20, 4)
    return s


def lamp(style):
    floor = style == "floor"
    h = 46 if floor else 24
    s = Sprite(20, h)
    s.shadow(2, h-6, 18, 6)
    s.o(3, h-7, 14, 6, TEAK[2], INK)
    s.o(4, h-7, 11, 4, TEAK[4], TEAK[1])
    if floor:
        s.r(8, 7, 4, h-10, TEAK[2], INK)
        s.r(9, 10, 1, h-15, TEAK[5])
        for y in (19, 34):
            s.cut(7, y, 6, 4, GOLD[1], TEAK[0])
            s.r(8, y+1, 3, 1, GOLD[3])
    else:
        vase(s, 10, h-4, CHINA)
    end = 16 if floor else 11
    s.poly("#ffcb68", 4, 0, 15, 0, 19, end, 0, end, edge=INK)
    s.poly("#fff1a2", 6, 1, 12, 1, 14, end-2, 3, end-2)
    s.l(GOLD[1], 14, 1, 17, end-1)
    s.r(4, 1, 12, 1, GOLD[1])
    s.r(1, end-1, 18, 1, GOLD[0])
    s.r(3, end-2, 14, 1, GOLD[2])
    s.r(6, 2, 4, 1, CREAM)
    return s


def lantern(pal):
    s = Sprite(18, 30)
    s.l(TEAK[0], 9, 0, 9, 4)
    s.o(0, 4, 18, 17, pal[2], INK)
    s.o(2, 5, 13, 14, pal[4])
    s.o(5, 6, 8, 12, GOLD[2])
    for x in (3, 7, 11):
        s.o(x-1, 5, 7, 15, None, pal[3])
    for x in (4, 7, 10, 13):
        s.p(x, 9, GOLD[3])
    for y in (3, 18):
        s.cut(4, y, 10, 4, GOLD[2], INK)
        s.r(5, y+2, 8, 1, GOLD[0])
    s.r(7, 21, 4, 3, GOLD[1], INK)
    s.cut(6, 23, 6, 7, pal[3], pal[0])
    s.r(7, 24, 4, 1, GOLD[2])
    s.r(8, 26, 1, 3, pal[4])
    return s


def flame(s, x, y, height, phase):
    """Fire tapers and curls around a steady, incandescent core."""
    bend = (-1, 0, 1, 0)[phase % 4]
    for dy in range(height):
        radius = (height-dy)//4
        shift = bend*dy//max(1, height//2) if dy > height//2 else 0
        cx = x+shift
        s.r(cx-radius, y-dy, radius*2+1, 1, RED[3])
        if radius:
            s.r(cx-radius+1, y-dy, radius*2-1, 1, "#ff982f")
        if dy < height*2//3:
            s.r(cx-radius//2, y-dy, radius//2*2+1, 1, "#ffd555")
        if dy < height//3:
            s.p(cx, y-dy, "#fff6bd")


def candle(frame):
    s = Sprite(13, 22)
    s.shadow(0, 17, 13, 5)
    s.o(0, 15, 13, 6, GOLD[1], INK)
    s.o(1, 15, 11, 4, GOLD[2], TEAK[1])
    s.cut(3, 7, 7, 11, RED[2], INK)
    s.r(4, 8, 2, 9, RED[4])
    s.r(4, 8, 5, 1, GOLD[2])
    s.r(7, 9, 1, 4, RED[5])
    flame(s, 6, 6, (6, 7, 6, 5)[frame], frame)
    return s


def fireplace(frame):
    s = Sprite(50, 39)
    s.shadow(1, 30, 49, 9)
    s.r(2, 2, 46, 33, TEAK[0], INK)
    for row in range(5):
        y = 9+5*row
        for x in range(3, 46, 9):
            c = ROSE[(x//9 + 3*row) % 2 + 2]
            left = x+4 if row % 2 else x
            s.r(left, y, min(47-left, 8), 4, c)
            s.r(left, y, min(47-left, 7), 1, ROSE[4])
            s.p(left, y+2, ROSE[1])
    s.cut(9, 11, 32, 24, TEAK[0], INK)
    s.cut(10, 12, 30, 21, IRON[0], TEAK[2])
    s.o(12, 16, 26, 16, "#592938")
    s.o(14, 20, 22, 12, "#922f30")
    s.r(0, 32, 50, 5, IRON[2], INK)
    s.r(1, 33, 48, 1, IRON[4])
    for x in (8, 20, 32, 44):
        s.r(x, 33, 1, 3, IRON[1])
    for i, x in enumerate((17, 21, 25, 29, 33)):
        h = (7, 11, 13, 10, 6)[i] + (0, 2, 0, -2)[(frame+i)%4]
        flame(s, x, 29, h, frame+i)
    for i, x in enumerate((19, 25, 30)):
        s.p(x+(frame+i)%3, 19-(frame*2+i)%6, GOLD[2])
    for x, y in ((13, 28), (23, 29)):
        s.cut(x, y, 13, 5, TEAK[1], INK)
        s.r(x+3, y+1, 9, 1, RED[4])
        s.r(x+6, y+1, 4, 1, GOLD[2])
        s.o(x, y, 5, 5, TEAK[3], INK)
        s.p(x+2, y+2, TEAK[0])
    plank(s, 0, 0, 50, 6, ROSE)
    for x in (3, 41):
        s.cut(x, 8, 6, 7, TEAK[2], INK)
        s.r(x+1, 9, 4, 1, TEAK[5])
    return s


def build(emit):
    def put(key, name, category, sprite, block=(0, 0), layer="furniture", **options):
        image = [f.image for f in sprite] if isinstance(sprite, list) else sprite.image
        emit("i_"+key, name, category, image, layer=layer, block=block, **options)

    def prop(key, name, sprite, category="Decor"):
        put(key, name, category, sprite, layer="decor")

    for key, name, w, h, pal in (
        ("rug_jade", "Jade lotus rug", 72, 44, JADE),
        ("rug_red", "Vermilion brocade carpet", 96, 58, RED),
        ("rug_indigo", "Indigo medallion rug", 64, 40, BLUE),
        ("rug_rose", "Rose silk carpet", 78, 48, PLUM),
    ):
        put(key, name, "Living", rug(w, h, pal), layer="ground")
    put("rush_mat", "Woven rush mat", "Living", rug(48, 30, JADE, True), layer="ground")
    for color, name, pal in (("jade", "Jade", JADE), ("red", "Persimmon", RED),
                             ("linen", "Oatmeal", IVORY)):
        put("sofa_"+color, name+" sofa", "Living", sofa(pal), (50, 16))
        put("armchair_"+color, name+" armchair", "Living", sofa(pal, True), (26, 16))
    put("coffee_table", "Elm coffee table", "Living", table(42, 22, 11, ELM), (38, 13))
    put("dining_table", "Family dining table", "Living", table(56, 32, 15), (52, 17))
    put("bench", "Polished elm bench", "Living", table(38, 18, 7, ELM), (34, 9))
    low_table = Sprite(44, 27)
    low_table.paste(table(44, 24, 12, ROSE), 0, 3)
    tea(low_table, 10, 0)
    put("tea_table", "Low tea table", "Living", low_table, (40, 14))
    put("round_table", "Round walnut table", "Living", dining("bare"), (46, 21))
    put("tea_service", "Round table with tea", "Living", dining("tea"), (46, 21))
    put("dumpling_table", "Dumpling supper", "Living", dining("meal"), (46, 21))
    put("stool", "Elm stool", "Living", chair("stool"), (13, 9))
    put("chair_front", "Jade chair · front", "Living", chair("front"), (16, 10))
    put("chair_back", "Jade chair · back", "Living", chair("back"), (16, 10))
    put("chair_right", "Jade chair · right", "Living", chair("right"), (15, 10))
    put("chair_left", "Jade chair · left", "Living", chair("left"), (15, 10))
    put("bookcase", "Scholar’s bookcase", "Living", bookcase("library"), (42, 10))
    put("tea_cabinet", "Tea merchant’s shelves", "Living", bookcase("tea"), (42, 10))
    put("sideboard", "Carved sideboard", "Living", cabinet("doors"), (42, 10))
    put("writing_desk", "Scholar’s writing desk", "Living", desk(), (46, 14))
    prop("tv", "Television", tv(), "Living")
    tv_stand = Sprite(44, 47)
    tv_stand.paste(cabinet("doors"), 0, 20)
    tv_stand.paste(tv(), 4, 0)
    put("tv_stand", "TV and low cabinet", "Living", tv_stand, (42, 10))
    put("screen", "Plum blossom screen", "Living", screen(), (52, 7))

    for key, name, pal in (("jade", "Jade", JADE), ("red", "Wedding red", RED),
                           ("blue", "River blue", BLUE)):
        put("bed_"+key, name+" bed", "Bedroom", bed(pal), (30, 36))
        put("double_bed_"+key, name+" double bed", "Bedroom", bed(pal, True), (48, 36))
        prop("curtains_"+key, name+" curtains", curtain(52, 42, pal), "Bedroom")
        pillow = Sprite(11, 10)
        cushion(pillow, 0, 0, pal)
        prop("cushion_"+key, name+" silk cushion", pillow, "Bedroom")
    put("canopy_bed", "Red silk canopy bed", "Bedroom", bed(RED, True, True), (54, 39))
    put("nightstand", "Bedside drawer", "Bedroom", cabinet("drawers", 20, 24), (18, 9))
    put("dresser", "Four-drawer chest", "Bedroom", cabinet("drawers", 40, 32), (38, 10))
    put("wardrobe", "Rosewood wardrobe", "Bedroom", cabinet("wardrobe", 40, 54, ROSE), (38, 12))
    put("mirror", "Standing mirror", "Bedroom", vanity(True), (20, 7))
    put("vanity", "Dressing table", "Bedroom", vanity(False), (35, 10))
    prop("quilts", "Folded quilts", linen((JADE, PLUM, IVORY)), "Bedroom")
    prop("alarm_clock", "Red alarm clock", clock(False), "Bedroom")
    prop("slippers", "Embroidered slippers", slippers(), "Bedroom")
    prop("suitcase", "Leather suitcase", luggage(), "Bedroom")

    for key, name, mode in (("counter", "Elm worktop", "single"),
                            ("counter_double", "Long elm counter", "double"),
                            ("counter_prep", "Vegetable prep counter", "prep"),
                            ("sink", "Kitchen sink", "sink"),
                            ("stove", "Two-ring stove and oven", "oven"),
                            ("wok_stove", "Wok on stove", "wok")):
        fixture = kitchen(mode)
        put(key, name, "Kitchen", fixture, (fixture.image.width, 13))
    put("fridge", "Mint refrigerator", "Kitchen", fridge(), (23, 13))
    prop("wall_cupboard", "Hanging cupboard", cabinet("hanging", 42, 28, ELM), "Kitchen")
    prop("utensils", "Utensil rail", rack("tools"), "Kitchen")
    prop("chilis", "Drying chili peppers", rack("chili"), "Kitchen")
    for key, name in (("clay", "Sand clay casserole"), ("enamel", "Enamel stockpot"),
                      ("wok", "Cast iron wok")):
        vessel = Sprite(22, 14)
        pot(vessel, 0, 0, key)
        prop("pot_"+key, name, vessel, "Kitchen")
    for filling, name in (("empty", "Porcelain bowl"), ("rice", "Steamed rice"),
                          ("noodles", "Scallion noodles")):
        dish = Sprite(10, 10)
        bowl(dish, 0, 0, filling)
        prop("bowl_"+filling, name, dish, "Kitchen")
    for topping, name in (("plain", "Porcelain dish"), ("dumplings", "Plate of dumplings"),
                          ("oranges", "Mandarin oranges")):
        dish = Sprite(19, 13)
        plate(dish, 9, 7, topping)
        prop("plate_"+topping, name, dish, "Kitchen")
    for key, name in (("greens", "Bok choy"), ("radish", "Radishes"), ("mushroom", "Shiitake")):
        prop("basket_"+key, name+" basket", produce(key), "Kitchen")
    prop("buns", "Bamboo steamer with buns", steamer(), "Kitchen")
    prop("board", "Scallions and cutting board", board(), "Kitchen")
    tea_set = Sprite(24, 16)
    tea(tea_set, 0, 0)
    prop("tea_set", "Yixing tea set", tea_set, "Kitchen")
    shelf = Sprite(46, 22)
    for x in (4, 38):
        leg(shelf, x, 14, 8)
    plank(shelf, 0, 10, 46, 5)
    for x, pal in ((7, JADE), (17, RED), (28, BLUE), (38, IVORY)):
        jar(shelf, x, 12, pal)
    prop("spice_shelf", "Spice shelf", shelf, "Kitchen")
    for key, name, pal in (("tea", "Dragon Well tea tin", JADE), ("spice", "Spice jar", RED)):
        tin = Sprite(9, 11)
        jar(tin, 4, 10, pal)
        prop("jar_"+key, name, tin, "Kitchen")

    put("toilet", "Porcelain toilet", "Bath", toilet(), (17, 15))
    put("tub", "Soaking tub", "Bath", tub(), (44, 18))
    put("shower", "Glass shower", "Bath", shower(), (30, 16))
    put("bath_cabinet", "Linen cabinet", "Bath", bath_cabinet(), (25, 10))
    wash = Sprite(26, 34)
    wash.paste(cabinet("doors", 26, 27, CELADON), 0, 7)
    basin(wash, 0, 5, 26, 13)
    tap(wash, 8, 0)
    put("washbasin", "Washbasin", "Bath", wash, (24, 13))
    prop("towel_rail", "Hanging towels", rack("towels"), "Bath")
    prop("towels", "Clean towels", linen((BLUE, CHINA)), "Bath")
    mirror = Sprite(24, 24)
    glass(mirror, 0, 0, 24, 24, ELM)
    prop("wall_mirror", "Round mirror", mirror, "Bath")

    prop("landscape", "Mist on the Li River", landscape())
    prop("scroll", "Plum blossom scroll", scroll())
    prop("fu", "Good fortune paper", blessing())
    prop("knot", "Endless knot", knot())
    prop("clock", "Wooden wall clock", clock(True))
    prop("go", "Go board", go())
    prop("pipa", "Pearwood pipa", pipa())
    prop("journal", "Travel journal", notebook())
    for key, name, pal in (("blue", "Blue and white vase", CHINA), ("green", "Celadon vase", CELADON)):
        porcelain = Sprite(11, 12)
        vase(porcelain, 5, 11, pal)
        prop("vase_"+key, name, porcelain)
    prop("plum_vase", "Winter plum branches", houseplant("blossoms"))
    prop("bonsai", "Pine penjing", houseplant("pine"))
    prop("fern", "Potted fern", houseplant("fern"))
    put("bamboo", "Lucky bamboo", "Decor", houseplant("bamboo"), (13, 8))
    volumes = Sprite(13, 12)
    stack(volumes, 0, 11, 3)
    prop("book_stack", "Stack of books", volumes)
    volumes = Sprite(22, 10)
    books(volumes, 0, 9, 22)
    prop("books", "Row of books", volumes)

    put("floor_lamp", "Silk floor lamp", "Lighting", lamp("floor"), (12, 6),
        layer="lighting", light="#ffc46d", radius=77)
    put("table_lamp", "Porcelain table lamp", "Lighting", lamp("desk"),
        layer="lighting", light="#ffd187", radius=54)
    put("lantern_red", "Red festival lantern", "Lighting", lantern(RED),
        layer="lighting", light="#ff9f51", radius=60)
    put("lantern_paper", "Rice paper lantern", "Lighting", lantern(IVORY),
        layer="lighting", light="#ffcf7b", radius=60)
    put("candle", "Flickering red candle", "Lighting", [candle(i) for i in range(4)],
        layer="lighting", light="#ffad57", radius=40, night=False, fps=5)
    put("fireplace", "Wood-burning hearth", "Lighting", [fireplace(i) for i in range(4)],
        (46, 12), layer="lighting", light="#ff934b", radius=84, night=False, fps=6)
