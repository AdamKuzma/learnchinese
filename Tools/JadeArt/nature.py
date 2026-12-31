"""Original Jade village flora and field stones, drawn at 1:1 pixel scale.

All recipes use local coordinates: (0, 0) is the middle of the bottom row,
and positive y goes UP. Shadows live on a separate plane so the final one-pixel
contour never follows them. Only positions respond to wind, never the random
stream that places leaves, petals and bark.
"""

from math import cos, pi, sin
from random import Random

from PIL import Image, ImageChops, ImageDraw


def _ramp(s):
    return tuple("#" + c for c in s.split())


INK = "#382f39"
WOOD = _ramp("482f32 593631 754333 965235 b96a3e d88b48 e8aa61 f7cf86")
MOSS = _ramp("283b39 25484a 326049 48794b 659441 88b349 aed45b d8e977")
LEAF = _ramp("213d3d 25484a 316650 48794b 619846 76a547 aed45b d8ed84")
LIME = _ramp("243f3d 305b43 478043 679c43 84b948 aed45b cde76d f2f69a")
JADE = _ramp("25383b 25484a 266158 328268 4c9c6a 74b96a a6d970 d6e993")
NEEDLE = _ramp("292f3b 233e43 24534d 2f7059 448962 62ac69 91cb74 bfe285")
WILLOW = _ramp("243e3d 285348 367453 519352 75b14e a1c950 c9e466 f3ee96")
SAKURA = _ramp("592f46 863d57 b85470 dc7389 f595a2 ffb5b2 ffdbca fff4db")
PLUM = _ramp("563040 852944 b73252 d44764 f4687a ff8c8a ffbea4 fff0bd")
SNOW = _ramp("5e414d 895865 b27980 d99d99 f7c2ae ffdcc3 fff0dc fffff3")
SCARLET = _ramp("522f36 7b3032 a7372d d14428 e85c25 f77d2d fba142 ffdb68")
GOLD = _ramp("553338 83412f b45c27 d77b24 ea9928 f6bd34 ffdb59 fff399")
BARK = _ramp("3a2a32 52313a 683b39 854839 a96043 c5804b df9f5d f5c880")


class _Sprite:
    def __init__(self, size, seed, frame):
        self.art = Image.new("RGBA", size)
        self.draw = ImageDraw.Draw(self.art)
        self.ground = Image.new("RGBA", size)
        self.ox, self.oy = size[0] // 2, size[1] - 1
        self.rng = Random(seed)
        self.frame = frame

    def wind(self, phase=0):
        # Stagger the tips so the whole tree doesn't rock as a single cutout.
        return ((0, 1, 0, -1), (0, 0, 1, 0), (0, 1, 1, 0),
                (0, 0, 0, -1))[phase % 4][self.frame]

    def xy(self, x, y):
        return self.ox + round(x), self.oy - round(y)

    def dots(self, color, *points):
        self.draw.point([self.xy(*v) for v in points], color)

    def line(self, color, *points, width=1):
        self.draw.line([self.xy(*v) for v in points], color, width, joint="curve")

    def poly(self, color, *points):
        self.draw.polygon([self.xy(*v) for v in points], color)

    def rect(self, color, x1, y1, x2, y2):
        self.draw.rectangle([self.xy(x1, y2), self.xy(x2, y1)], color)

    def oval(self, color, x, y, rx, ry):
        self.draw.ellipse([self.xy(x-rx, y+ry), self.xy(x+rx, y-ry)], color)

    def shadow(self, rx, ry, y=None, x=0):
        y = ry if y is None else y
        d = ImageDraw.Draw(self.ground)
        for w, h, a in ((rx, ry, 56), (rx * .71, ry * .67, 90), (rx * .43, ry * .52, 118)):
            d.ellipse([self.xy(x-w, y+h), self.xy(x+w, y-h)], (39, 39, 50, a))

    def finish(self, ink):
        if ink:
            mask = self.art.getchannel("A")
            rim = mask
            for x, y in ((0, 1), (1, 0), (-1, 0), (0, -1)):
                shifted = Image.new("L", mask.size)
                shifted.paste(mask, (x, y))
                rim = ImageChops.lighter(rim, shifted)
            self.ground.paste(ink, (0, 0, *self.art.size), rim)
        self.ground.alpha_composite(self.art)
        return self.ground


def _branch(p, nodes, colors=WOOD):
    """Tapered, knuckled branch. Each node gives x, height and half-width."""
    strokes = []
    for (x, y, r), (u, v, s) in zip(nodes, nodes[1:]):
        n = max(abs(u-x), abs(v-y), 1)
        for i in range(n+1):
            t = i/n
            a, b = round(x + (u-x)*t), round(y + (v-y)*t)
            w = round(r + (s-r)*t)
            strokes.append((a, b, w))
        strokes.pop()
    strokes.append(nodes[-1])
    for a, b, w in strokes:
        if w:
            p.oval(colors[0], a, b, w, w)
        else:
            p.dots(colors[1], (a, b))
    for a, b, w in strokes:
        if w > 1:
            p.oval(colors[2], a, b, w-1, w-1)
        elif w:
            p.dots(colors[3], (a, b))
    for i, (a, b, w) in enumerate(strokes):
        if w >= 2:
            p.oval(colors[3], a-w//3, b, w//2, w//2)
            p.dots(colors[4], (a-w+1, b))
            if i%9 in (2, 3, 4, 5):
                p.dots(colors[5], (a-w+1, b+1))
            if w > 3 and i%7:
                p.dots(colors[1], (a+w-2, b))


def _roots(p, radius, colors=WOOD):
    """Buttress roots with dark crevices and a fringe of moss."""
    r = radius
    for dx, dy in ((r+4, 4), (-r-4, 3), (2, 2), (-r+1, 2)):
        _branch(p, [(dx, dy, 0), (dx//2, dy+2, r//2), (0, r+4, r-1)], colors)
        p.line(colors[4], (dx, dy+1), (dx//2-1, dy+3), (-1, r+4))
    for x in (-r+1, 0, r-1):
        p.line(colors[1], (x, r+6), (x-1, 6), (x+(1 if x > 0 else -1), 4))
    for i in range(r*2+2):
        x = p.rng.choice((-1, 1)) * p.rng.randint(r-1, r+5)
        y = p.rng.randint(2, 5) + (2 if abs(x) < r+1 else 0)
        p.line(MOSS[2], (x-1, y), (x+1, y))
        p.dots(MOSS[4+i%3], (x-1, y+1), (x, y+1))


def _fleck(p, x, y, color, flip=False):
    dx = -1 if flip else 1
    p.dots(color, (x, y), (x+dx, y), (x+dx, y+1))


def _tuft(p, x, y, rx, ry, c, light=0, kind="leaf"):
    """Build a scalloped bough from coherent bands, then break up the edges."""
    rand = p.rng.randint
    def tone(n):
        return c[max(0, min(7, n+light))]

    # The same irregular lobes are reused across shade planes.
    bumps = [(0, 0, round(rx*.76), round(ry*.77))]
    count = max(7, round((rx+ry)*.54))
    for i in range(count):
        t = 2*pi*(i + rand(-12, 12)/100)/count
        w = rand(max(2, rx//6), max(3, round(rx*.36)))
        h = rand(max(2, ry//5), max(3, round(ry*.41)))
        bumps.append((round((rx-w+rand(-1, 1))*cos(t)),
                      round((ry-h+rand(-1, 1))*sin(t)), w, h))
    for level, sx, sy, scale in ((1, 0, 0, 1), (2, 0, 1, .94),
                                 (3, -.07, .18, .83), (4, -.14, .34, .63)):
        for dx, dy, w, h in bumps:
            p.oval(tone(level), x+round(dx*scale+sx*rx),
                   y+round(dy*scale+(sy if level < 3 else sy*ry)),
                   max(1, round(w*scale)), max(1, round(h*scale)))
    for dx, dy, w, h in bumps[1:]:
        if dy > 0 and dx < rx*.42:
            a, b = x+round(dx*.70-rx*.16), y+round(dy*.70+ry*.17)
            p.oval(tone(5), a, b, max(1, w-1), max(1, h-1))
            _fleck(p, a-1, b, tone(6), dx > 0)
        # Hanging shadow leaves, single lit pixels along the edge.
        if dy <= 0:
            a, b = x+dx, y+dy-h
            _fleck(p, a, b, tone(2), dx < 0)
            p.dots(tone(3), (a, b+1))
        if kind in ("maple", "pine", "leaf"):
            sign = 1 if dx >= 0 else -1
            a, b = x+dx+sign*(w-1), y+dy
            color = tone(2 if dy < 0 else 4)
            if kind == "pine":
                for j in range(3):
                    p.line(color, (a-sign, b+j), (a+sign*(2+j%2), b+j-2))
                p.line(tone(5), (a, b+1), (a+sign*2, b+2))
            elif kind == "maple":
                p.poly(color, (a-sign*2, b+1), (a+sign*3, b),
                       (a+sign, b-1), (a+sign*2, b-3), (a-sign, b-2))
                p.dots(tone(5), (a, b+1), (a+sign, b+1))
            else:
                _fleck(p, a+sign, b-1, color, sign < 0)
                p.dots(tone(5), (a, b+1), (a+sign, b+1))
    # Little runs of two or three pixels read as individual leaves at game scale.
    for i in range(max(7, rx*ry//4)):
        dx, dy = rand(-rx+1, rx-1), rand(-ry+1, ry-1)
        if (dx/rx)**2+(dy/ry)**2 > .86:
            continue
        a, b = x+dx, y+dy
        v = round(3.5 + 1.7*dy/ry - .7*dx/rx)
        q = v + (1 if i%4 else -2)
        if kind == "pine":
            p.line(tone(q), (a-1, b-1), (a, b+1))
            p.dots(tone(q), (a+1, b))
        elif kind == "bloom" and i%3:
            p.dots(tone(q+1), (a-1, b), (a+1, b), (a, b+1), (a, b-1))
            p.dots(tone(q-1), (a, b))
        else:
            _fleck(p, a, b, tone(q), bool(i%2))
            if i%3 == 0:
                p.dots(tone(q+1), (a+1, b+2))
    for i in range(1+rx//5):
        dx = rand(-rx//2, rx//3)
        a, b = x+dx, y+rand(ry//3, max(ry//3, ry*2//3))
        _fleck(p, a, b, tone(6), bool(i%2))
        p.dots(tone(7), (a-1, b+1))


# Each layout is a hand-set silhouette, painted from deep shade to sun.
# Tuples are (center x, height, half-width, half-height, exposure).
_CROWNS = {
    "camphor": (
        (-22, 39, 14, 10, -1), (20, 39, 15, 11, -2), (0, 43, 23, 13, -1),
        (19, 55, 18, 14, -1), (-17, 58, 17, 14, 0), (3, 65, 20, 14, 0),
        (-28, 46, 11, 9, 0), (27, 46, 12, 9, -1), (-10, 48, 14, 12, 0),
        (9, 49, 12, 10, -1), (17, 61, 12, 11, 0), (-18, 61, 12, 10, 0),
        (-4, 71, 16, 12, 1), (1, 57, 13, 10, 0), (-9, 37, 9, 7, -1)),
    "elm": (
        (11, 34, 13, 12, -2), (-10, 33, 13, 10, -1), (1, 44, 21, 15, -1),
        (12, 49, 13, 11, -1), (-12, 49, 14, 11, 0), (1, 55, 15, 12, 1),
        (-18, 37, 10, 9, 0), (18, 40, 10, 9, 0), (4, 36, 12, 10, -1),
        (-3, 46, 12, 11, 0)),
    "sapling": (
        (6, 24, 8, 7, -1), (-5, 27, 10, 8, 0), (4, 34, 10, 9, -1),
        (-2, 39, 9, 7, 1), (0, 30, 8, 6, 0)),
    "orchard": (
        (9, 27, 12, 9, -1), (-9, 27, 12, 9, -1), (2, 37, 18, 12, -1),
        (13, 37, 10, 9, 0), (-12, 39, 11, 9, 0), (0, 46, 13, 10, 1),
        (-15, 30, 9, 7, 0), (1, 30, 11, 9, 0), (3, 39, 8, 6, 0)),
    "cherry": (
        (18, 44, 16, 10, -1), (-17, 41, 14, 9, -1), (-4, 52, 22, 12, -1),
        (5, 60, 16, 11, 0), (21, 54, 13, 10, 0), (-20, 53, 15, 10, 0),
        (-29, 44, 10, 8, 0), (28, 41, 11, 8, 0), (6, 43, 13, 8, -1),
        (-12, 46, 12, 9, 0), (9, 55, 11, 8, 0), (-6, 63, 15, 10, 1),
        (-26, 33, 9, 6, 0), (17, 35, 8, 6, -1)),
    "plum": (
        (-10, 30, 11, 7, -1), (9, 39, 12, 9, -1), (1, 48, 11, 9, 0),
        (-15, 42, 11, 9, 0), (18, 35, 9, 7, 0), (-6, 51, 10, 8, 1),
        (-18, 31, 8, 6, 0), (0, 37, 10, 7, 0), (13, 25, 8, 6, 0)),
    "maple": (
        (-18, 33, 15, 8, -1), (16, 36, 16, 9, -1), (-3, 44, 21, 10, -1),
        (20, 51, 12, 8, 0), (-17, 49, 14, 9, 0), (0, 56, 16, 10, 0),
        (-25, 40, 11, 7, 0), (24, 39, 11, 7, 0), (-7, 37, 11, 8, 0),
        (7, 46, 12, 8, 0), (-8, 61, 12, 9, 1), (14, 28, 10, 6, -1)),
    "fan": (
        (-9, 31, 11, 7, -1), (8, 34, 12, 8, -1), (-12, 41, 10, 8, 0),
        (9, 45, 11, 8, 0), (-2, 52, 11, 8, 1), (0, 39, 10, 8, 0),
        (-16, 30, 8, 5, 0)),
    "pine": (
        (3, 30, 20, 8, -1), (14, 26, 10, 6, -1), (-14, 27, 11, 6, 0),
        (-3, 32, 12, 7, 0), (11, 43, 10, 7, -1), (-11, 45, 10, 6, 0),
        (1, 47, 13, 8, 0), (6, 57, 10, 7, 0), (-6, 58, 11, 7, 0),
        (0, 63, 9, 9, 0), (0, 72, 7, 9, 1), (0, 79, 4, 6, 1)),
    "cloud": (
        (22, 34, 13, 6, -1), (-17, 37, 14, 7, -1), (0, 49, 16, 8, -1),
        (-24, 42, 12, 6, 0), (-13, 46, 10, 6, 0), (26, 39, 11, 6, 0),
        (16, 42, 10, 6, 0), (14, 54, 15, 7, 0), (-6, 56, 14, 8, 0),
        (5, 62, 12, 6, 1), (-19, 23, 10, 5, 0)),
    "fir": (
        (-7, 19, 8, 6, 0), (6, 19, 9, 6, -1), (0, 24, 11, 8, 0),
        (5, 31, 7, 6, 0), (-5, 32, 8, 6, 0), (0, 39, 7, 7, 0),
        (0, 45, 4, 6, 1)),
}


def _fruit(p, x, y, kind):
    c = {"mandarin": ("#9d3f1e", "#eb7020", "#ffae21", "#fff084"),
         "persimmon": ("#912f28", "#d84522", "#fc7728", "#ffdc70"),
         "peach": ("#a33c47", "#ea6a61", "#ffac8b", "#ffe6b1"),
         "pear": ("#966524", "#d79929", "#f3d746", "#fff290")}[kind]
    p.oval(LEAF[0], x, y-1, 3, 3)
    p.oval(c[0], x, y, 3, 3)
    p.oval(c[1], x, y, 2, 2)
    p.oval(c[2], x-1, y+1, 1, 1)
    if kind == "pear":
        p.rect(c[2], x-1, y+1, x+1, y+3)
    if kind == "peach":
        p.line(c[0], (x+1, y+2), (x, y))
    p.dots(c[3], (x-1, y+1))
    p.line(LEAF[1], (x, y+2), (x+1, y+4), (x+3, y+4))
    _fleck(p, x+1, y+3, LEAF[5])
    if kind == "persimmon":
        p.line(LEAF[2], (x-2, y+2), (x+2, y+2))


def _tree(p, shape, c, kind="leaf", fruit=None):
    crown = _CROWNS[shape]
    scale = {"camphor": 6, "cherry": 5, "cloud": 5, "sapling": 2, "fir": 2,
             "orchard": 3, "plum": 3, "fan": 3}.get(shape, 4)
    p.shadow(scale*3+3, 4, 4, 1)
    bark = BARK if kind in ("bloom", "maple") else WOOD
    if shape == "cloud":
        stem = [(0, 7, 5), (2, 14, 5), (-5, 24, 4), (-3, 29, 4),
                (8, 38, 3), (9, 43, 3), (3, 55, 1)]
        arms = [[(-4, 23, 2), (-12, 19, 2), (-20, 21, 1)],
                [(-3, 29, 3), (-15, 31, 2), (-21, 39, 1)],
                [(6, 36, 2), (16, 30, 2), (23, 34, 1)]]
    elif shape in ("pine", "fir"):
        stem = [(0, 6, scale), (0, 17, scale-1), (0, crown[-1][1], 1)]
        arms = [[(0, y-5, 1), (x, y, 0)] for x, y, *_ in crown if abs(x) > 4]
    else:
        h = min(y-ry for _, y, _, ry, _ in crown)
        bend = -4 if shape in ("cherry", "plum", "camphor") else 2
        stem = [(0, 6, scale), (1, h//2+2, scale), (bend, h, scale-1),
                (bend+1, h+6, scale-1), (0, h+17, 1)]
        arms = []
        for x, y, *_ in (min(crown), max(crown)):
            start = h-(7 if x > 0 else 4)
            arms.append([(bend, start, max(1, scale-2)), (x//2, start+5, 2),
                         (x-x//4, start+7, 1), (x, y, 0)])
            arms.append([(x//2, start+5, 1), (x//2, start+9, 1),
                         (x//2+3, y+1, 0)])
    for arm in arms:
        _branch(p, arm, bark)
    _branch(p, stem, bark)
    _roots(p, scale, bark)
    if scale >= 4:
        p.line(bark[1], (2, 10), (2, 15), (0, 17))
        p.line(bark[5], (-2, 10), (-2, 14), (-3, 15))
        p.oval(bark[1], 0, 12, 1, 2)
        p.dots(bark[4], (0, 11), (0, 10), (1, 11))
    if kind in ("maple", "bloom"):
        for i in range(14):
            x, y = p.rng.randint(-18, 18), p.rng.randint(1, 6)
            if abs(x) > scale+1:
                p.line(c[3+i%4], (x, y), (x+1, y))
    for i, (x, y, w, h, sun) in enumerate(crown):
        _tuft(p, x+p.wind(i) if i >= 2 else x, y, w, h, c, sun, kind)
    if fruit:
        sites = {
            "orchard": [(-16, 32), (1, 25), (14, 30), (7, 38), (-6, 41), (2, 48)],
            "elm": [(-19, 35), (5, 32), (17, 41), (-7, 43), (7, 51), (-8, 56), (14, 28)],
            "sapling": [(-7, 25), (6, 29), (0, 36)]
        }
        for i, (x, y) in enumerate(sites[shape]):
            _fruit(p, x+p.wind(i), y, fruit)


def _willow(p, small=False):
    k = .72 if small else 1
    p.shadow(13 if small else 18, 4, 4, 1)
    def limb(nodes):
        _branch(p, [(round(x*k), round(y*k), round(r*k)) for x, y, r in nodes])
    limb([(-3, 20, 3), (-13, 31, 3), (-15, 40, 2), (-26, 50, 1)])
    limb([(0, 28, 3), (9, 36, 3), (18, 38, 2), (25, 51, 1)])
    limb([(1, 7, 5), (-3, 18, 5), (-1, 27, 4), (6, 38, 4), (4, 60, 2)])
    _roots(p, 4 if small else 5)
    # Inward-facing twigs on the back curtain, sunlit strands at the front.
    def curtain(x, y, length, side, light):
        x, y, length = round(x*k), round(y*k), round(length*k)
        for j in range(-3, 4):
            start = x+j*2
            drop = length-p.rng.randint(0, 10)-abs(j)*2
            bend = p.rng.randint(2, 5)*side
            exposure = max(0, light - (j+3)%3)
            for i in range(drop):
                t = i/drop
                a = start+round(bend*sin(t*3.6)+p.wind(j+x)*t)
                b = y-i
                p.dots(WILLOW[exposure+1], (a, b))
                if (i+j)%3 != 0 and i < drop-2:
                    s = 1 if i%2 else -1
                    p.line(WILLOW[exposure+2], (a, b), (a+s, b-1), (a+s, b-2))
                    p.dots(WILLOW[exposure+3], (a-1, b))
                if (i+j)%7 == 0:
                    p.dots(WILLOW[exposure+4], (a, b-1))

    curtain(-17, 53, 37, -1, 1)
    curtain(17, 50, 36, 1, 0)
    curtain(3, 55, 26, 1, 0)
    for i, (x, y, w, h, sun) in enumerate((
            (0, 55, 24, 16, -1), (-19, 50, 14, 11, -1), (19, 50, 15, 11, -1),
            (-10, 63, 16, 13, 0), (13, 62, 16, 12, 0), (1, 70, 14, 10, 1))):
        _tuft(p, round(x*k)+p.wind(i), round(y*k), round(w*k), round(h*k), WILLOW, sun)
    for i, (x, y, drop, sun) in enumerate((
            (-27, 51, 36, 2), (27, 49, 38, 2), (-15, 60, 34, 3),
            (16, 59, 39, 2), (-5, 55, 19, 2), (6, 63, 29, 3))):
        curtain(x, y, drop, 1 if x > 0 else -1, sun)
        _tuft(p, round(x*k)+p.wind(i), round(y*k), round(10*k), round(9*k),
              WILLOW, 0 if sun == 3 else -1)


def _blade(p, x, y, dx, dy, width, c, light, arch=0):
    """A lanceolate leaf with an optional bowed spine."""
    m, n = x+round(dx*.45), y+round(dy*.45)+arch
    a, b = (width, 0) if abs(dy) > abs(dx) else (0, width)
    p.poly(c[light-1], (x, y), (m-a, n-b), (x+dx, y+dy), (m+a, n+b))
    p.line(c[light], (x, y), (m-a//2, n+b//2), (x+dx, y+dy))
    p.line(c[light+1], (m-a, n+b), (x+dx, y+dy))


def _bamboo(p, stalks, c):
    for j, (x, top, lean) in enumerate(stalks):
        p.shadow(6, 2, 3, x)
        h = 3
        width = 2 if top >= 53 else 1
        while h < top:
            end = min(top, h+12)
            a, b = x+round(lean*h/top), x+round(lean*end/top)
            for i in range(-width, width+1):
                shade = (2, 5, 4, 3, 1)[i+2] if width == 2 else (5, 3, 1)[i+1]
                p.line(c[shade], (a+i, h), (b+i, end))
            p.line(c[1], (a-width-1, h), (a+width+1, h))
            p.line(c[6], (a-width, h+1), (a+width-1, h+1))
            p.dots(c[7], (a-width+1, h+2))
            h += 12
        for i, y in enumerate(range(top, 12, -12)):
            sign = -1 if (j+i)%2 == 0 else 1
            u = x+round(lean*y/top)
            a = u + sign*(6+i%3) + p.wind(i+j)
            b = y+4
            p.line(c[2], (u, y-1), (a, b), (a+sign*5, b+1))
            for k, (dx, dy) in enumerate(((7, 5), (9, 1), (7, -4), (4, -7),
                                          (-2, -5), (2, 7))):
                _blade(p, a, b, dx*sign, dy, 1+k%2, c, 3+(k+i+j)%3, 1)
            if i%3 == 0:
                for dx, dy in ((-6, 6), (-8, 2), (-5, -3)):
                    _blade(p, u, y, dx*sign, dy, 1, c, 4, 2)
        for dx, dy in ((-3, 7), (2, 9), (7, 4)):
            _blade(p, x+lean, top-1, dx+p.wind(j), dy, 1, c, 5, 1)
    for x, _, _ in stalks:
        for dx in (-5, -2, 3, 6):
            _blade(p, x, 3, dx, 5-abs(dx)//2, 1, c, 4, 1)


def _trees(add):
    for key, name, size, block, shape, palette, kind in (
        ("camphor", "Old village camphor", (92, 90), (17, 9), "camphor", LEAF, "leaf"),
        ("elm", "Jade elm", (70, 74), (13, 7), "elm", JADE, "leaf"),
        ("sapling", "Spring sapling", (44, 54), (7, 5), "sapling", LIME, "leaf"),
        ("cherry", "Cherry in full bloom", (90, 80), (15, 8), "cherry", SAKURA, "bloom"),
        ("cherry_young", "Young cherry", (64, 66), (10, 6), "plum", SAKURA, "bloom"),
        ("plum_white", "Snow plum", (64, 66), (10, 6), "plum", SNOW, "bloom"),
        ("plum_red", "Crimson plum", (58, 62), (10, 6), "orchard", PLUM, "bloom"),
        ("maple", "Vermilion maple", (88, 78), (14, 8), "maple", SCARLET, "maple"),
        ("maple_young", "Young red maple", (64, 68), (10, 6), "fan", SCARLET, "maple"),
        ("maple_gold", "Honey maple", (88, 78), (14, 8), "maple", GOLD, "maple"),
        ("ginkgo", "Golden ginkgo", (60, 68), (10, 6), "fan", GOLD, "leaf"),
        ("pine", "Mountain pine", (64, 91), (13, 8), "pine", NEEDLE, "pine"),
        ("pine_cloud", "Windswept cloud pine", (88, 74), (16, 8), "cloud", NEEDLE, "pine"),
        ("pine_young", "Young pine", (44, 57), (8, 5), "fir", JADE, "pine"),
    ):
        add(key, name, size, lambda p: _tree(p, shape, palette, kind), block, True)
    for key, name, shape, palette in (
        ("mandarin", "Mandarin orange", "orchard", JADE),
        ("persimmon", "Autumn persimmon", "elm", LEAF),
        ("peach", "Peach tree", "orchard", LEAF),
        ("pear", "Asian pear", "orchard", MOSS),
        ("mandarin_young", "Young mandarin", "sapling", LEAF),
    ):
        size, block = {"elm": ((70, 74), (13, 7)), "orchard": ((62, 62), (10, 6)),
                       "sapling": ((44, 54), (7, 5))}[shape]
        add(key, name, size, lambda p: _tree(p, shape, palette, fruit=key.split("_")[0]),
            block, True)
    add("willow", "Weeping willow", (88, 86), _willow, (15, 8), True)
    add("willow_young", "Pondside willow", (72, 63), lambda p: _willow(p, True), (11, 6), True)
    for key, name, size, block, stems, c in (
        ("bamboo", "Jade bamboo", (58, 86), (13, 6),
         [(-5, 68, -4), (5, 57, 4), (0, 72, 3)], JADE),
        ("bamboo_grove", "Bamboo grove", (80, 94), (32, 8),
         [(-14, 65, -5), (12, 72, 7), (-8, 80, 1), (7, 60, 3), (0, 69, 2)], LEAF),
        ("bamboo_single", "Lone bamboo", (46, 78), (5, 5), [(0, 64, 2)], JADE),
        ("bamboo_gold", "Golden bamboo", (58, 74), (12, 6),
         [(-4, 60, -3), (4, 51, 4)], WILLOW),
        ("bamboo_dwarf", "Dwarf bamboo", (54, 52), (10, 5),
         [(-3, 33, -2), (2, 38, 2)], LIME),
    ):
        add(key, name, size, lambda p: _bamboo(p, stems, c), block, True)


IRIS = _ramp("393156 51377a 704394 8d5ebc ae85db cba6f4 e6d4ff fff2ff")
BLUE = _ramp("28345c 304e85 3c67ad 5185d8 74a8ed 9ccaff c5e8ff effdff")
CREAM = _ramp("594040 875846 b87a4e d69758 e8b970 ffd893 fff1bb ffffea")
STRAW = _ramp("47363a 714534 93602e b78734 cdab41 e2cb61 f5df86 fff7b1")
CLAY = _ramp("4e2e34 733736 914339 b55939 cc6c42 e58a4b f5a861 fbd188")
CERAMIC = _ramp("29324c 324572 41629a 6497bd 90b8cf b5d7df e1ede7 fffdea")
CELADON = _ramp("263743 285457 367475 4f9690 7ab4a4 98d4bc c2edce f5f4cf")


def _flower(p, x, y, c, r=2, heart=GOLD):
    """Small cross florets, open daisies and double peonies."""
    if r <= 1:
        p.dots(c[3], (x-1, y-1), (x+1, y-1), (x, y-2))
        p.dots(c[6], (x-1, y), (x, y+1), (x+1, y), (x, y-1))
    elif r == 2:
        p.oval(c[2], x, y-1, 2, 2)
        for i, (dx, dy) in enumerate(((-1, -1), (1, -1), (2, 1), (-2, 1), (0, 2))):
            p.oval(c[4+i//2], x+dx, y+dy, 1, 1)
            p.dots(c[6], (x+dx-1, y+dy))
    else:
        p.oval(c[1], x, y-1, r, r-1)
        for i in range(8):
            a = i*pi/4
            dx, dy = round((r-1)*cos(a)), round((r-2)*sin(a))
            v = 3+int(dy > 0)+int(dx < 0)
            p.oval(c[v], x+dx, y+dy, 2, 2)
            _fleck(p, x+dx-1, y+dy+1, c[v+1])
        p.oval(c[2], x, y, r-2, r-2)
        _fleck(p, x-1, y+1, c[6])
        p.line(c[5], (x-2, y-1), (x+1, y-2), (x+2, y))
        p.dots(heart[4], (x+1, y), (x-1, y-1))
    p.dots(heart[5], (x, y))


def _rosette(p, x, y, reach, height, c, width=2):
    for i, (u, v) in enumerate(((-.60, .78), (.2, 1), (.76, .80), (-1, .33),
                                  (1, .22), (-.2, .69), (-.68, .05), (.56, .02))):
        dx = round(u*reach) + (p.wind(i) if v > .5 else 0)
        _blade(p, x, y, dx, round(v*height), width, c, (3, 5, 3, 5, 4, 5, 4, 3)[i], 2)


def _bouquet(p, x, y, c, r, stems, heart=GOLD):
    for i, (dx, dy) in enumerate(stems):
        a, b = x+dx+p.wind(i), y+dy
        m, n = x+round(dx*.6), y+dy//2
        p.line(LEAF[1], (x, y), (m, n), (a, b), width=2)
        p.line(LEAF[4], (x-1, y), (m-1, n), (a, b))
        for sign in (-1, 1):
            _blade(p, m, n+sign, sign*(r+2), 2, 1, LEAF, 4, 1)
    _rosette(p, x, y, 4+r, 5+r, JADE, 1)
    for i, (dx, dy) in enumerate(stems):
        _flower(p, x+dx+p.wind(i), y+dy, c, r, heart)


def _shrub(p, shape, c, flowers):
    layouts = {
        "bud": ((0, 8, 8, 6, 0),),
        "ball": ((0, 10, 13, 8, -1), (-5, 12, 8, 7, 0), (6, 11, 8, 6, -1),
                 (1, 17, 10, 7, 0)),
        "line": ((-11, 11, 11, 9, -1), (11, 11, 11, 9, -1), (0, 10, 12, 8, -1),
                 (-13, 17, 9, 7, 0), (13, 16, 9, 7, 0), (0, 17, 10, 7, 0)),
        "tall": ((0, 33, 11, 11, 0), (0, 23, 11, 11, 0), (0, 12, 11, 9, -1),
                 (-1, 14, 9, 8, 0)),
        "wide": ((-11, 10, 9, 7, 0), (11, 9, 9, 6, -1), (0, 12, 13, 10, 0),
                 (-7, 7, 7, 5, -1), (8, 13, 8, 7, 0)),
    }
    sites = {
        "ball": [(-6, 14), (5, 17), (0, 10), (0, 20), (9, 9), (-9, 8)],
        "wide": [(-14, 10), (-5, 17), (8, 15), (0, 10), (14, 8), (-7, 7)],
        "line": [(-16, 15), (-10, 9), (-5, 19), (2, 13), (15, 16), (10, 8)],
    }
    for i, (x, y, w, h, light) in enumerate(layouts[shape]):
        p.shadow(w+1, 3, max(3, y-h), x)
        _tuft(p, x+(p.wind(i) if y > 10 else 0), y, w, h, c, light)
    if not flowers:
        return
    for i, (x, y) in enumerate(sites[shape]):
        if y > 10:
            x += p.wind(i)
        if flowers == "berry":
            for dx, dy in ((-2, 1), (2, 1), (0, -2)):
                p.oval(PLUM[1], x+dx, y+dy, 1, 2)
                _fleck(p, x+dx, y+dy, SCARLET[4], True)
                p.dots(SAKURA[6], (x+dx-1, y+dy+1))
        elif flowers in (IRIS, BLUE):
            p.oval(flowers[2], x, y, 4, 4)
            for dx, dy in ((-2, 0), (0, -2), (2, 1), (0, 3), (0, 1)):
                _flower(p, x+dx, y+dy, flowers, 1, flowers)
        else:
            _flower(p, x, y, flowers, 3 if i < 3 else 2)


def _pot(p, c, shallow):
    """Glazed pottery with a rolled lip and a visible bed of earth."""
    r, h = (11, 8) if shallow else (8, 13)
    p.shadow(r+2, 3)
    p.oval(c[1], 0, 3, r-3, 2)
    for y in range(3, h):
        w = r-3+round(2*(y-3)/(h-3))
        p.line(c[2], (-w, y), (w, y))
        p.line(c[4], (-w+1, y), (w//2, y))
        p.line(c[5], (-w+2, y), (-w//3, y))
        if y < h-3:
            p.dots(c[6], (-w+2, y))
    if not shallow and c == CERAMIC:
        for x in (-3, 0, 3):
            p.line(c[1], (x-1, 7), (x, 8), (x+1, 7))
            p.dots(c[2], (x, 6))
    p.oval(c[1], 0, h-2, r, 3)
    p.oval(c[4], 0, h-1, r, 3)
    p.oval(c[6], 0, h, r, 3)
    p.oval(WOOD[0], 0, h, r-2, 2)
    p.line(WOOD[3], (-r+3, h), (0, h+1), (r-3, h))
    p.dots(c[7], (-r+2, h-1), (-r+3, h-2), (-r+4, h-2))
    return h


def _potted(p, plant, glaze):
    y = _pot(p, glaze, plant in ("pine", "plum"))
    if plant in ("pine", "plum"):
        _branch(p, [(0, y, 2), (3, y+5, 2), (-3, y+10, 1), (-2, y+16, 1)])
        _branch(p, [(2, y+5, 1), (9, y+7, 1), (10, y+10, 0)])
        _branch(p, [(-2, y+9, 1), (-9, y+9, 1), (-11, y+12, 0)])
        for i, (x, dy, w) in enumerate(((10, 12, 6), (-10, 14, 7), (4, 18, 6), (-3, 22, 8))):
            if plant == "pine":
                _tuft(p, x, y+dy, w, 4, NEEDLE, i//3, "pine")
            else:
                _tuft(p, x, y+dy, w, 4, SAKURA, i//3, "bloom")
        for x in (-6, 5):
            _blade(p, x, y, 3, 2, 1, LIME, 4)
    elif plant == "bamboo":
        for j, x in enumerate((-4, 3, 0)):
            top = y+14+4*j
            p.rect(JADE[2], x-1, y, x+1, top)
            p.line(JADE[5], (x-1, y), (x-1, top))
            for h in range(y+4, top, 6):
                p.line(LIME[6], (x-1, h), (x+1, h))
            _rosette(p, x, top-3, 7, 8, LEAF, 1)
        p.rect(PLUM[2], -5, y+4, 4, y+6)
        p.line(SCARLET[5], (-4, y+6), (2, y+6))
        _fleck(p, 1, y+5, GOLD[6])
    elif plant == "citrus":
        _branch(p, [(0, y, 1), (0, y+13, 1)])
        _tuft(p, 0, y+17, 10, 9, JADE)
        for x, dy in ((-6, 16), (4, 14), (0, 22)):
            _fruit(p, x, y+dy, "mandarin")
    elif plant == "banana":
        _rosette(p, 0, y, 13, 22, JADE, 4)
    elif plant == "herbs":
        _rosette(p, 0, y, 9, 11, LIME)
    else:
        c = {"orchid": IRIS, "peony": PLUM, "mum": GOLD}[plant]
        _bouquet(p, 0, y, c, 3 if plant == "orchid" else 4,
                 [(-5, 12), (1, 18), (6, 10)])


def _crop(p, x, y, kind):
    if kind in ("cabbage", "napa"):
        napa = kind == "napa"
        c = LIME if napa else JADE
        _rosette(p, x, y+2, 8, 10 if napa else 7, c, 3)
        h = 9 if napa else 6
        p.oval(c[2], x, y+h, 5, h-1)
        p.oval(c[5], x-1, y+h+1, 4, h-2)
        for sign in (-1, 1):
            p.line(c[3], (x, y+1), (x+sign*3, y+h-2), (x+sign*2, y+h+1))
            p.line(c[6], (x, y+2), (x+sign*5, y+h))
        p.line(CREAM[7] if napa else c[7], (x, y+2), (x-1, y+h), (x-3, y+h+3))
        _fleck(p, x-2, y+2*h-3, c[7])
    elif kind in ("radish", "carrot", "turnip"):
        c = {"radish": SNOW, "turnip": PLUM, "carrot": SCARLET}[kind]
        p.oval(c[2], x, y+3, 4, 3)
        p.oval(c[5], x-1, y+4, 3, 2)
        _fleck(p, x-2, y+4, c[7])
        p.line(c[3], (x+2, y+2), (x+3, y+2))
        _rosette(p, x, y+6, 6, 8, LEAF, 1 if kind == "carrot" else 2)
    elif kind == "pumpkin":
        _rosette(p, x, y+3, 9, 8, MOSS, 3)
        for i in (4, -4, 0):
            p.oval(SCARLET[1], x+i, y+5, 4, 5)
            p.oval(SCARLET[4], x+i, y+5, 3, 4)
            p.oval(GOLD[4], x+i-1, y+6, 2, 3)
            _fleck(p, x+i-1, y+7, GOLD[6])
        p.line(LEAF[1], (x, y+10), (x+1, y+13), (x+3, y+13), width=2)
        p.dots(LEAF[5], (x, y+11), (x, y+12))
    elif kind in ("tomato", "eggplant", "chili"):
        p.line(WOOD[2], (x, y), (x+1, y+21), width=2)
        p.line(WOOD[5], (x-1, y), (x, y+21))
        _rosette(p, x, y+1, 7, 9, LEAF)
        for j, (dx, dy) in enumerate(((-4, 7), (4, 11), (-3, 15))):
            a, b = x+dx+p.wind(j), y+dy
            _blade(p, x, b, dx*2, 4, 2, LEAF, 4, 1)
            _blade(p, x, b, -dx, 5, 2, LEAF, 3, 1)
            if kind == "chili":
                p.line(PLUM[1], (a, b+1), (a, b-3), (a+1, b-5), width=2)
                p.line(SCARLET[4], (a-1, b+1), (a-1, b-3), (a, b-4))
                p.dots(SCARLET[6], (a-1, b))
            else:
                c = IRIS if kind == "eggplant" else SCARLET
                h = 4 if kind == "eggplant" else 3
                p.oval(c[1], a, b-1, 3, h)
                p.oval(c[3], a, b-1, 2, h-1)
                _fleck(p, a-1, b, c[6])
            p.line(LEAF[2], (a-2, b+2), (a, b+1), (a+2, b+2))
    elif kind == "scallion":
        for i in (-4, 0, 4):
            a = x+i
            p.line(CREAM[7], (a, y), (a, y+5), width=2)
            for dx in (-2, 2):
                _blade(p, a, y+3, dx+p.wind(i//4+dx//2), 11+i//2, 1, JADE, 4)
    else:
        for sign in (-1, 1):
            _blade(p, x, y, sign*5, 5, 2, LIME, 4, 1)


def _bed(p, kind):
    # Two tiles wide; the rim and soil end on the 24-pixel ground footprint.
    p.shadow(22, 3)
    p.rect(WOOD[1], -22, 2, 21, 22)
    p.rect(WOOD[4], -22, 5, 21, 22)
    p.rect(WOOD[1], -20, 5, 19, 20)
    for y in (8, 15):
        p.oval(WOOD[2], 0, y, 19, 3)
        p.line(WOOD[3], (-18, y+1), (-11, y+2), (17, y+2))
        for i in range(27):
            x, dy = p.rng.randint(-18, 18), p.rng.randint(-1, 1)
            p.line(WOOD[p.rng.choice((1, 3, 4))], (x, y+dy), (x+i%2, y+dy))
        if kind:
            for x in (-13, 0, 13):
                p.oval(WOOD[0], x, y, 5, 2)
    for y in (22, 5):
        p.line(WOOD[6], (-21, y), (20, y))
    p.rect(WOOD[3], -22, 2, 21, 4)
    p.line(WOOD[4], (-17, 3), (3, 3))
    for x in (-21, 20):
        p.line(WOOD[5], (x, 5), (x, 21))
        for y in (4, 21):
            p.rect(WOOD[1], x-1, y-1, x+1, y+1)
            p.dots(WOOD[6], (x, y+1), (x-1, y+1))
    if kind:
        for y in (15, 8):
            for i, x in enumerate((-13, 0, 13)):
                vegetable = ("radish", "carrot", "turnip")[i] if kind == "roots" else kind
                _crop(p, x, y, vegetable)


def _garden(add):
    for key, name, shape, c, flowers in (
        ("shrub", "Round shrub", "ball", LEAF, None),
        ("shrub_small", "Little shrub", "bud", LIME, None),
        ("tea_bush", "Tea bush", "wide", JADE, None),
        ("hedge", "Trimmed hedge", "line", LEAF, None),
        ("hedge_ns", "Hedge · north–south", "tall", LEAF, None),
        ("hedge_rose", "Rose hedge", "line", JADE, PLUM),
        ("gardenia", "Gardenia", "ball", JADE, SNOW),
        ("azalea", "Pink azalea", "wide", LEAF, SAKURA),
        ("camellia", "Scarlet camellia", "ball", JADE, PLUM),
        ("hydrangea", "Blue hydrangea", "wide", JADE, BLUE),
        ("hydrangea_lilac", "Lilac hydrangea", "ball", LEAF, IRIS),
        ("goji", "Goji berries", "wide", MOSS, "berry"),
    ):
        size, block = {"ball": ((40, 30), (17, 8)), "wide": ((52, 28), (28, 8)),
                       "bud": ((26, 20), (0, 0)), "line": ((56, 30), (44, 11)),
                       "tall": ((34, 50), (17, 38))}[shape]
        add(key, name, size, lambda p: _shrub(p, shape, c, flowers), block, shape != "bud")
    for plant, name, glaze in (
        ("pine", "Pine penjing", CELADON), ("plum", "Plum penjing", CLAY),
        ("bamboo", "Lucky bamboo", CERAMIC), ("citrus", "Potted citrus", CLAY),
        ("herbs", "Herb pot", CLAY), ("banana", "Potted banana", CERAMIC),
        ("peony", "Peony pot", CELADON), ("orchid", "Orchid pot", CERAMIC),
        ("mum", "Chrysanthemum pot", CLAY),
    ):
        size = (48, 40) if plant in ("pine", "plum") else (32, 30 if plant == "herbs" else 46)
        add("pot_"+plant, name, size, lambda p: _potted(p, plant, glaze), (13, 7))
    for kind, name in (
        ("seedling", "Seedling"), ("napa", "Napa cabbage"), ("cabbage", "Green cabbage"),
        ("radish", "White radish"), ("turnip", "Red radish"), ("carrot", "Carrot"),
        ("pumpkin", "Pumpkin"), ("tomato", "Tomato vine"), ("eggplant", "Eggplant"),
        ("chili", "Chili bush"), ("scallion", "Scallions"),
    ):
        def plant_one(p):
            p.shadow(8, 2)
            _crop(p, 0, 2, kind)
        tall = kind in ("tomato", "eggplant", "chili", "scallion")
        add("crop_"+kind, name, (24, 28 if tall else 24), plant_one, animated=tall)
    for kind, name in (
        (None, "Tilled garden bed"), ("seedling", "Seedling bed"), ("cabbage", "Cabbage bed"),
        ("roots", "Mixed root bed"), ("scallion", "Scallion bed"), ("tomato", "Tomato bed"),
    ):
        add("bed_"+(kind or "empty"), name, (48, 26 if kind in (None, "seedling") else 42),
            lambda p: _bed(p, kind), (44, 21), kind in ("tomato", "scallion"))


def _grass(p, x, y, w, h, c, count):
    """Thin blades bend at the tip, with heavier shading near the ground."""
    for i in range(count):
        u = p.rng.randint(-w, w)
        a, b = x+u, y+p.rng.randint(0, 2)
        dx = round(u*.44)+p.rng.randint(-2, 2)
        dy = p.rng.randint(h//2, h)-abs(u)//3
        v = p.wind(i) if h > 8 else 0
        t = 2+i%3
        p.line(c[t-1], (a, b), (a+dx//2, b+dy*2//3), (a+dx+v, b+dy), width=2)
        p.line(c[t], (a-1, b+1), (a+dx//2-1, b+dy*2//3), (a+dx+v, b+dy))
        p.line(c[t+2], (a+dx-1+v, b+dy-1), (a+dx+v, b+dy))


def _tussock(p, w, h, c, heads):
    p.shadow(w+3, 2)
    _grass(p, 0, 2, w, h, c, 2*w+2)
    if heads:
        for i, (x, dy) in enumerate(((-7, 0), (6, 2), (-2, 6), (2, -2))):
            a, b = x+p.wind(i), h+dy+4
            dx = -1 if x < 0 else 1
            p.line(c[2], (x//2, 3), (x, b-6), (a, b))
            p.line(c[5], (x//2-1, 3), (x-1, b-6), (a, b))
            for j in range(7):
                px, py = a+dx*(j//3), b+j
                p.line(heads[3], (px-1, py), (px+1, py))
                p.line(heads[5+j%2], (px-1, py), (px+(j%2), py+1))
                p.dots(heads[7], (px-1, py+1))
    _grass(p, 0, 2, w//2, max(4, h//2), c, w)


def _meadow(p, colors, w, count):
    # Open, low ground cover without a common dark contour.
    for i in range(count):
        x = p.rng.randint(-w, w)
        y = p.rng.randint(2, 10)
        p.shadow(3, 1, y, x)
        for dx in (-2, 2):
            _fleck(p, x, y, MOSS[2], dx < 0)
            p.dots(LIME[5], (x+dx, y+1))
        h = p.rng.randint(2, 6)
        p.line(LEAF[3], (x, y), (x-1, y+h))
        _flower(p, x-1, y+h, colors[i%len(colors)], 1)


def _spike(p, c):
    p.shadow(10, 2)
    for i, dx in enumerate((-6, 2, 7, -2)):
        h = (20, 25, 18, 15)[i]
        top = dx+p.wind(i)
        p.line(JADE[2], (dx//2, 2), (top, h))
        for j in range(9):
            x, y = top+(j%2)*2-1, h+j
            p.oval(c[2+j//3], x, y, 1, 1)
            p.dots(c[5+j%3], (x-1, y), (x, y+1))
    _rosette(p, 0, 3, 9, 11, LEAF, 1)
    _grass(p, 0, 3, 4, 7, LEAF, 6)


def _sunflower(p, pair=False):
    p.shadow(12, 3)
    for i, (x, h) in enumerate(((-4, 32), (7, 21)) if pair else ((0, 30),)):
        a = x+p.wind(i)
        p.line(LEAF[1], (x//2, 3), (a, h), width=3)
        p.line(LIME[4], (x//2-1, 3), (a-1, h))
        for j in range(3):
            _blade(p, x, h//3+j*4, 8 if j%2 else -8, 2+p.wind(j), 3, LEAF, 4, 2)
        for j in range(12):
            t = pi*j/6
            _blade(p, a, h, round(8*cos(t)), round(8*sin(t)), 2, GOLD, 5+j%2)
        p.oval(WOOD[1], a, h, 4, 4)
        p.oval(WOOD[2], a, h, 3, 3)
        for dx, dy in ((-2, 1), (0, 2), (2, 0), (0, -1), (-2, -2)):
            p.dots(WOOD[5], (a+dx, h+dy))
    _grass(p, 0, 2, 5, 6, MOSS, 7)


def _fern(p, c, short=False):
    p.shadow(10, 2)
    scale = .65 if short else 1
    for i, (dx, dy) in enumerate(((-2, 18), (9, 15), (-12, 12), (13, 7), (-10, 4), (3, 9))):
        for j in range(1, 10):
            t = j/9
            x = round(dx*scale*t + p.wind(i)*t)
            y = 2+round((dy*t+5*sin(t*pi))*scale)
            p.line(c[3], (x, y-1), (x, y+1))
            if j%2:
                v = 1 if j == 9 else 3
                for sign in (-1, 1):
                    u = sign*v if abs(dx) < dy else (1 if dx > 0 else -1)
                    h = sign*v if abs(dx) >= dy else 2
                    _blade(p, x, y, u, h, 1, c, 3+(i+j)%3)


def _wildflowers(add):
    for key, name, c, width, n in (
        ("daisies", "Tiny daisies", (SNOW,), 8, 6),
        ("buttercups", "Buttercups", (GOLD,), 8, 7),
        ("violets", "Wood violets", (IRIS,), 8, 6),
        ("forget_me_not", "Forget-me-nots", (BLUE,), 8, 8),
        ("meadow", "Flower meadow", (SNOW, GOLD, PLUM, BLUE), 18, 16),
        ("meadow_pink", "Pink meadow", (SAKURA, PLUM, SNOW), 17, 18),
    ):
        add(key, name, (48 if width > 8 else 24, 20),
            lambda p: _meadow(p, c, width, n), ink=None)
    for key, name, c, r, heart in (
        ("poppies", "Red poppies", SCARLET, 2, WOOD),
        ("aster", "Violet asters", IRIS, 2, GOLD),
        ("cosmos", "Pink cosmos", SAKURA, 2, GOLD),
        ("anemone", "White anemones", SNOW, 2, IRIS),
        ("peonies", "Peonies", PLUM, 4, GOLD),
        ("marigold", "Marigolds", GOLD, 3, SCARLET),
    ):
        def bunch(p):
            p.shadow(9, 2)
            _bouquet(p, 0, 2, c, r, [(-6, 12), (1, 17), (6, 9)], heart)
        add(key, name, (30, 28), bunch, animated=True, ink=LEAF[0])
    add("lavender", "Lavender", (28, 38), lambda p: _spike(p, IRIS), animated=True)
    add("cockscomb", "Cockscomb", (28, 38), lambda p: _spike(p, PLUM), animated=True)
    add("sunflower", "Sunflower", (30, 44), _sunflower, animated=True)
    add("sunflowers", "Sunflower pair", (38, 46), lambda p: _sunflower(p, True), animated=True)
    for key, name, w, h, c, heads in (
        ("grass", "Short grass", 5, 5, LEAF, None),
        ("grass_sun", "Sunlit grass", 5, 6, LIME, None),
        ("grass_dry", "Dry grass", 6, 8, STRAW, None),
        ("grass_tall", "Tall grass", 7, 14, LEAF, None),
        ("grass_jade", "Jade grass", 9, 16, JADE, None),
        ("grass_silver", "Silvergrass", 8, 18, LEAF, CREAM),
        ("grass_foxtail", "Foxtail grass", 7, 11, LIME, STRAW),
        ("grass_gold", "Golden grain", 8, 16, STRAW, GOLD),
    ):
        size = (26 if w <= 6 else 36, h+(22 if heads else 9))
        add(key, name, size, lambda p: _tussock(p, w, h, c, heads),
            animated=h > 8, ink=None)
    for key, name, c, small in (
        ("fern", "Woodland fern", JADE, False), ("fern_small", "Lady fern", LIME, True),
    ):
        add(key, name, (38, 28), lambda p: _fern(p, c, small), animated=True, ink=LEAF[1])
    for key, name, c, w, h in (
        ("hosta", "Hosta", JADE, 10, 12), ("aloe", "Aloe", LEAF, 7, 15),
        ("plantain", "Broad plantain", MOSS, 7, 7),
    ):
        def leaves(p):
            p.shadow(w, 2)
            _rosette(p, 0, 3, w, h, c, 3 if c == JADE else 2)
        add(key, name, (26, 24), leaves, animated=True, ink=LEAF[0])


SLATE = _ramp("33303d 414153 505668 636e7b 819099 9caeaa bfcabe e4e5cd")
GRANITE = _ramp("3f3542 524653 6b5b60 88756e a7917f c4b095 e1cdb0 f8eacd")
RIVER = _ramp("253440 2d454d 3d5b63 52747a 709391 8db1a8 b1cfc1 dbedde")


def _moss(p, x, y, w):
    for i in range(-w, w+1):
        h = p.rng.randint(0, 2)
        low = p.rng.randint(1, 3)
        p.line(MOSS[1], (x+i, y-low), (x+i, y+h))
        p.line(MOSS[3], (x+i, y-low+1), (x+i, y+h))
        p.dots(MOSS[5+i%2], (x+i, y+h))
        if i%4 == 0:
            p.dots(MOSS[7], (x+i-1, y+h), (x+i, y+h))
        if i%5 == 0:
            p.dots(MOSS[2], (x+i, y-low-1))


def _stone(p, x, y, w, h, c, moss=False):
    """Split planes meet along a chipped, irregular ridge."""
    p.shadow(w+1, max(2, h//5), y+max(2, h//5)-2, x)
    lean = p.rng.uniform(-.2, .18)
    def pt(a, b):
        return x+round((a+b*lean)*w), y+round(b*h)
    left, right = pt(-1, .32), pt(.95, .26)
    shoulder = pt(-.83, .67)
    top = pt(-.39, .98)
    high = pt(.20, 1)
    edge = pt(.71, .79)
    tip = pt(.18, .55)
    ridge = pt(-.45, .59)
    base = pt(-.55, 0)
    foot = pt(.61, .04)
    p.poly(c[1], base, pt(-.94, .12), left, shoulder, top, high, edge,
           pt(.97, .45), right, foot, pt(.23, 0))
    p.poly(c[2], left, shoulder, top, high, edge, pt(.97, .45),
           pt(.88, .22), pt(.55, .15), pt(-.3, .11), pt(-.88, .22))
    p.poly(c[4], pt(-.92, .26), left, shoulder, top, ridge, pt(-.25, .31), pt(-.63, .19))
    p.poly(c[3], pt(-.58, .19), ridge, tip, edge, pt(.48, .42), pt(.29, .16))
    p.poly(c[5], shoulder, top, high, edge, tip, ridge)
    p.poly(c[6], shoulder, top, high, pt(-.04, .85), ridge)
    p.line(c[7], shoulder, top, pt(-.09, .98))
    p.line(c[4], ridge, tip, pt(.43, .66))
    if w > 6:
        p.line(c[1], pt(.54, .16), pt(.59, .32), pt(.52, .37), pt(.72, .53))
        p.line(c[3], pt(.6, .16), pt(.65, .32))
        p.line(c[5], pt(-.87, .36), pt(-.72, .45), pt(-.69, .57))
        p.line(c[2], pt(-.39, .10), pt(-.26, .22), pt(-.19, .22))
        for j in range(w):
            a = p.rng.uniform(-.68, .67)
            b = p.rng.uniform(.18, .81)
            n = 5 if b > .66 else (3 if a < -.42 else 2)
            color = c[n+j%3]
            v, u = pt(a, b)
            p.line(color, (v, u), (v+j%2, u))
        if w > 11:
            p.line(c[3], pt(-.3, .97), pt(-.13, .81), pt(-.23, .70), pt(-.18, .53))
            p.line(c[7], pt(-.24, .97), pt(-.07, .82))
            _fleck(p, *pt(-.45, .78), c[7])
        if moss:
            _moss(p, *pt(-.27, .87), w//2)
            _moss(p, *pt(-.62, .27), w//4)
            _moss(p, *pt(.42, .15), w//3)


def _scholar(p):
    """Weathered, naturally pierced Taihu limestone for a courtyard."""
    c = SLATE
    p.shadow(16, 4)
    p.poly(c[1], (-10, 3), (-13, 9), (-8, 19), (-12, 24), (-10, 32),
           (-5, 38), (-4, 46), (3, 50), (7, 48), (5, 43), (11, 39),
           (12, 32), (7, 25), (10, 18), (9, 15), (14, 9), (12, 4), (5, 2))
    p.poly(c[3], (-10, 6), (-11, 10), (-6, 19), (-11, 26), (-9, 32),
           (-3, 38), (-3, 46), (2, 49), (5, 48), (3, 42), (9, 39),
           (10, 33), (4, 26), (7, 18), (5, 13), (10, 9), (7, 6))
    p.poly(c[5], (-9, 8), (-5, 18), (-11, 26), (-9, 31), (-3, 38),
           (-3, 46), (2, 49), (0, 40), (-3, 34), (-3, 24), (2, 19), (0, 12))
    p.line(c[6], (-10, 26), (-9, 30), (-4, 37), (-3, 45), (2, 49))
    p.line(c[6], (4, 42), (8, 39), (9, 36))
    p.line(c[4], (4, 26), (6, 18), (4, 15))
    p.line(c[4], (-3, 8), (2, 12), (4, 10))
    for x, y, w, h in ((3, 34, 4, 5), (-2, 20, 4, 4), (5, 10, 2, 2)):
        p.oval(c[6], x-1, y-2, w, h+1)
        p.oval(c[1], x, y, w+1, h)
        p.oval((0, 0, 0, 0), x, y, w, h-1)
    for x, y in ((0, 46), (-7, 30), (8, 32), (-1, 12), (3, 24), (-6, 25)):
        _fleck(p, x, y, c[2])
        p.dots(c[6], (x-1, y+1))
    _moss(p, -7, 34, 3)
    _moss(p, 7, 17, 3)
    _stone(p, -10, 2, 7, 9, RIVER)
    _stone(p, 7, 2, 8, 6, SLATE)
    _grass(p, -1, 2, 5, 6, MOSS, 7)


def _pebbles(p, pebbles, c):
    for i, (x, y, w) in enumerate(pebbles):
        h = max(1, w//2)
        p.shadow(w+1, 1, y-1, x)
        p.oval(c[1], x, y, w, h)
        p.oval(c[3+i%2], x, y+1, w, h)
        p.line(c[6], (x-w+1, y+1), (x, y+h+1))
        p.dots(c[5], (x+1, y+1))


def _rocks(add):
    for key, name, size, block, c, pieces in (
        ("rock", "Slate rock", (24, 19), (17, 8), SLATE, [(0, 2, 9, 13, False)]),
        ("rock_moss", "Mossy stone", (26, 22), (18, 9), RIVER, [(0, 3, 9, 15, True)]),
        ("rock_flat", "Flat granite", (30, 15), (19, 7), GRANITE, [(0, 2, 12, 9, False)]),
        ("rock_split", "Split rock", (38, 27), (26, 10), SLATE,
         [(-3, 4, 12, 19, False), (8, 2, 7, 10, False)]),
        ("rock_pillar", "Standing stone", (32, 44), (19, 10), GRANITE,
         [(1, 3, 10, 37, False), (-8, 2, 5, 9, False)]),
        ("boulder", "Granite boulder", (48, 37), (34, 15), GRANITE,
         [(0, 3, 20, 30, False)]),
        ("boulder_moss", "Mossy boulder", (48, 40), (35, 15), SLATE,
         [(2, 4, 18, 32, True), (-15, 2, 6, 8, False)]),
        ("boulder_river", "River boulders", (58, 33), (46, 13), RIVER,
         [(-10, 4, 15, 21, True), (11, 3, 14, 25, False), (1, 2, 7, 9, False)]),
        ("outcrop", "Slate outcrop", (76, 54), (60, 19), SLATE,
         [(6, 9, 17, 41, True), (-14, 6, 17, 25, False),
          (21, 3, 13, 20, True), (-2, 3, 10, 16, False), (-27, 2, 7, 9, False)]),
        ("rock_stack", "Balanced river stones", (32, 34), (18, 8), RIVER,
         [(0, 2, 12, 9, False), (-1, 10, 10, 8, False),
          (1, 17, 6, 7, False), (-1, 23, 4, 5, False)]),
        ("stepping_stone", "Stepping stone", (28, 16), (0, 0), SLATE, [(0, 2, 11, 10, False)]),
    ):
        def group(p):
            for x, y, w, h, moss in pieces:
                _stone(p, x, y, w, h, c, moss)
        add(key, name, size, group, block)
    add("taihu", "Taihu scholar’s rock", (42, 56), _scholar, (24, 11))
    for key, name, c, pieces in (
        ("pebble", "Single pebble", SLATE, [(0, 3, 3)]),
        ("pebbles", "Pebble trio", SLATE, [(-5, 4, 3), (2, 7, 4), (7, 3, 2)]),
        ("pebbles_river", "River gravel", RIVER, [(-8, 7, 2), (0, 7, 5), (-5, 3, 1), (8, 3, 2)]),
        ("pebbles_sand", "Sandstone chips", GRANITE, [(-7, 5, 3), (1, 4, 2), (6, 9, 3), (8, 2, 1)]),
    ):
        add(key, name, (26, 15), lambda p: _pebbles(p, pieces, c), ink=None)


def _rings(p, x, y, w, h):
    for i, color in enumerate((0, 3, 6, 5, 4, 6, 4, 5)):
        a, b = w-i, h-round(i*h/w)
        if a < 1 or b < 1:
            break
        p.oval(WOOD[color], x, y, a, b)
    p.line(WOOD[2], (x+w, y+1), (x+w//2, y), (x+w//3, y+1))
    p.dots(WOOD[3], (x, y), (x-1, y))
    p.line(WOOD[7], (x-w//2, y+h-2), (x, y+h-2))


def _mushroom(p, x, y, r, c, spots):
    h = r+1
    p.shadow(r, 1, y, x)
    p.oval(WOOD[2], x, y+h//2, r//2, h//2+1)
    p.oval(CREAM[5], x, y+h//2, max(1, r//2-1), h//2)
    p.line(CREAM[7], (x-1, y+1), (x-1, y+h-2))
    p.oval(c[1], x, y+h, r, 2)
    p.oval(CREAM[3], x, y+h-1, r-1, 1)
    # Paint only the dome so its bottom doesn't hide the golden gills.
    for j in range(1, r+1):
        w = round((r*r-(j-1)**2)**.5)
        p.line(c[2], (x-w, y+h+j), (x+w, y+h+j))
        p.line(c[4], (x-w, y+h+j), (x+w-2, y+h+j))
    p.line(c[3], (x-r, y+h), (x+r, y+h))
    p.line(c[6], (x-r+1, y+h+1), (x-r+2, y+h+3), (x-1, y+h+r-1))
    if spots:
        _fleck(p, x-1, y+h+2, CREAM[7])
        p.dots(CREAM[6], (x+r-2, y+h+1), (x-1, y+h+r-1))
        if r >= 5:
            _fleck(p, x+1, y+h+3, CREAM[7])
            p.dots(CREAM[6], (x-r+2, y+h+1))


def _stump(p, w, h, moss, hollow):
    p.shadow(w+5, 4)
    for dx in (-w-4, w+4, -2, 5):
        _branch(p, [(dx, 3, 1), (dx//2, 6, 3), (dx//2, 10, 3)])
    p.rect(WOOD[1], -w+1, 5, w-1, h)
    for x in range(-w+1, w, 3):
        v = 3 if x <= 0 else 2
        y = p.rng.randint(4, 8)
        p.line(WOOD[v], (x, h), (x, y+2), (x-1, y), width=2)
        p.line(WOOD[v+1], (x-1, h-4), (x-1, y+2))
    _rings(p, 0, h, w, max(4, w//2))
    if hollow:
        p.oval(WOOD[0], 0, h, w-3, w//2-1)
        p.oval(INK, 0, h+1, w-4, w//2-2)
        p.line(WOOD[3], (-w+3, h), (-w+4, h-2), (-1, h-3))
    if moss:
        _moss(p, -w//2, h+2, w//3)
        _moss(p, w//2, 6, w//2)
        _mushroom(p, -w, 3, 4, SCARLET, True)
        _mushroom(p, -w+5, 2, 3, SCARLET, True)
    else:
        _grass(p, w-1, 3, 3, 6, MOSS, 5)


def _log(p, length, slope, moss):
    r = 7
    for x in range(-length, length+1, 4):
        p.shadow(7, 3, 4+round((length-x)*slope), x)
    def center(x):
        return 10+round((length-x)*slope)
    _branch(p, [(-5, center(-5), 3), (-7, center(-5)+9, 2), (-11, center(-5)+13, 1)])
    for x in range(-length, length+1):
        p.oval(WOOD[1], x, center(x), 5, r)
    for x in range(-length-2, length+1):
        y = center(x)
        p.line(WOOD[3], (x, y-3), (x, y+5))
        p.line(WOOD[5], (x, y+4), (x, y+6))
    for i, dy in enumerate((-5, -3, 0, 2, 5)):
        for x in range(-length, length-3, 9):
            b = x+p.rng.randint(3, 8)
            p.line(WOOD[2 if i < 3 else 4], (x, center(x)+dy), (b, center(b)+dy+1))
    p.oval(WOOD[1], -4, center(-4), 3, 2)
    p.line(WOOD[4], (-5, center(-4)), (-3, center(-4)))
    _rings(p, length, center(length), 5, 7)
    if moss:
        _moss(p, -length//2, center(-length//2)+6, length//2)
        _moss(p, 6, center(6)+5, 4)
        _grass(p, 3, center(3)-7, 4, 6, MOSS, 6)


def _fallen(p, leafy):
    paths = [[(-15, 4, 1), (-7, 6, 1), (3, 5, 1), (8, 9, 1), (15, 10, 0)],
             [(-6, 6, 1), (-2, 12, 0), (3, 13, 0)], [(6, 7, 0), (12, 3, 0)]]
    for nodes in paths:
        _branch(p, nodes)
    for x in (-9, 3, 12):
        p.shadow(5, 1, 3, x)
    if leafy:
        for x, y, dx, dy in ((1, 13, 5, 4), (-2, 11, -6, 4), (9, 9, 1, 6),
                              (12, 10, 5, 2), (8, 6, 6, -1)):
            _blade(p, x, y, dx, dy, 2, LEAF, 4, 1)
    p.dots(WOOD[6], (-15, 4))


def _litter(p, c):
    for i in range(15):
        x, y = p.rng.randint(-12, 12), p.rng.randint(2, 10)
        p.shadow(2, 1, y-1, x)
        sign = 1 if i%2 else -1
        _fleck(p, x, y, c[2], sign < 0)
        _fleck(p, x+sign, y+1, c[4+i%3], sign < 0)
        p.dots(c[6], (x+2*sign, y+1))


def _shoot(p, x, y, h):
    p.shadow(6, 2, y, x)
    p.poly(WOOD[1], (x-5, y), (x+5, y), (x+2, y+h-6), (x, y+h))
    for i in range(4):
        w, dy = 5-i, y+round(h*i/5)
        c = LEAF if i == 3 else WOOD
        p.poly(c[3], (x-w, dy), (x+w, dy), (x-w+1, dy+6))
        p.line(c[6], (x-w, dy+1), (x-w+1, dy+5), (x+w, dy))
    _blade(p, x, y+h-5, 2, 7, 1, LEAF, 4)


def _woodland(add):
    for key, name, w, h, moss, hollow in (
        ("stump", "Tree stump", 10, 15, False, False),
        ("stump_small", "Small stump", 7, 11, False, False),
        ("stump_moss", "Mushroom stump", 12, 18, True, False),
        ("stump_hollow", "Hollow stump", 11, 20, True, True),
    ):
        add(key, name, (w*2+18, h+12), lambda p: _stump(p, w, h, moss, hollow), (2*w, w))
    for key, name, length, slope, moss in (
        ("log", "Fallen log", 14, 0, False),
        ("log_moss", "Moss-covered log", 19, .08, True),
        ("log_slant", "Sloping log", 14, .54, True),
    ):
        add(key, name, (2*length+18, 42 if slope > .2 else 32),
            lambda p: _log(p, length, slope, moss), (length*2+4, 11+round(length*slope)))
    add("branch", "Dry branch", (38, 19), lambda p: _fallen(p, False))
    add("branch_leaf", "Leafy branch", (42, 22), lambda p: _fallen(p, True))
    for key, name, c in (
        ("leaves", "Fallen leaves", MOSS), ("leaves_maple", "Fallen maple leaves", SCARLET),
        ("leaves_ginkgo", "Ginkgo leaves", GOLD), ("petals", "Cherry petals", SAKURA),
    ):
        add(key, name, (34, 16), lambda p: _litter(p, c), ink=None)
    for key, name, c, spots, cluster in (
        ("mushroom", "Spotted mushroom", SCARLET, True, [(0, 3, 6)]),
        ("mushrooms", "Red mushroom family", SCARLET, True, [(-3, 4, 6), (5, 3, 4), (-8, 2, 3)]),
        ("mushroom_gold", "Golden mushrooms", GOLD, False, [(4, 4, 5), (-4, 3, 4)]),
        ("shiitake", "Shiitake patch", WOOD, False, [(-6, 6, 4), (3, 5, 6), (-2, 2, 3)]),
        ("mushroom_white", "Ivory mushrooms", CREAM, False, [(-3, 3, 5), (5, 2, 4)]),
    ):
        def mushrooms(p):
            for x, y, r in cluster:
                _mushroom(p, x, y, r, c, spots)
        add(key, name, (28, 24), mushrooms)
    add("bamboo_shoot", "Bamboo shoot", (18, 26), lambda p: _shoot(p, 0, 3, 17))
    def shoots(p):
        _shoot(p, -4, 5, 20)
        _shoot(p, 5, 3, 13)
        _grass(p, 0, 2, 6, 5, LEAF, 8)
    add("bamboo_shoots", "Bamboo sprouts", (30, 32), shoots)


def _ripples(p, x, y, w):
    d = ImageDraw.Draw(p.ground)
    d.ellipse([p.xy(x-w, y+2), p.xy(x+w, y-2)], (16, 77, 84, 125))
    for i, (dx, dy, length) in enumerate(((-w-2, 1, 4), (w-3, 0, 6), (-w//2, -2, 6))):
        a = x+dx+p.wind(i)
        d.line([p.xy(a, y+dy), p.xy(a+length, y+dy)], (164, 238, 219, 165))
        d.point(p.xy(a+1, y+dy), (238, 255, 235, 210))


def _pad(p, x, y, r, c, notch):
    """A notched lotus leaf, foreshortened into the surface of the pond."""
    def edge(t, scale=1):
        return x+round(r*cos(t)*scale), y+round(.58*r*sin(t)*scale)
    rim = [edge(notch+.28+5.72*i/25) for i in range(26)]
    p.poly(c[1], (x, y-2), *((a, b-2) for a, b in rim))
    p.poly(c[2], (x, y-1), *((a, b-1) for a, b in rim))
    p.poly(c[4], (x, y), *rim)
    for i in range(25):
        a, b = rim[i], rim[i+1]
        if a[1] > y or a[0] < x-r//2:
            p.poly(c[5], (x, y), a, b)
            p.line(c[6], a, b)
        if i%5 == 0:
            p.line(c[3], (x, y), edge(notch+.28+5.72*i/25, .77))
    p.line(c[6], (x, y), rim[-1])
    _fleck(p, x-r//2, y+1, c[7])
    p.dots(c[7], (x, y))


def _lotus(p, x, y, c, bud=False):
    if bud:
        p.poly(c[2], (x, y), (x-4, y+4), (x-3, y+9), (x, y+14),
               (x+3, y+9), (x+4, y+4))
        _blade(p, x, y+1, -1, 11, 3, c, 4)
        _blade(p, x, y+2, 1, 9, 2, c, 5)
        for dx in (-4, 4):
            _blade(p, x, y, dx, 6, 1, JADE, 4)
        return
    # Tall back petals, a golden disk, then the horizontal petals in front.
    for dx, dy, shade in ((0, 12, 6), (-6, 10, 5), (6, 10, 4), (-9, 7, 5), (9, 7, 4)):
        _blade(p, x, y, dx, dy, 3, c, shade, 1)
    p.oval(GOLD[3], x, y+4, 4, 2)
    p.oval(GOLD[6], x, y+5, 3, 1)
    p.dots(GOLD[7], (x-2, y+6), (x, y+7), (x+2, y+6))
    for dx, dy, shade in ((-10, 4, 5), (10, 4, 4), (-6, 1, 5), (6, 1, 4)):
        _blade(p, x, y, dx, dy, 2, c, shade, 0)
    _blade(p, x, y-1, -1, 5, 3, c, 5)
    _fleck(p, x-2, y+1, c[7])


def _lily(p, style, c):
    if style == "pads":
        for i, (x, y, r, shade) in enumerate(((-7, 15, 10, JADE), (8, 12, 9, LEAF),
                                              (-3, 7, 7, LIME))):
            _ripples(p, x, y-r//2, r)
            _pad(p, x, y, r, shade, i*2-.5)
    elif style in ("stem", "bud", "bank"):
        _ripples(p, 0, 4, 13)
        for x, y in ((-7, 13), (9, 10)):
            p.line(JADE[1], (x//2, 4), (x, y), width=2)
            _pad(p, x, y, 8, JADE if x > 0 else LEAF, 2.5 if x > 0 else .8)
        if style == "bank":
            p.line(JADE[2], (6, 6), (13, 17), width=2)
            _lotus(p, 13+p.wind(2), 17, c, True)
        a, b = -2+p.wind(0), 25 if style == "bank" else 20
        p.line(JADE[1], (0, 3), (-3, 11), (a, b), width=3)
        p.line(LEAF[5], (-1, 4), (-4, 11), (a-1, b))
        _lotus(p, a, b, c, style == "bud")
        _pad(p, 0, 7, 7, JADE, -.6)
    else:
        _ripples(p, 0, 4, 10)
        _pad(p, 0, 9, 10, JADE, -.5)
        if c:
            _lotus(p, p.wind(2), 9, c)


def _reeds(p, kind, count):
    _ripples(p, 0, 4, count+2)
    if kind == "rice":
        for i, x in enumerate((-7, 0, 7)):
            for j in range(5):
                _blade(p, x, 4, 2*(j-2)+p.wind(i+j), 9+(j%3)*2, 1, LIME, 3+j%3)
        return
    if kind == "coins":
        for i, (x, y, r) in enumerate(((-8, 13, 4), (1, 20, 5), (8, 11, 4), (-3, 8, 3))):
            a = x+p.wind(i)
            p.line(JADE[2], (x//2, 4), (a, y), width=2)
            _pad(p, a, y, r, LIME, i*1.3)
        return
    _grass(p, 0, 4, count, 17, JADE, count+5)
    for i, x in enumerate((-6, 1, 6)):
        a, b = x+p.wind(i), (22, 27, 18)[i]
        p.line(LEAF[1], (x//2, 4), (a, b), width=2)
        p.line(LEAF[4], (x//2-1, 4), (a-1, b))
        if kind == "cattail":
            p.line(WOOD[1], (a, b-1), (a, b+10))
            p.oval(BARK[1], a, b+3, 2, 5)
            p.oval(WOOD[3], a, b+4, 1, 4)
            p.line(WOOD[5], (a-1, b+3), (a-1, b+7))
        elif kind in ("iris", "flag"):
            c = IRIS if kind == "iris" else GOLD
            for dx, dy in ((-3, 5), (0, 7), (3, 4), (-5, -1), (5, -1), (0, -4)):
                _blade(p, a, b, dx, dy, 2, c, 4 if dx > 0 else 5, 1)
            _fleck(p, a-1, b, GOLD[6])
    _grass(p, 0, 3, count-2, 11, LEAF, count+3)


def _floaters(p, flower):
    for i in range(10 if flower else 24):
        x, y = p.rng.randint(-14, 14), p.rng.randint(4, 12)
        r = p.rng.choice((2, 3)) if flower else p.rng.choice((1, 2))
        p.oval(JADE[1], x, y-1, r, 1)
        p.oval(LEAF[4+i%2], x, y, r, 1)
        p.dots(LEAF[7], (x-1, y+1))
        if flower and i%3 == 0:
            _flower(p, x, y+1, SNOW, 1)


def _water(add):
    for key, name, style, c, size in (
        ("lily_pad", "Lily pad", "pad", None, (32, 20)),
        ("lily_pads", "Floating lily pads", "pads", None, (48, 26)),
        ("lily_pink", "Pink water lily", "lily", SAKURA, (32, 26)),
        ("lily_white", "White water lily", "lily", SNOW, (32, 26)),
        ("lily_violet", "Violet water lily", "lily", IRIS, (32, 26)),
        ("lotus", "Sacred lotus", "stem", SAKURA, (42, 38)),
        ("lotus_white", "White lotus", "stem", SNOW, (42, 38)),
        ("lotus_bud", "Lotus bud", "bud", SAKURA, (42, 38)),
        ("lotus_bank", "Lotus and bud", "bank", SAKURA, (46, 42)),
    ):
        add(key, name, size, lambda p: _lily(p, style, c), animated=True, ink=JADE[0])
    for key, name, kind, w in (
        ("reeds", "Pond reeds", "reed", 7), ("reeds_thick", "Rush clump", "reed", 11),
        ("cattails", "Cattails", "cattail", 8), ("iris", "Water iris", "iris", 8),
        ("iris_gold", "Yellow flag iris", "flag", 8),
        ("rice", "Rice shoots", "rice", 8), ("pennywort", "Water pennywort", "coins", 8),
    ):
        height = {"rice": 22, "coins": 28, "reed": 32}.get(kind, 42)
        add(key, name, (44 if w > 9 else 36, height), lambda p: _reeds(p, kind, w),
            animated=True, ink=JADE[0] if kind not in ("reed", "rice") else None)
    add("duckweed", "Duckweed", (40, 18), lambda p: _floaters(p, False), ink=None)
    add("frogbit", "Flowering frogbit", (40, 18), lambda p: _floaters(p, True), ink=None)


def build(emit):
    """Emit one sprite (or four wind frames) at a time in a stable order."""
    def category(label):
        def add(key, name, size, recipe, block=(0, 0), animated=False, ink=INK):
            seed = sum(i*ord(c) for i, c in enumerate(key, 1))
            frames = []
            for frame in range(4 if animated else 1):
                p = _Sprite(size, seed, frame)
                recipe(p)
                frames.append(p.finish(ink))
            emit("n_"+key, name, label, frames if animated else frames[0],
                 fps=3, block=block)
        return add

    _trees(category("Trees"))
    _garden(category("Garden"))
    _wildflowers(category("Wildflowers"))
    _rocks(category("Rocks"))
    _water(category("Water plants"))
    _woodland(category("Woodland"))
