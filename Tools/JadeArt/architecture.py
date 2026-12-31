"""Jade village architecture. Original, native-resolution Pillow drawings.

The origin is the top left, coordinates are inclusive. Snap a wall and its
windows/doors/beams to the same baseline. The roof's baseline touches the top
of the wall. For a larger roof, stack crown, any number of fields, then eaves.
Join arguments are the presence of neighbours, not exposed ends.
"""

from math import sin, tau
from random import Random

from PIL import Image, ImageDraw


INK = "#382f39"
DEEP = "#25484a"
GOLD = "#e8aa61"
SUN = "#ffe3a0"
JADE = "#479482"
RED = "#cc4936"
PAPER = "#fff0cd"

# Timber: shadow, heartwood, face, worn edge, glint.
CEDAR = ("#522f31", "#754333", "#b96a3e", "#d88b4c", GOLD)
ELM = ("#483038", "#683e37", "#905438", "#b87347", "#dc9853")
LACQUER = ("#592c39", "#852f32", "#b83b2c", "#df5634", "#ff9950")
PAINT = ("#233c42", DEEP, "#367168", "#589882", "#91c59b")
OAK = ("#543a37", "#905536", "#c78042", "#e5a456", "#ffce79")
STONE = ("#41404a", "#625860", "#8f8380", "#b5a899", "#d9cead")

# Glazed ceramic: deep joint, pan shadow, pan, rib, edge, reflected sky.
SLATE = ("#273341", "#324459", "#415d72", "#567993", "#7aa2b4", "#aec9c8")
CELADON = ("#20343b", DEEP, "#2d6565", "#3b8579", "#63ac90", "#a1c99b")
AMBER = ("#522e34", "#803835", "#aa4d32", "#cf6b34", "#ef993e", "#ffd473")
INKSTONE = ("#2c2d3a", "#3b3c4b", "#4e5060", "#6b6e7c", "#8c96a0", "#c3c5bb")
GLAZES = {"slate": SLATE, "jade": CELADON, "amber": AMBER, "ink": INKSTONE}


class Canvas:
    """Tiny integer-pixel vocabulary; no font, filter or host drawing state."""

    def __init__(self, w=24, h=48):
        self.im = Image.new("RGBA", (w, h))
        self.d = ImageDraw.Draw(self.im)
        self.w, self.h = w, h

    def box(self, x, y, u, v, color):
        self.d.rectangle((x, y, u, v), fill=color)

    def line(self, color, *xy):
        self.d.line(xy, fill=color)

    def dot(self, x, y, color):
        self.d.point((x, y), fill=color)

    def poly(self, color, *xy):
        self.d.polygon(xy, fill=color)

    def oval(self, x, y, u, v, color):
        self.d.ellipse((x, y, u, v), fill=color)

    def paste(self, image, x, y):
        self.im.alpha_composite(image, (x, y))


def _beam(c, x, y, u, h, wood=CEDAR, grain=False):
    """Horizontal cut with a top bevel, dark end grain and shadow underneath."""
    v = y + h - 1
    c.box(x, y, u, v, INK)
    c.box(x + 1, y + 1, u - 1, v - 1, wood[2])
    c.line(wood[3], x + 1, y + 1, u - 1, y + 1)
    if h >= 5:
        c.line(wood[1], x + 1, v - 1, u - 1, v - 1)
    if grain:
        for i in range(x + 3, u - 4, 16):
            c.line(wood[4], i, y + 1, i + 3, y + 1)
            c.line(wood[1], i + 2, y + 2, i + 5, y + 2)
            c.dot(i - 1, v - 2, wood[0])


def _post(c, x, y, w, v, wood=CEDAR):
    u = x + w - 1
    c.box(x, y, u, v, INK)
    c.box(x + 1, y + 1, u - 1, v - 1, wood[2])
    c.line(wood[3], x + 1, y + 1, x + 1, v - 1)
    c.line(wood[1], u - 1, y + 1, u - 1, v - 1)
    if v - y > 14:
        c.line(wood[4], x + 1, y + 5, x + 1, y + 10)
        c.line(wood[0], x + 1, y + 1, u - 1, y + 1)
        c.line(wood[1], x + 2, v - 7, x + 2, v - 4)


def _panel(c, x, y, u, v, wood):
    """Recessed wood panel with an inner field."""
    c.box(x, y, u, v, wood[3])
    c.box(x, y, u - 1, v - 1, wood[0])
    c.box(x + 1, y + 1, u - 2, v - 2, wood[1])
    c.box(x + 2, y + 2, u - 3, v - 3, wood[2])
    c.line(wood[3], x + 2, y + 2, u - 3, y + 2)


def _masonry(c, y, v, material, width=12, height=6):
    # Always a divisor of 24; the ends of offset courses meet at join seams.
    mortar, shadow, face, warm, bevel = material
    c.box(0, y, c.w - 1, v, mortar)
    rng = Random(70)
    for row, t in enumerate(range(y, v, height)):
        b = min(t + height - 2, v)
        for x in range(-(row % 2) * (width // 2), c.w, width):
            u = x + width - 2
            color = rng.choice((face, face, face, warm))
            c.box(x, t, u, b, color)
            c.line(shadow, u, t, u, b, x, b)
            c.line(bevel, x, t + 1, x + 1, t, u - 2, t)
            c.dot(x + rng.randrange(2, width - 2), t + 1, warm)
            c.dot(x + rng.randrange(1, width - 1), b - 1, shadow)


def _planks(c, y, v, wood, vertical=False):
    rng = Random(94)
    c.box(0, y, c.w - 1, v, wood[0])
    if vertical:
        for x in range(0, c.w, 6):
            c.box(x, y, x + 3, v, wood[2])
            c.line(wood[3], x, y, x, v)
            c.line(wood[1], x + 4, y, x + 4, v)
            t = rng.randint(y + 1, v - 8)
            c.line(wood[1], x + 2, t, x + 2, t + 4, x + 3, t + 5)
            c.line(wood[3], x + 1, t + 5, x + 1, t + 7)
            for b in (y + 2, v - 2):
                c.dot(x + 2, b, wood[0])
    else:
        for t in range(y, v, 6):
            b = min(t + 4, v)
            c.box(0, t, c.w - 1, b, wood[2])
            c.line(wood[3], 0, t, c.w - 1, t)
            c.line(wood[1], 0, b, c.w - 1, b)
            k = rng.randint(4, 16)
            c.line(wood[1], k - 3, t + 2, k, t + 2, k + 1, t + 1, k + 4, t + 1)
            c.line(wood[3], k + 1, t + 3, k + 5, t + 3)
            c.dot(k + 2, t + 2, wood[0])


def _sprig(c, x, y, stem, leaf, flower):
    c.line(stem, x, y + 5, x + 4, y + 1, x + 7, y)
    c.line(leaf, x + 1, y + 3, x, y + 1)
    c.line(leaf, x + 3, y + 3, x + 6, y + 3)
    c.box(x + 5, y - 2, x + 6, y + 1, flower)
    c.box(x + 4, y - 1, x + 7, y, flower)
    c.dot(x + 5, y, stem)


def _wall(left, right, kind, wood, plaster=None, height=48):
    c = Canvas(24, height)
    foot = height - 8
    if plaster:
        edge, shade, face, fleck, bright = plaster
        c.box(0, 0, 23, foot, face)
        c.box(0, 0, 23, 10, shade)
        c.box(0, 0, 23, 8, edge)
        for x, y in ((0, 11), (16, 11), (5, 10), (13, foot - 3), (2, foot - 2)):
            c.line(shade, x, y, x + 3, y)
        for x, y in ((8, 14), (18, 26), (4, 32), (12, foot - 4)):
            c.line(fleck, x, y, x + 2, y)
            c.dot(x + 1, y - 1, bright)
        if kind == "lime":
            c.line(shade, 19, 10, 17, 13, 18, 14, 15, 17)
            c.line(shade, 18, 14, 20, 15)
            c.line(bright, 17, 15, 15, 18)
        if kind == "tea":
            _planks(c, foot - 10, foot, wood, True)
            _beam(c, -1, foot - 12, 24, 4, wood)
        if kind == "brace":
            for x, dx in ((0, 1), (23, -1)):
                for i, col in enumerate((INK, wood[1], wood[2], wood[3], INK)):
                    c.line(col, x, 19 - i, x + 14 * dx, 5 - i)
            _post(c, 10, 5, 5, foot, wood)
        if kind == "plum":
            for y in (15, 25):
                _sprig(c, 2, y, edge, shade, fleck)
                _sprig(c, 14, y + 5, edge, shade, fleck)
        if kind == "silk":
            for y in (12, 24):
                for x in range(-6, 29, 12):
                    c.line(shade, x, y, x + 6, y + 6, x, y + 12)
                    c.line(shade, x + 6, y, x, y + 6, x + 6, y + 12)
                    c.line(fleck, x + 3, y + 4, x + 5, y + 6, x + 3, y + 8,
                           x + 1, y + 6, x + 3, y + 4)
    elif kind in ("brick", "stone", "clay"):
        material = {
            "brick": ("#4c464a", "#675f60", "#8c8582", "#9c8e82", "#beb299"),
            "stone": ("#494149", "#786764", "#a8937c", "#b5a084", "#dcc69d"),
            "clay": ("#633f3a", "#8e5041", "#b56348", "#cd7953", "#e59161"),
        }[kind]
        w, h = (12, 7) if kind == "stone" else (8, 5)
        _masonry(c, 6, foot, material, w, h)
    else:
        _planks(c, 6, foot, wood, kind != "boards")
        if kind == "panel":
            for x in (0, 12):
                _panel(c, x, 9, x + 11, foot - 2, wood)

    if kind in ("silk", "plum", "paper", "panel"):
        c.box(0, foot - 7, 23, foot + 6, wood[1])
        _beam(c, -1, foot - 8, 24, 4, wood)
        for x in (0, 12):
            _panel(c, x, foot - 4, x + 11, foot + 3, wood)
        _beam(c, -1, foot + 3, 24, 5, wood, True)
    else:
        _masonry(c, foot + 2, foot + 7, STONE)
        _beam(c, -1, foot - 1, 24, 4, wood)
        c.line(INK, 0, height - 1, 23, height - 1)
    for x, end in ((0, not left), (19, not right)):
        if end:
            _post(c, x, 3, 5, height - 2, wood)
            _beam(c, x - 1, 5, x + 5, 5, wood)
            _beam(c, x - 1, foot + 2, x + 5, 6, STONE)
    _beam(c, -int(left), 0, 23 + int(right), 7, wood, True)
    c.line(wood[0], 0, 7, 23, 7)
    return c.im


def _tile_strip(c, y, glaze, rows=1):
    """Six-pixel centres: concave pan between overlapping half-cylinder ribs."""
    joint, low, pan, rib, edge, sky = glaze
    for n in range(rows):
        t = y + n * 8
        c.box(0, t, c.w - 1, t + 7, pan)
        for i, x in enumerate(range(0, c.w, 6)):
            c.box(x, t, x + 2, t + 7, low)
            c.line(joint, x + 3, t, x + 5, t)
            c.line(rib, x + 4, t + 6, x + 5, t + 6)
            c.line(low, x + 3, t + 7, x + 5, t + 7)
            c.line(joint, x + 2, t + 1, x + 2, t + 6)
            c.box(x, t, x + 1, t + 6, rib)
            c.line(edge, x, t + 1, x, t + 5)
            if (i + n) % 3 == 0:
                c.dot(x, t + 2, sky)
                c.line(rib, x + 5, t + 2, x + 5, t + 4)
            elif (i - n) % 4 == 1:
                c.line(low, x + 3, t + 1, x + 3, t + 4)
            c.line(edge, x, t + 6, x + 1, t + 6)
            c.line(joint, x, t + 7, x + 1, t + 7)


def _tile_lip(c, y, glaze):
    joint, low, pan, rib, edge, sky = glaze
    c.box(0, y, c.w - 1, y + 6, joint)
    for x in range(0, c.w, 6):
        c.line(rib, x + 2, y, x + 5, y)
        c.line(edge, x + 3, y + 1, x + 4, y + 1)
        c.line(pan, x + 3, y + 2, x + 4, y + 2)
        c.box(x - 1, y, x + 2, y + 4, INK)
        c.box(x - 1, y, x + 2, y + 2, rib)
        c.box(x, y - 1, x + 1, y + 3, edge)
        c.line(low, x + 2, y + 1, x + 2, y + 2, x + 1, y + 3, x, y + 3)
        c.dot(x, y, sky)
        c.line(pan, x, y + 1, x + 1, y + 1)
        if x % 12 == 0:
            c.dot(x + 1, y + 1, GOLD)
    # This fragment belongs to the drum in the following tile.
    c.line(rib, c.w - 1, y, c.w - 1, y + 2)
    c.line(INK, c.w - 1, y + 3, c.w - 1, y + 4)
    c.line(ELM[1], 0, y + 6, c.w - 1, y + 6)
    for x in range(3, c.w, 6):
        c.line(ELM[2], x, y + 6, x + 1, y + 6)
    c.line(INK, 0, y + 7, c.w - 1, y + 7)


def _ridge(c, y, glaze):
    joint, low, pan, rib, edge, sky = glaze
    c.box(0, y, c.w - 1, y + 8, joint)
    for i, color in enumerate((edge, rib, pan, low, GOLD, ELM[1], low), 1):
        c.line(color, 0, y + i, c.w - 1, y + i)
    for x in range(0, c.w, 12):
        c.box(x + 3, y, x + 5, y + 4, low)
        c.line(sky, x + 3, y + 1, x + 4, y + 1)
        c.line(rib, x + 3, y + 2, x + 3, y + 3)
        c.dot(x + 4, y + 5, SUN)


def _hip_end(c, right, inset, glaze):
    """Clip the roof to two curves, then draw the raised hip and ridge curl."""
    joint, low, pan, rib, edge, sky = glaze
    h = c.h
    size = max(10, inset + 3)
    # The upper contour bends into a double upturn near the flying eave.
    side = Canvas(size, h)
    pts = [(0, h - 17), (2, h - 14), (4, h - 13),
           (max(4, inset - 5), h - 19), (inset - 2, 17), (inset, 4)]
    clip = Image.new("L", (size, h))
    d = ImageDraw.Draw(clip)
    d.polygon(pts + [(size, 4), (size, h), (0, h)], fill=255)
    empty = clip.point(lambda p: 255 - p)
    if right:
        empty = empty.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    c.im.paste((0, 0, 0, 0), (c.w - size if right else 0, 0), empty)
    # Raised cap rolling down over the diagonal cut edge.
    for k, color in enumerate((INK, edge if right else sky, rib, pan, low, joint)):
        path = [p for x, y in pts for p in (x + k, y)]
        side.line(color, *path)
    for y in range(12, h - 17, 7):
        x = next((u for u in range(size) if clip.getpixel((u, y))), inset)
        side.line(low, x + 1, y, x + 4, y + 1)
        side.line(edge, x + 1, y + 1, x + 3, y + 2)
    # A little gilded chi tail at the ends of the horizontal ridge.
    x = inset - 4
    side.poly(INK, x, 0, x + 2, 0, x + 4, 3, size - 1, 3, size - 1, 10,
              x + 3, 9, x + 1, 6)
    side.line(edge, x + 1, 1, x + 3, 5, size - 1, 5)
    side.line(rib, x + 2, 5, x + 4, 7, size - 1, 7)
    side.line(GOLD, x + 3, 7, x + 4, 8, size - 1, 8)
    side.dot(x + 1, 1, SUN)
    c.paste(side.im.transpose(Image.Transpose.FLIP_LEFT_RIGHT) if right else side.im,
            c.w - size if right else 0, 0)


def _sweep(c, right, glaze, narrow):
    """Lift the outer edge of the skirt in discrete screen-pixel steps."""
    offsets = ([10, 7, 5, 4, 3, 2, 2, 1, 1, 1] if narrow else
               [12, 9, 7, 6, 5, 4, 4, 3, 3, 2, 2, 2, 1, 1, 1, 1])
    h = c.h
    for x, shift in enumerate(offsets):
        k = c.w - 1 - x if right else x
        strip = c.im.crop((k, h - 11, k + 1, h))
        c.im.paste(strip, (k, h - 11 - shift))
        c.box(k, h - shift, k, h - 1, (0, 0, 0, 0))
        if x < 7:
            y = h - 11 - shift
            for j, color in enumerate((INK, glaze[5], glaze[3], glaze[2], glaze[1], INK)):
                c.dot(k, y + j, color)
        if x < 2:
            c.line(INK, k, h - 10 - shift, k, h - shift - 1)
            if x == 1:
                c.line(GOLD, k, h - 8 - shift, k, h - 5 - shift)


def _roof(left, right, glaze, kind):
    h = {"hip": 48, "tower": 72}.get(kind, 24)
    c = Canvas(24, h)
    _tile_strip(c, 0, glaze, h // 8)
    if kind not in ("field", "crown"):
        _tile_lip(c, h - 8, glaze)
    if kind not in ("field", "eave"):
        _ridge(c, 2 if h > 24 else 0, glaze)
        if h > 24:
            c.box(0, 0, 23, 1, (0, 0, 0, 0))
            # The raised saddles also carry the optional ridge ornaments.
            if left and right:
                c.box(8, 0, 15, 2, glaze[0])
                c.line(glaze[3], 9, 1, 14, 1)
    for at_right, end in ((False, not left), (True, not right)):
        if not end:
            continue
        if h > 24:
            single = not left and not right
            _hip_end(c, at_right, 8 if single else 15, glaze)
            _sweep(c, at_right, glaze, single)
        else:
            x, step = (23, -1) if at_right else (0, 1)
            for i, col in enumerate((INK, glaze[4], glaze[2], glaze[0])):
                c.line(col, x + step * i, 0, x + step * i, h - 1)
            if kind in ("eave", "lean"):
                _sweep(c, at_right, glaze, True)
    return c.im


def _gable(left, right, glaze, wood):
    """Two end pieces meet at a peak. Extra spans widen the central frieze."""
    c = Canvas(24, 24)
    _planks(c, 0, 22, wood, True)
    _beam(c, -int(left), 19, 23 + int(right), 5, wood)
    for x in range(0, 24, 12):
        c.line(wood[0], x, 17, x + 6, 11, x + 12, 17)
        c.line(wood[4], x, 18, x + 6, 12, x + 12, 18)
        c.box(x + 5, 15, x + 7, 17, DEEP)
        c.dot(x + 6, 16, GOLD)
    for x in range(24):
        # A curved slope with a flick at the very outside.
        d = min(23 if left else x, 23 if right else 23 - x)
        rise = round(13 * (d / 23) ** 1.7) if left or right else round(13 * d / 11)
        y = 13 - rise - max(0, 3 - d)
        if y:
            c.line((0, 0, 0, 0), x, 0, x, y - 1)
        for i, color in enumerate((INK, glaze[4], glaze[3], glaze[2], glaze[1],
                                   glaze[0], GOLD, wood[1], INK)):
            c.dot(x, y + i, color)
        if x % 6 in (0, 5):
            c.line(glaze[0], x, y + 1, x, y + 3)
            c.dot(x, y + 1, glaze[5])
        if d < 4:
            c.line((0, 0, 0, 0), x, y + 9, x, 23)
    return c.im


def _rustic_roof(left, right, straw):
    c = Canvas()
    rng = Random(718)
    shade, dark, face, bright, light = (
        ("#613c32", "#9f5a31", "#c78038", "#e8a442", "#ffcf68") if straw else
        ("#4d3436", "#754332", "#9b5836", "#bb7040", "#df9552"))
    c.box(0, 4, 23, 46, shade)
    _beam(c, -1, 40, 24, 8, ELM, True)
    for row in reversed(range(5)):
        t = 5 + row * 8
        if straw:
            for x in range(24):
                b = t + rng.randint(6, 9)
                col = rng.choice((face, face, dark, bright))
                c.line(shade, x, b, x, b + 1)
                c.line(col, x, t, x, b - 1)
                c.dot(x, b - 1, dark)
                if x % 3 == 0:
                    c.line(light, x, t + 3, x, t + 5)
        else:
            for x in range(-4 * (row % 2), 24, 8):
                b = t + 7 + (x // 8 + row) % 2
                c.box(x, t, x + 7, b + 1, shade)
                c.box(x, t, x + 6, b - 1, face)
                c.line(bright, x, t + 1, x, b - 1, x + 6, b - 1)
                c.line(dark, x + 2, t + 1, x + 2, b - 5, x + 3, b - 4)
                c.line(light, x + 1, b - 2, x + 3, b - 2)
                c.dot(x + 5, b - 4, shade)
    _beam(c, -1, 1, 24, 7, OAK if straw else CEDAR, True)
    for x in (5, 17):
        c.line(shade, x + 1, 0, x + 2, 7, x - 1, 10)
        c.line(light, x, 1, x + 1, 6, x - 2, 9)
        c.line(dark, x - 1, 1, x, 6, x - 3, 9)
    for end, x, dx in ((not left, 0, 1), (not right, 23, -1)):
        if end:
            for y in range(48):
                k = (47 - y) // 6
                if k:
                    c.line((0, 0, 0, 0), x, y, x + dx * (k - 1), y)
                for i, color in enumerate((INK, light, dark, shade)):
                    c.dot(x + dx * (k + i), y, color)
    return c.im


# Window paper: darkest at the lintel, luminous near the sill.
DAY = ("#385261", "#608289", "#91b1ac", "#b9cfc0", "#dce1bd")
LIT = ("#a34a2c", "#d8762e", "#f8a436", "#ffcf58", "#fff2a0")
RICE = ("#95603e", "#bf8950", "#deb37a", "#efcf8f", PAPER)


def _vista(w, h, night=False):
    """A little ink landscape, shared between the windows and painted silk."""
    c = Canvas(w, h)
    sky, cloud, hill, middle, trees, pine = (
        ("#36365a", "#6a7395", "#585987", "#394769", "#243654", "#1f2a42")
        if night else
        ("#ffe7b4", "#f0c892", "#c8b78a", "#89a083", "#4b7868", "#2d5050"))
    c.box(0, 0, w - 1, h - 1, sky)
    x, y = w * 2 // 3, h // 4
    r = min(5, h // 6)
    c.oval(x - r, y - r, x + r, y + r, SUN if night else "#e8754c")
    if night:
        c.oval(x - r + 3, y - r - 1, x + r + 1, y + r - 2, sky)
        rng = Random(13)
        for _ in range(w // 4):
            c.dot(rng.randrange(w), rng.randrange(max(1, h // 3)), PAPER)
    else:
        for i, j in ((w // 3, 4), (w // 3 - 6, 7)):
            c.line(trees, i - 2, j, i, j + 1, i + 2, j - 1)
    c.line(cloud, x - 7, y + 2, w - 3, y + 2)
    c.line(cloud, 0, y + 4, w // 3, y + 4)
    for offset, col in enumerate((hill, middle, trees)):
        rng = Random(offset + 60)
        horizon = h * (4 + 2 * offset) // 10
        y = horizon
        for i in range(w):
            y += rng.choice((-2, -1, -1, 0, 1, 1, 2))
            y = max(horizon - h // 6, min(horizon + h // 6, y))
            c.line(col, i, y, i, h)
        if offset < 2:
            for _ in range(6):
                i, j = rng.randint(-5, w - 5), horizon + rng.randint(2, 5)
                c.line(cloud, i, j, i + rng.randrange(3, 10), j)
    for i in (4, 10, w - 5):
        j = h // 2 + (i % 3) * 2
        c.line(pine, i, j, i - 1, h)
        for k in range(3):
            t = j + k * 3
            c.poly(pine, i, t, i - 2 - k, t + 3, i + 2 + k, t + 3)
    return c.im


def _lattice(w, h, wood, paper, pattern="key"):
    c = Canvas(w, h)
    top, bevel = wood[0], wood[2]
    if isinstance(paper, Image.Image):
        c.paste(paper, 0, 0)
    else:
        for i, color in enumerate(paper):
            y = (0, 1, 3, h // 3, h * 2 // 3)[i]
            c.box(0, y, w - 1, h - 1, color)
        for x in range(-8, w, 11):
            c.line(paper[2], x, h - 2, x + 6, h - 8)
            c.line(paper[3], x - 1, h - 4, x + 2, h - 7)
    if pattern == "diamond":
        for x in range(-h, w + h, 7):
            c.line(top, x, 0, x + h, h)
            c.line(top, x, 0, x - h, h)
    elif pattern == "key":
        for x in (2, w - 3):
            dx = 1 if x == 2 else -1
            c.line(top, x, 0, x, h - 1)
            for y, dy in ((2, 1), (h - 3, -1)):
                c.line(top, x - 2 * dx, y, x + 3 * dx, y, x + 3 * dx,
                       y + 3 * dy, x, y + 3 * dy)
        for y in (2, h - 3):
            c.line(top, 0, y, w - 1, y)
        x, y = w // 2, h // 2
        c.line(top, x - 2, y, x, y - 2, x + 2, y, x, y + 2, x - 2, y)
        c.line(top, 0, y, x - 2, y)
        c.line(top, x + 2, y, w, y)
        c.dot(x, y, bevel)
    elif pattern == "grid":
        for x in range(3, w, 4):
            c.line(top, x, 0, x, h)
        for y in range(3, h, 6):
            c.line(top, 0, y, w, y)
    else:  # Interrupted rails leave the view unobstructed.
        for x in (3, w - 4):
            c.line(top, x, 0, x, h)
        for y in (3, h - 4):
            c.line(top, 0, y, w, y)
    return c.im


def _window(wood, paper, bays=1, pattern="key", scene=None):
    w = 24 * bays
    c = Canvas(w, 48)
    c.box(2, 12, w - 2, 38, (50, 29, 42, 77))
    c.box(1, 10, w - 2, 34, INK)
    _post(c, 1, 10, 4, 35, wood)
    _post(c, w - 5, 10, 4, 35, wood)
    if scene:
        c.paste(_lattice(w - 10, 21, wood, _vista(w - 10, 21, scene == "night"),
                         "open"), 5, 13)
    else:
        for i in range(bays):
            x = 5 + i * 21
            u = w - 5 if i == bays - 1 else x + 17
            c.paste(_lattice(u - x, 21, wood, paper, pattern), x, 13)
            if i < bays - 1:
                _post(c, u, 11, 4, 35, wood)
    _beam(c, 0, 8, w - 1, 5, wood, True)
    _beam(c, 0, 34, w - 1, 4, wood)
    for x in (3, w - 5):
        c.box(x - 1, 38, x + 2, 40, wood[0])
        c.line(wood[2], x, 38, x, 39)
        c.dot(x, 10, GOLD)
    return c.im


def _round_window(wood, paper, scene=None):
    c = Canvas(48, 48)
    c.oval(8, 9, 42, 43, (47, 31, 38, 76))
    for i, color in enumerate((INK, wood[3], wood[2], wood[1], GOLD, wood[0])):
        c.oval(6 + i, 5 + i, 41 - i, 40 - i, color)
    disc = _lattice(24, 24, wood, _vista(24, 24, scene == "night") if scene else paper,
                    "open" if scene else "diamond")
    mask = Image.new("L", disc.size)
    ImageDraw.Draw(mask).ellipse((0, 0, 23, 23), fill=255)
    c.im.paste(disc, (12, 11), mask)
    for x, y in ((23, 7), (23, 38), (8, 22), (39, 22)):
        c.box(x - 1, y - 1, x + 2, y + 2, wood[0])
        c.box(x, y, x + 1, y + 1, GOLD)
        c.dot(x, y, SUN)
    return c.im


def _ring(c, x, y):
    c.oval(x - 3, y - 3, x + 3, y + 3, INK)
    c.oval(x - 2, y - 2, x + 2, y + 2, GOLD)
    c.box(x - 1, y - 1, x + 1, y + 1, CEDAR[1])
    c.line(SUN, x - 2, y, x - 2, y - 1, x - 1, y - 2, x + 1, y - 2)
    c.dot(x + 1, y + 2, OAK[2])


def _door(wood, kind, paper=RICE, single=False):
    w = 24 if single else 48
    c = Canvas(w, 48)
    c.box(1, 4, w - 2, 47, INK)
    if kind == "open":
        c.box(6, 10, w - 7, 44, "#251f2d")
        c.box(6, 36, w - 7, 44, "#312633")
        c.box(6, 42, w - 7, 44, "#472f35")
        for x, dx in ((6, 1), (w - 7, -1)):
            c.poly(wood[1], x, 9, x + 5 * dx, 12, x + 5 * dx, 41, x, 45)
            c.line(wood[3], x, 9, x + 5 * dx, 12, x + 5 * dx, 41, x, 45)
            c.line(wood[0], x + dx, 13, x + dx, 41)
            c.line(wood[0], x + dx, 29, x + 4 * dx, 29)
            c.dot(x + 4 * dx, 31, GOLD)
    elif kind == "planks":
        planks = Canvas(16, 36)
        _planks(planks, 0, 35, wood, True)
        c.paste(planks.im, 4, 9)
        for y in (12, 34):
            _beam(c, 4, y, w - 5, 5, wood)
            for x in (6, w - 7):
                c.dot(x, y + 2, INK)
        _ring(c, 15, 26)
    else:
        for i in range(2):
            x = 5 + 19 * i
            c.box(x, 8, x + 17, 43, wood[2])
            c.line(wood[3], x, 9, x, 43)
            c.line(wood[1], x + 17, 9, x + 17, 43)
            if kind == "court":
                _panel(c, x + 1, 10, x + 16, 41, wood)
                for y in (14, 20, 32, 38):
                    for u in (x + 4, x + 8, x + 12):
                        c.box(u, y, u + 1, y + 1, wood[0])
                        c.dot(u, y, SUN)
                _ring(c, x + (12 if i == 0 else 5), 26)
            else:
                c.box(x + 1, 9, x + 16, 29, wood[0])
                c.paste(_lattice(14, 18, wood, paper, "grid" if kind == "slide"
                                 else "key"), x + 2, 10)
                _panel(c, x + 1, 32, x + 16, 42, wood)
                handle = x + (15 if i == 0 else 2)
                c.box(handle - 1, 29, handle + 1, 32, INK)
                c.line(GOLD, handle, 29, handle, 31)
    for x in (0, w - 5):
        _post(c, x, 3, 5, 46, wood)
        _beam(c, x, 39, x + 4, 6, STONE)
        c.line(GOLD, x + 1, 11, x + 3, 11)
    _beam(c, 0, 44, w - 1, 4, STONE)
    _beam(c, 0, 2, w - 1, 7, wood, True)
    for x in (3, w - 6):
        c.box(x - 1, 4, x + 2, 7, wood[0])
        c.box(x, 4, x + 1, 5, GOLD)
        c.dot(x, 4, SUN)
    return c.im


def _moon_gate(wood, garden=False):
    c = Canvas(48, 48)
    for i, col in enumerate((INK, wood[4], wood[3], wood[2], wood[1], INK)):
        c.oval(i, i, 47 - i, 49 - i, col)
    if garden:
        for x, y, u, v in ((2, 15, 7, 17), (12, 3, 14, 8), (4, 38, 9, 35)):
            for a, dx in ((0, 1), (47, -1)):
                c.line(wood[0], a + x * dx, y, a + u * dx, v)
        c.oval(6, 6, 41, 44, (0, 0, 0, 0))
        c.box(12, 35, 35, 47, (0, 0, 0, 0))
    else:
        c.oval(6, 6, 41, 44, "#211e2d")
        c.box(12, 32, 35, 47, "#211e2d")
        for x, dx in ((12, 1), (35, -1)):
            c.line(wood[1], x, 37, x, 45, x + 11 * dx, 45)
        _beam(c, 9, 44, 38, 4, wood)
    for x in (2, 36):
        _beam(c, x, 41, x + 9, 7, wood)
    return c.im


def _column(wood, h=48):
    """Stacked bracket arms (dougong), a banded shaft and a carved stone shoe."""
    c = Canvas(24, h)
    _post(c, 8, 8, 8, h - 5, wood)
    c.line(wood[4], 10, 16, 10, h - 15)
    for y in (13, h - 10):
        c.box(8, y, 15, y + 2, wood[0])
        c.line(GOLD, 9, y + 1, 14, y + 1)
        c.dot(10, y + 1, SUN)
    _beam(c, 6, h - 8, 17, 6, STONE)
    _beam(c, 5, h - 4, 18, 4, STONE)
    for i in range(3):
        x, y = i * 3, i * 4
        _beam(c, x, y, 23 - x, 5, wood)
        for k in (x + 1, 19 - x):
            c.box(k, y + 1, k + 3, y + 4, INK)
            c.box(k + 1, y + 1, k + 2, y + 3, wood[3])
            c.dot(k + 1, y + 1, SUN)
    c.box(8, 1, 15, 6, DEEP)
    c.line(JADE, 9, 3, 11, 1, 14, 4, 12, 6, 9, 3)
    c.box(11, 3, 12, 4, GOLD)
    return c.im


def _lintel(left, right, wood, painted):
    c = Canvas()
    _beam(c, -int(left), 0, 23 + int(right), 8, wood, not painted)
    if painted:
        c.box(0, 2, 23, 5, DEEP)
        for x in range(0, 24, 6):
            c.line(JADE, x, 5, x + 3, 2, x + 6, 5)
            c.dot(x + 3, 4, SUN)
        c.line(GOLD, 0, 6, 23, 6)
    for x, end in ((0, not left), (16, not right)):
        if end:
            _beam(c, x, 7, x + 7, 4, wood)
            _beam(c, x + 1, 10, x + 6, 4, wood)
            c.dot(x + 3, 8, SUN)
    return c.im


def _porch(wood, tiled=False):
    c = Canvas(72, 72 if tiled else 48)
    t = c.h - 48
    for x in (0, 48):
        c.paste(_column(wood), x, t)
    for i in range(3):
        c.paste(_lintel(i > 0, i < 2, wood, True), i * 24, t)
        if tiled:
            c.paste(_roof(i > 0, i < 2, SLATE, "lean"), i * 24, 0)
    for x, d in ((16, 1), (55, -1)):
        c.poly(wood[0], x, t + 7, x + 10 * d, t + 7, x, t + 17)
        c.line(wood[3], x, t + 15, x + 7 * d, t + 8)
        c.dot(x + 2 * d, t + 10, GOLD)
    return c.im


def _steps(wood):
    c = Canvas(48, 24)
    for i in range(4):
        x, t = 6 - 2 * i, 6 * i
        _beam(c, x, t, 47 - x, 7, wood, True)
        c.line(wood[4], x + 1, t + 2, 46 - x, t + 2)
        c.line(wood[0], x + 1, t + 5, 46 - x, t + 5)
        if wood == STONE:
            for k in range(14 - (i % 2) * 6, 44 - x, 18):
                c.line(wood[1], k + 1, t + 1, k, t + 2, k, t + 4)
    c.line(INK, 0, 23, 47, 23)
    return c.im


def _fence(left, right, kind, wood):
    tall = kind in ("screen", "partition", "bamboo_screen", "palace")
    c = Canvas(24, 48 if tall else 24)
    bottom = c.h - 1
    a, b = (0 if left else 3), (23 if right else 20)
    if kind in ("garden", "palace"):
        c.box(0, 3, 23, bottom, "#eedab6")
        c.box(0, 5, 23, 11, "#c9a47e")
        _masonry(c, bottom - 6, bottom, STONE)
        c.line(INK, 0, bottom, 23, bottom)
        if tall:
            c.oval(2, 14, 21, 33, INK)
            c.oval(3, 15, 20, 32, STONE[4])
            disc = _lattice(16, 16, PAINT, DAY, "diamond")
            mask = Image.new("L", (16, 16))
            ImageDraw.Draw(mask).ellipse((0, 0, 15, 15), fill=255)
            c.im.paste(disc, (4, 16), mask)
        for x, end in ((0, not left), (19, not right)):
            if end:
                _post(c, x, 4, 5, bottom, STONE)
        _tile_strip(c, 0, INKSTONE)
        _tile_lip(c, 2, INKSTONE)
        c.line(INK, 0, 0, 23, 0)
        return c.im
    if kind in ("screen", "partition"):
        c.box(a, 4, b, 42, wood[1])
        c.paste(_lattice(19, 25, wood, RICE, "key" if kind == "screen" else "grid"),
                5, 6)
        _panel(c, 5, 32, 22, 41, wood)
    if kind == "picket":
        for y in (9, 16):
            _beam(c, a - 1, y, b + 1, 5, ELM)
        for x in (0, 8, 16):
            _post(c, x, 6, 7, 23, wood)
            c.poly(INK, x, 5, x + 3, 2, x + 6, 5, x + 6, 7, x, 7)
            c.poly(wood[3], x + 1, 6, x + 3, 4, x + 5, 6, x + 5, 7, x + 1, 7)
            for y in (10, 17):
                c.dot(x + 3, y, INK)
                c.dot(x + 2, y, wood[4])
        for x, end in ((0, not left), (16, not right)):
            if end:
                _post(c, x, 1, 7, bottom, ELM)
                _beam(c, x, 0, x + 6, 5, wood)
        return c.im
    if kind in ("bamboo", "bamboo_screen"):
        for x in range(0, 24, 4 if tall else 8):
            t = 2 + (x // 4 * 3) % 5
            _post(c, x, t, 4, bottom, wood)
            for y in range(t + 4, bottom - 1, 10):
                c.line(wood[0], x, y, x + 3, y)
                c.dot(x + 1, y + 1, wood[4])
            c.line(wood[4], x + 1, t, x + 2, t)
        for y in (8, bottom - 6):
            _beam(c, -int(left), y, 23 + int(right), 4, wood)
            for x in (1, 17):
                c.line(ELM[0], x - 1, y - 1, x + 2, y + 4)
                c.line(ELM[0], x + 2, y - 1, x - 1, y + 4)
                c.dot(x + 1, y, GOLD)
        return c.im
    if kind in ("carved", "rail"):
        for x in (5, 17):
            c.box(x, 9, x + 2, 18, wood[1])
            c.line(wood[3], x, 10, x, 17)
        for i, color in ((0, wood[0]), (-1, wood[3])):
            c.line(color, 7, 14 + i, 12, 10 + i, 17, 14 + i, 12, 18 + i, 7, 14 + i)
        c.box(11, 13, 13, 15, wood[1])
        c.dot(12, 14, wood[4])
    for y in ((1, 41) if tall else (6, 17)):
        _beam(c, a - 1, y, b + 1, 5, wood, True)
    for x, end in ((0, True), (18, not right)):
        if not end:
            continue
        width = 4 if x == 0 and left else 6
        _post(c, x, 2, width, bottom, wood)
        _beam(c, x, 0 if tall else 2, x + width - 1, 5, wood)
        c.dot(x + 2, 3, wood[4])
        if kind in ("carved", "rail"):
            _beam(c, x, 19, x + 5, 5, wood)
            c.box(x + 1, 0, x + 4, 2, INK)
            c.line(wood[4], x + 2, 1, x + 3, 1)
    return c.im


def _gate(wood):
    c = Canvas(48, 24)
    for x in range(5, 43, 5):
        _post(c, x, 5, 5, 22, wood)
    for x, dx in ((6, 1), (41, -1)):
        for i, col in enumerate((INK, wood[3], wood[2], INK)):
            c.line(col, x, 16 + i, x + 16 * dx, 6 + i)
    for x in (5, 24):
        for y in (6, 17):
            _beam(c, x, y, x + 18, 5, wood)
    for x in (0, 42):
        _post(c, x, 1, 6, 23, ELM)
        _beam(c, x, 0, x + 5, 5, wood)
    _ring(c, 23, 13)
    return c.im


def _balcony(wood):
    c = Canvas(72, 24)
    for i in range(3):
        c.paste(_fence(i != 0, i != 2, "rail", wood), i * 24, -2)
    _beam(c, 0, 17, 71, 7, wood, True)
    for i in (1, 24, 44, 66):
        _beam(c, i, 18, i + 4, 6, ELM)
        c.dot(i + 2, 20, GOLD)
    return c.im


def _painted_screen():
    c = Canvas(72, 48)
    panorama = _vista(64, 32)
    for x, t in ((0, 3), (23, 0), (46, 3)):
        c.box(x + 1, t + 2, x + 24, t + 41, ELM[1])
        c.paste(panorama.crop((x // 23 * 21, 0, x // 23 * 21 + 20, 32)), x + 3, t + 4)
        for u in (x, x + 22):
            _post(c, u, t, 4, 44 + t, ELM)
            c.dot(u + 1, t + 1, GOLD)
        _beam(c, x, t, x + 25, 4, CEDAR)
        _beam(c, x + 1, t + 36, x + 24, 6, ELM)
        c.line(GOLD, x + 6, t + 39, x + 19, t + 39)
    return c.im


# Hand-cut 13-pixel characters. Share radicals so the same shop can hang a
# little cloth banner and a larger inscribed lintel, without a font dependency.
_GRASS = [(0, 1, 12, 1), (3, 0, 3, 3), (9, 0, 9, 3)]
_TREE = [(0, 3, 4, 3), (2, 0, 2, 12), (2, 4, 0, 9), (2, 5, 4, 7)]
_HOUSE = [(6, 0, 7, 1), (1, 3, 1, 2, 11, 2, 11, 3)]
_STROKES = {
    "茶": _GRASS + [(6, 3, 3, 6, 0, 7), (6, 3, 9, 6, 12, 7), (2, 8, 10, 8),
                   (6, 6, 6, 12), (4, 9, 1, 12), (8, 9, 11, 12)],
    "楼": _TREE + [(8, 0, 8, 6), (5, 3, 12, 3), (5, 0, 6, 1), (11, 0, 10, 1),
                  (7, 4, 5, 6), (9, 4, 12, 6), (5, 8, 12, 8),
                  (8, 7, 6, 10, 9, 11, 12, 12), (11, 8, 9, 10, 5, 12)],
    "酒": [(0, 0, 2, 2), (0, 4, 2, 5), (2, 8, 0, 12), (4, 0, 12, 0),
          (4, 12, 4, 3, 12, 3, 12, 12), (7, 0, 7, 5, 5, 7),
          (9, 0, 9, 6, 12, 6), (4, 9, 12, 9), (4, 12, 12, 12)],
    "家": _HOUSE + [(3, 4, 9, 4), (6, 4, 1, 7), (5, 5, 7, 8, 7, 11, 6, 12, 5, 12),
                   (6, 7, 2, 9), (7, 9, 1, 12), (10, 5, 8, 7), (8, 8, 12, 12)],
    "客": _HOUSE + [(4, 3, 1, 6), (4, 4, 9, 4, 6, 7, 0, 9),
                   (3, 5, 7, 7, 12, 8), (3, 9, 9, 9, 9, 12, 3, 12, 3, 9)],
    "栈": _TREE + [(5, 3, 12, 2), (5, 6, 12, 5), (7, 0, 8, 7, 10, 11, 12, 12, 12, 10),
                  (10, 0, 11, 1), (11, 7, 8, 10, 4, 12)],
    "面": [(0, 0, 12, 0), (6, 0, 4, 3), (1, 12, 1, 3, 11, 3, 11, 12, 1, 12),
          (4, 3, 4, 12), (8, 3, 8, 12), (4, 6, 8, 6), (4, 9, 8, 9)],
    "馆": [(2, 0, 0, 4), (2, 2, 4, 2, 3, 4), (2, 5, 2, 12, 4, 10), (8, 0, 9, 1),
          (5, 3, 5, 2, 12, 2, 12, 3), (6, 12, 6, 4, 10, 4, 10, 7, 6, 7),
          (6, 9, 11, 9, 11, 12, 6, 12)],
    "福": [(1, 0, 2, 1), (0, 3, 4, 3, 0, 8), (2, 6, 2, 12), (3, 6, 4, 7),
          (5, 0, 12, 0), (6, 2, 11, 2, 11, 5, 6, 5, 6, 2),
          (5, 7, 12, 7, 12, 12, 5, 12, 5, 7), (8, 7, 8, 12), (5, 9, 12, 9)],
}


def _glyph(c, x, y, char, color):
    for stroke in _STROKES[char]:
        c.line(color, *(v + (x if i % 2 == 0 else y) for i, v in enumerate(stroke)))


def _plaque(text, wood, field):
    c = Canvas(48, 24)
    c.box(4, 4, 45, 23, (38, 19, 37, 112))
    _beam(c, 0, 0, 47, 23, wood)
    c.box(2, 2, 45, 20, wood[0])
    c.box(3, 3, 44, 19, GOLD)
    c.box(4, 4, 43, 18, field)
    for x, dx in ((3, 1), (44, -1)):
        for y, dy in ((3, 1), (19, -1)):
            c.line(GOLD, x + dx * 3, y, x + dx * 3, y + dy * 3, x, y + dy * 3)
            c.dot(x + dx, y + dy, SUN)
    for i, char in enumerate(text):
        x = 9 + 17 * i
        _glyph(c, x, 6, char, INK)
        _glyph(c, x, 5, char, SUN)
    return c.im


def _banner(char, wood):
    c = Canvas(24, 48)
    _post(c, 0, 0, 4, 22, ELM)
    _beam(c, 0, 2, 23, 5, CEDAR)
    c.line(INK, 3, 15, 11, 7)
    c.line(GOLD, 4, 15, 12, 7)
    for x in (7, 19):
        c.line(INK, x, 4, x, 12)
        c.line(GOLD, x - 1, 5, x - 1, 11)
    c.poly(INK, 4, 10, 22, 10, 22, 42, 13, 38, 4, 42)
    c.poly(wood[2], 5, 11, 21, 11, 21, 40, 13, 36, 5, 40)
    c.box(6, 11, 7, 37, wood[3])
    c.box(19, 11, 20, 37, wood[1])
    c.line(GOLD, 5, 13, 21, 13)
    c.line(GOLD, 5, 36, 13, 33, 21, 36)
    _glyph(c, 7, 18, char, wood[0])
    _glyph(c, 7, 17, char, PAPER)
    for x in (5, 20):
        c.box(x, 40, x + 1, 45, wood[1])
        c.line(GOLD, x, 40, x, 43)
        c.dot(x, 46, wood[3])
    return c.im


def _blessing():
    c = Canvas(24, 24)
    c.poly(INK, 12, 0, 23, 11, 12, 23, 0, 11)
    c.poly(RED, 12, 1, 22, 11, 12, 22, 1, 11)
    c.line(GOLD, 12, 2, 21, 11, 12, 21, 2, 11, 12, 2)
    _glyph(c, 5, 5, "福", "#551f2a")
    return c.im


def _lantern():
    c = Canvas()
    c.line(INK, 11, 0, 11, 14)
    c.line(GOLD, 12, 0, 12, 14)
    c.box(10, 35, 13, 44, LACQUER[1])
    c.line(RED, 11, 36, 11, 46)
    c.line(GOLD, 12, 36, 12, 44)
    c.oval(9, 35, 14, 39, INK)
    c.box(10, 36, 13, 38, GOLD)
    c.dot(11, 36, PAPER)
    for i, col in enumerate((INK, LACQUER[1], RED, "#ed6032", "#ff843c")):
        c.oval(2 + i, 10 + i, 21 - i, 34 - i, col)
    c.oval(7, 15, 15, 29, "#ffae43")
    for y in (16, 20, 24, 28):
        c.line(RED, 4, y - 1, 8, y, 15, y, 19, y - 1)
        c.line(GOLD, 7, y + 1, 10, y + 1)
    c.line(SUN, 9, 14, 7, 18, 7, 23)
    for y in (9, 31):
        _beam(c, 6, y, 17, 5, ELM)
        c.line(GOLD, 8, y + 1, 15, y + 1)
    # Leave room for a little daylight under the tassel on a 48px facade.
    return c.im.crop((0, 5, 24, 53))


def _awning(wood, striped):
    c = Canvas(72, 24)
    _beam(c, 1, 0, 70, 5, ELM, True)
    linen = ("#8e5037", "#bd7849", "#e5b875", "#f8d995", "#fff1bc")
    for i in range(6):
        x, u = 6 + 10 * i, 12 * i
        tone = linen if striped and i % 2 == 0 else wood
        c.poly(INK, x, 2, x + 9, 2, u + 11, 14, u + 11, 19,
               u + 8, 22, u + 3, 22, u, 19, u, 14)
        c.poly(tone[3], x + 1, 3, x + 8, 3, u + 10, 13, u + 1, 13)
        c.line(tone[4], x + 2, 4, u + 2, 12)
        c.line(tone[2], x + 7, 4, u + 9, 11)
        c.box(u + 1, 14, u + 10, 17, tone[2])
        c.box(u + 2, 18, u + 9, 19, tone[1])
        c.box(u + 3, 20, u + 8, 20, tone[1])
        c.line(tone[4], u + 1, 14, u + 10, 14)
        c.line(GOLD, u + 1, 16, u + 3, 18, u + 8, 18, u + 10, 16)
        if not striped:
            c.line(tone[4], u + 4, 10, u + 6, 7, u + 8, 10, u + 4, 10)
    return c.im


def _shop(wood, tea):
    c = Canvas(72, 48)
    c.box(3, 4, 68, 45, INK)
    c.box(6, 6, 65, 30, "#603634")
    for x in range(6, 66, 6):
        c.line(ELM[0], x, 6, x, 30)
    for x in (0, 64):
        _post(c, x, 3, 8, 46, wood)
    _beam(c, 0, 0, 71, 7, wood, True)
    for row, y in enumerate((16, 30)):
        _beam(c, 7, y, 64, 4, CEDAR)
        for i in range(5):
            x = 10 + i * 11
            tone = (PAINT, STONE, LACQUER, OAK, ELM)[(i + 2 * row) % 5]
            if tea:
                c.oval(x, y - 8, x + 8, y, INK)
                c.oval(x + 1, y - 7, x + 7, y - 1, tone[2])
                c.line(tone[4], x + 2, y - 4, x + 2, y - 6, x + 4, y - 6)
                c.box(x + 2, y - 9, x + 6, y - 7, INK)
                c.line(GOLD, x + 2, y - 8, x + 5, y - 8)
                c.box(x + 4, y - 5, x + 6, y - 3, PAPER)
                c.dot(x + 5, y - 4, RED)
            else:
                for j in range(3):
                    t = y - (j + 1) * 3
                    c.box(x, t, x + 8, t + 2, tone[1])
                    c.line(tone[4], x + 1, t, x + 7, t)
                    c.line(tone[3], x, t + 1, x + 6, t + 1)
                    c.dot(x + 2 + j, t + 1, PAPER)
    _beam(c, 0, 30, 71, 6, OAK, True)
    for x in range(0, 72, 18):
        _panel(c, x, 36, x + 17, 45, wood)
    _beam(c, 0, 44, 71, 4, wood)
    return c.im


def _chimney(material, frame=None):
    """Three puffs cycle over eight frames; taper both ends of the opacity."""
    rising = frame is not None
    t = 48 if rising else 0
    c = Canvas(24, t + 24)
    if rising:
        for i in range(3):
            phase = (i / 3 + frame / 8) % 1
            x = 11 + round(3 * sin(tau * phase) + 4 * phase)
            y = 51 - round(40 * phase)
            size = 2 + int(4 * phase)
            alpha = int(184 * min(1, phase * 10, (1 - phase) * 2))
            for u, v, r in ((x - 2, y, size), (x + 2, y - 3, size - 1),
                            (x, y - 4, size)):
                c.oval(u - r, v - r, u + r, v + r, (205, 187, 174, alpha))
                c.oval(u - r, v - r, u + r - 1, v + r - 2, (255, 241, 215, alpha))
    bricks = Canvas(12, 18)
    _masonry(bricks, 0, 17, material, 8, 5)
    c.box(5, t + 4, 18, t + 23, INK)
    c.paste(bricks.im, 6, t + 5)
    _beam(c, 3, t + 1, 20, 6, STONE)
    c.box(5, t, 18, t + 2, STONE[4])
    c.box(7, t, 16, t + 1, INK)
    _beam(c, 3, t + 20, 20, 4, ELM)
    return c.im


def _chiwen():
    """Ridge guardian: the dragon-fish grips the ridge with its open jaws."""
    c = Canvas(24, 24)
    colors = {"#": INK, "s": DEEP, "j": JADE, "b": CELADON[4], "x": SUN, "g": GOLD}
    pixels = (
        "    ##",
        "    #x#",
        "    #g#  ##",
        "   #xg# #x#",
        "  #xgj##gg#",
        "  #gbjsgj#",
        " #gbbjjss#    ##",
        " #gbjsbbj#   #g#",
        " #bjsjjsj## #xg#",
        " #bjsjjssbj#gg#",
        " #jjjsjbbbbbjs#",
        "  #jsjbjjgxgjs#   ##",
        "  #sjbjjjg#gjss###g#",
        "   #bjjjsssjbbjjjjg#",
        "   #jjssjgjsjjssss#",
        "  #sjssjsgg#######",
        " #bjjssjsg#x#",
        " #bjsjjjsg###  ###",
        "#bjjsgggggggggggg#",
        "##################",
    )
    for y, row in enumerate(pixels):
        for x, code in enumerate(row):
            if code != " ":
                c.dot(1 + x, y + 1, colors[code])
    _beam(c, 0, 20, 22, 4, PAINT)
    return c.im


def _lotus_spire():
    c = Canvas(24, 24)
    for i in range(3):
        x, y = 9 - i * 3, 10 + i * 4
        c.poly(INK, x - 2, y - 3, 11, y, 24 - x, y - 3, 21 - x, y + 4, x + 2, y + 4)
        c.poly(JADE, x, y - 1, 11, y + 1, 22 - x, y - 1, 20 - x, y + 2, x + 3, y + 2)
        c.line(GOLD, x - 1, y - 2, x + 3, y + 2, 19 - x, y + 2, 23 - x, y - 2)
    c.oval(7, 2, 15, 10, INK)
    c.oval(8, 3, 14, 9, GOLD)
    c.oval(9, 3, 12, 6, SUN)
    c.dot(10, 4, PAPER)
    c.line(INK, 11, 0, 11, 2)
    _beam(c, 1, 20, 21, 4, PAINT)
    return c.im


def build(emit):
    """Emit images only; the caller owns atlas packing and all file I/O."""
    walls, roofs, front, fences, inside = "Walls", "Roofs", "Facades", "Fences", "Interior walls"
    light = dict(light="#ffbb66", radius=60, night=True)

    def sprite(key, name, group, image, block=(0, 0), layer="buildings", **options):
        emit("a_" + key, name, group, image, layer=layer, block=block, **options)

    def run(key, name, group, block, draw, *args):
        frames = [draw(bool(i & 1), bool(i & 2), *args) for i in range(4)]
        sprite(key, name, group, frames, block, join=True)

    cream = ("#bc8964", "#dcad7d", "#ffe3af", "#ecc69a", "#fff0cc")
    lime = ("#b2977b", "#d5bfa1", "#fff0cd", "#ead8b6", "#fffbdd")
    sage = ("#73937b", "#96ad83", "#cbdaac", "#abc699", "#e3e7b6")
    rose = ("#954338", "#b4523b", "#c86945", "#f0ae63", "#ef9655")
    plum = ("#8c6144", "#a9aa7a", "#f8da9e", "#da7960", "#ffe7ab")
    for key, name, kind, wood, plaster in (
        ("tea", "Tea house • cedar & cream", "tea", CEDAR, cream),
        ("lime", "Weathered lime plaster", "lime", ELM, lime),
        ("timber", "Braced timber", "brace", ELM, cream),
        ("jade", "Jade plaster & redwood", "tea", LACQUER, sage),
        ("ivory", "Ivory & jade", "plain", PAINT, lime),
        ("cedar", "Cedar tongue and groove", "slats", CEDAR, None),
        ("boards", "Old elm clapboard", "boards", ELM, None),
        ("red", "Vermilion wood", "slats", LACQUER, None),
        ("brick", "Grey fired brick", "brick", ELM, None),
        ("clay", "Sun-baked brick", "clay", CEDAR, None),
        ("stone", "Cut sandstone", "stone", ELM, None),
    ):
        run("wall_" + key, name, walls, (24, 14), _wall, kind, wood, plaster)

    for key, glaze in GLAZES.items():
        for kind, label in (("hip", "Flying eaves"), ("lean", "Pent roof"),
                            ("crown", "Tile ridge"), ("field", "Roof slope"),
                            ("eave", "Rolled tile edge")):
            run(f"roof_{key}_{kind}", f"{label} • {key}", roofs, (0, 0), _roof, glaze, kind)
    run("roof_jade_tower", "Pagoda • jade", roofs, (0, 0), _roof, CELADON, "tower")
    run("roof_slate_gable", "Cedar gable • slate", roofs, (0, 0), _gable, SLATE, CEDAR)
    run("roof_jade_gable", "Temple gable • jade", roofs, (0, 0), _gable, CELADON, LACQUER)
    run("roof_thatch", "Bound golden thatch", roofs, (0, 0), _rustic_roof, True)
    run("roof_shingle", "Chestnut shingles", roofs, (0, 0), _rustic_roof, False)
    chiwen = _chiwen()
    sprite("chiwen_left", "Ridge dragon • left", roofs, chiwen)
    sprite("chiwen_right", "Ridge dragon • right", roofs, chiwen.transpose(Image.Transpose.FLIP_LEFT_RIGHT))
    sprite("lotus_spire", "Gold lotus finial", roofs, _lotus_spire())
    brick = ("#633f3a", "#8e5041", "#b56348", "#cd7953", "#e59161")
    for key, material in (("brick", brick), ("stone", STONE)):
        sprite("chimney_" + key, f"{key.title()} chimney", roofs, _chimney(material))
        sprite("chimney_" + key + "_smoke", f"Smoking chimney • {key}", roofs,
               [_chimney(material, i) for i in range(8)], fps=4)

    for key, name, color in (("cedar", "Cedar", CEDAR), ("red", "Vermilion", LACQUER)):
        sprite("column_" + key, name + " bracket column", front, _column(color), (12, 8))
        sprite("porch_" + key, name + " porch", front, _porch(color))
        sprite("balcony_" + key, name + " balcony", front, _balcony(color))
        run("beam_" + key, name + " painted beam", front, (0, 0), _lintel, color, True)
    sprite("column_grand", "Grand pavilion column", front, _column(LACQUER, 72), (12, 9))
    sprite("steps_stone", "Stone steps", front, _steps(STONE), layer="ground")
    sprite("steps_wood", "Wooden steps", front, _steps(CEDAR), layer="ground")
    sprite("door_cottage", "Cottage latch door", front, _door(CEDAR, "planks", single=True))
    sprite("door_red", "Red doors & brass rings", front, _door(LACQUER, "court"))
    sprite("door_open", "Open shop doors", front, _door(ELM, "open"))
    for suffix, label, paper, illumination in (
        ("", "", DAY, {}), ("_lit", " • lit", LIT, light)
    ):
        sprite("door_tea" + suffix, "Tea house doors" + label, front,
               _door(ELM, "tea", paper), **illumination)
        sprite("window_key" + suffix, "Key fret window" + label, front,
               _window(CEDAR, paper), **illumination)
        sprite("window_tea" + suffix, "Twin lattice windows" + label, front,
               _window(ELM, paper, 2), **illumination)
        sprite("window_round" + suffix, "Coin window" + label, front,
               _round_window(LACQUER, paper), **illumination)
        sprite("window_jade" + suffix, "Jade diamond window" + label, front,
               _window(PAINT, paper, 1, "diamond"), **illumination)

    sprite("shop_tea", "Tea merchant’s jars", front, _shop(PAINT, True), (72, 8))
    sprite("shop_silk", "Bolt silk display", front, _shop(CEDAR, False), (72, 8))
    sprite("awning_tea", "Jade silk canopy", front, _awning(PAINT, False))
    sprite("awning_red", "Poppy striped awning", front, _awning(LACQUER, True))
    sprite("awning_sun", "Marigold awning", front, _awning(OAK, True))
    for key, name, text, color, field in (
        ("tea", "Tea house", "茶楼", CEDAR, DEEP),
        ("wine", "Wine house", "酒家", LACQUER, "#812633"),
        ("inn", "Village inn", "客栈", ELM, "#4c3233"),
        ("noodles", "Noodle shop", "面馆", OAK, "#38516a"),
    ):
        sprite("sign_" + key, f"{name} • {text}", front, _plaque(text, color, field), layer="decor")
        sprite("banner_" + key, f"Hanging silk • {text[0]}", front,
               _banner(text[0], PAINT if key == "tea" else color), layer="decor")
    sprite("blessing", "Paper blessing • 福", front, _blessing(), layer="decor")
    sprite("lantern", "Tasselled eave lantern", front, _lantern(), layer="decor",
           light="#ff984d", radius=52, night=True)

    bamboo = ("#504632", "#77703a", "#ac9b43", "#d3bb57", "#eed989")
    for key, name, kind, wood in (
        ("split", "Split rail fence", "split", CEDAR),
        ("picket", "Pointed pickets", "picket", OAK),
        ("bamboo", "Lashed bamboo", "bamboo", bamboo),
        ("cane", "Tall cane screen", "bamboo_screen", bamboo),
        ("red", "Vermilion railing", "rail", LACQUER),
        ("stone", "Stone balustrade", "carved", STONE),
        ("garden", "Tiled garden wall", "garden", ELM),
        ("court", "Courtyard tracery wall", "palace", ELM),
    ):
        run("fence_" + key, name, fences, (24, 7), _fence, kind, wood)
    sprite("gate_wood", "Hinged cedar gate", fences, _gate(CEDAR), (48, 6))
    sprite("gate_moon", "Stone moon gate", fences, _moon_gate(STONE, True))
    sprite("gate_tiled", "Roofed courtyard gate", fences, _porch(LACQUER, True))

    for key, name, kind, color, paper in (
        ("cream", "Rice paper & elm", "paper", ELM, cream),
        ("plum", "Plum blossom paper", "plum", CEDAR, plum),
        ("silk", "Red brocade", "silk", ELM, rose),
        ("sage", "Sage damask", "silk", PAINT, sage),
        ("wood", "Carved elm panels", "panel", ELM, None),
    ):
        run("inside_" + key, name, inside, (24, 10), _wall, kind, color, paper)
    run("screen_key", "Silk partition", inside, (24, 6), _fence, "screen", ELM)
    run("screen_grid", "Paper partition", inside, (24, 6), _fence, "partition", CEDAR)
    sprite("screen_mountains", "Folding screen • river peaks", inside, _painted_screen(), (70, 8))
    sprite("inside_door", "Sliding paper doors", inside, _door(CEDAR, "slide"))
    sprite("inside_arch", "Round passage", inside, _moon_gate(ELM))
    sprite("inside_window", "Silk lattice", inside, _window(ELM, RICE, 2, "grid"))
    for scene in ("day", "night"):
        sprite("inside_view_" + scene, f"River view • {scene}", inside,
               _window(ELM, None, 2, scene=scene))
        sprite("inside_round_" + scene, f"Round river view • {scene}", inside,
               _round_window(PAINT, None, scene))
    run("inside_beam", "Elm lintel", inside, (0, 0), _lintel, ELM, False)
    run("inside_painted", "Jade lintel", inside, (0, 0), _lintel, PAINT, True)
    sprite("inside_column", "Interior pillar", inside, _column(ELM), (12, 8))
