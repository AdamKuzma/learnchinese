"""Cutaway timber frames, wall panels and fittings, at the game's 24px pitch."""
from random import Random
from PIL import Image, ImageDraw

from architecture import (Canvas, CEDAR, ELM, PAINT, OAK, LACQUER, GOLD, SUN,
                          INK, PAPER, DAY, RICE, LIT, _beam, _post, _wall,
                          _vista, _window, _round_window, _sprig)

WALNUT = ("#34212a", "#4b2a29", "#6f3f32", "#985938", "#d59151")
TIMBERS = (("elm", ELM), ("walnut", WALNUT), ("cedar", CEDAR), ("red", LACQUER))


def end_face(wood):
    """Solid timber return below the cap, with a bevel and a wooden foot."""
    c = Canvas(8, 38)
    _post(c, 0, 0, 8, 37, wood)
    c.line(wood[1], 4, 4, 4, 11, 5, 12, 5, 18)
    c.line(wood[3], 3, 11, 3, 15)
    c.line(wood[1], 2, 21, 2, 24, 3, 25, 3, 30)
    c.line(wood[3], 4, 26, 4, 29)
    _beam(c, 0, 0, 7, 4, wood)
    c.line(wood[4], 1, 1, 3, 1)
    c.line(wood[4], 1, 13, 1, 17)
    _beam(c, 0, 31, 7, 7, wood)
    c.line(wood[4], 1, 32, 3, 32)
    c.dot(3, 34, GOLD)
    return c.im


def timber(mask, wood):
    """West, east, north, south. Frame zero is the inside corner end-grain."""
    c = Canvas(24, 24)
    if not mask:
        c.box(0, 0, 7, 8, INK)
        c.box(1, 1, 6, 6, wood[3])
        c.box(2, 2, 6, 6, wood[1])
        c.box(3, 3, 5, 5, wood[2])
        c.dot(3, 3, GOLD)
        return c.im
    for bit, x, dx in ((1, 0, 1), (2, 23, -1)):
        if not mask & bit:
            continue
        for i, col in enumerate([INK, wood[3], wood[2], wood[2], wood[2], wood[1], wood[0], INK]):
            c.line(col, x+i*dx, 0, x+i*dx, 23)
        c.line(wood[1], x+3*dx, 2, x+3*dx, 7, x+4*dx, 8, x+4*dx, 13)
        c.line(wood[3], x+2*dx, 14, x+2*dx, 19)
        c.line(wood[4], x+dx, 8, x+dx, 13)
        c.line((44, 25, 29, 78), x+8*dx, 0, x+8*dx, 23)
    for bit, y in ((4, 0), (8, 14)):
        if not mask & bit:
            continue
        _beam(c, -1, y, 24, 10, wood, True)
        c.line(wood[1], 0, y+5, 23, y+5)
        c.line(wood[0], 0, y+7, 23, y+7)
        c.line(wood[3], 0, y+6, 23, y+6)
        c.line(wood[3], 12, y+3, 16, y+3, 17, y+4, 20, y+4)
        c.line(wood[1], 2, y+3, 6, y+3, 7, y+4)
        c.line((44, 25, 29, 85), 0, y-1 if bit == 8 else 10, 23, y-1 if bit == 8 else 10)
        for side, x in ((1, 0), (2, 16)):
            if mask & side:
                c.paste(timber(0, wood), x, y)
    return c.im


def worn(image, key, variant):
    """Keep all perimeter pixels intact so the wear can end on any tile."""
    out = image.copy()
    d = ImageDraw.Draw(out)
    tile = not key.startswith("a_inside_")
    if key in ("a_inside_slats", "a_inside_walnut", "a_inside_wood"):
        # Torn fibres follow the grain. Leave the top and bottom rails intact.
        d.polygon([(7, 12), (9, 16), (10, 14), (10, 25), (8, 29), (7, 25)], WALNUT[0])
        d.line((7, 13, 7, 25, 8, 29), "#d7965c")
        d.line((9, 18, 9, 23), "#231b23")
        d.line((16, 14, 16, 20, 14, 24, 15, 28, 13, 32), WALNUT[0])
        d.line((17, 14, 17, 20, 15, 24), "#c88452")
        d.line((12, 36, 13, 40, 16, 43), INK)
        d.point((6, 33), "#e1a569")
    elif not tile:
        d.polygon([(5, 29), (7, 23), (11, 24), (14, 20), (18, 22), (17, 30),
                   (14, 31), (10, 29)], "#e0b17a")
        d.polygon([(6, 28), (7, 23), (11, 24), (14, 20), (18, 22), (16, 29),
                   (14, 30), (10, 28)], "#825145")
        d.line((8, 25, 16, 25), "#4c3335")
        d.line((13, 23, 13, 25, 10, 25, 10, 28), "#543134")
        d.line((11, 27, 15, 27), "#b57551")
        d.line((10, 8, 13, 12, 12, 16, 15, 18, 14, 23), "#5e3e38")
        d.line((12, 16, 9, 16, 6, 20), "#875543")
        d.line((15, 18, 19, 15), "#a46f50")
        d.line((8, 34, 9, 38, 7, 40), INK)
        d.line((13, 45, 16, 44, 19, 44), WALNUT[1])
    elif "tile" in key:
        for path in ((2, 3, 8, 6, 7, 10, 13, 14, 14, 18, 20, 21),
                     (8, 6, 11, 4, 16, 5), (13, 14, 17, 12, 18, 8)):
            d.line(tuple(v + i % 2 for i, v in enumerate(path)), "#d5c194")
            d.line(path, "#4b3834")
        d.polygon([(5, 9), (8, 6), (10, 9), (8, 11)], "#705142")
    elif key == "rush":
        for x, y, w in [(6, 10, 8), (8, 11, 10), (6, 12, 9), (9, 13, 6), (12, 14, 5)]:
            d.line((x, y, x+w, y), "#704b33")
            d.line((x-2, y-1, x+2, y), "#ffe09a")
            d.line((x+w-1, y, x+w+1, y+1), "#f2cd83")
        d.line((2, 17, 7, 17, 11, 19), "#94693d")
    else:
        rng = Random(72 + variant)
        for x, y in [(3, 5), (9, 13), (5, 18)]:
            w = rng.randrange(6, 12)
            d.line((x+1, y+2, x+w-2, y+2, x+w, y+1), "#e7ac68")
            d.polygon([(x, y), (x+4, y-1), (x+w, y), (x+w-4, y+1), (x+2, y+1)], "#693c30")
            d.line((x+2, y, x+w-2, y), "#3e292a")
            d.point((x+w+1, y), "#593634")
    return out


def parquet(wood, variant, mat=False):
    c = Canvas(24, 24)
    rng = Random(124 + variant)
    c.box(0, 0, 23, 23, wood[0])
    if mat:
        for y in range(0, 24, 2):
            c.line(wood[2], 1, y, 22, y)
            c.line(wood[3], 1, y+1, 22, y+1)
            x = rng.randint(2, 16)
            c.line(wood[4], x, y+1, x+3, y+1)
        for x in (1, 22):
            c.line(PAINT[1], x, 0, x, 23)
            for y in range(0, 24, 4):
                c.dot(x, y, PAINT[4])
    else:
        for x in (0, 12):
            for y in (0, 12):
                horizontal = x == y
                for i in range(0, 12, 4):
                    u, v = (x, y+i) if horizontal else (x+i, y)
                    a, b = (10, 2) if horizontal else (2, 10)
                    c.box(u, v, u+a, v+b, wood[2])
                    c.line(wood[3], u, v, u+(a if horizontal else 0), v+(0 if horizontal else b))
                    t = rng.randint(1, 6)
                    c.line(wood[1], u+t if horizontal else u+1, v+1 if horizontal else v+t,
                           u+t+3 if horizontal else u+1, v+1 if horizontal else v+t+3)
    return c.im


def drapes(color):
    c = Canvas(48, 48)
    c.paste(_window(ELM, None, 2, scene="day"), 0, 0)
    for x, dx in ((1, 1), (46, -1)):
        for i in range(11):
            length = 29 if i < 6 else 27-2*i
            c.line(color[(1, 2, 3, 2, 1)[i % 5]], x+dx*i, 10, x+dx*max(0, i-3), 10+length)
        c.line(GOLD, x, 28, x+dx*4, 27)
        c.line(SUN, x+dx*4, 27, x+dx*5, 31)
        c.dot(x+dx*5, 32, RED)
    _beam(c, 0, 6, 47, 4, ELM)
    return c.im


RED = "#ce432b"


def fan():
    c = Canvas(36, 48)
    for r, ink in [(16, INK), (15, GOLD), (14, PAPER)]:
        c.d.pieslice((18-r, 29-r, 18+r, 29+r), 200, 340, ink)
    for x, y in ((4, 24), (8, 18), (14, 15), (22, 15), (28, 18), (32, 24)):
        c.line("#d09865", x, y, 18, 29)
    _sprig(c, 10, 19, ELM[1], PAINT[2], RED)
    _sprig(c, 18, 18, ELM[1], PAINT[2], "#e77c60")
    c.box(16, 28, 20, 30, ELM[1])
    c.line(RED, 18, 31, 18, 38)
    c.box(17, 36, 19, 39, RED)
    c.dot(18, 35, GOLD)
    return c.im


def shelf():
    c = Canvas(48, 48)
    for x, wood in [(8, PAINT), (16, CEDAR), (23, PAINT)]:
        c.oval(x-3, 20, x+3, 29, wood[0])
        c.oval(x-2, 21, x+2, 28, wood[2])
        c.box(x-2, 19, x+2, 21, wood[1])
        c.line(wood[4], x-1, 22, x-1, 25)
        c.box(x, 24, x+1, 26, PAPER)
    for x, dx in [(31, -3), (36, 0), (41, 2)]:
        c.line(PAINT[0], x, 28, x+dx, 16)
        _sprig(c, x+dx-3, 15, PAINT[1], PAINT[3], "#f6c571")
    c.box(30, 24, 42, 28, CEDAR[0])
    c.box(31, 24, 41, 27, CEDAR[2])
    _beam(c, 1, 29, 46, 5, ELM, True)
    for x in (5, 39):
        _post(c, x, 33, 4, 37, ELM)
    return c.im


def build(emit, finishes):
    for key, wood in TIMBERS:
        emit("room_rim_"+key, "Cutaway • "+key, "_internal",
             [timber(mask, wood) for mask in range(16)], layer="buildings", fps=0)
        emit("room_end_"+key, "Wall return • "+key, "_internal",
             end_face(wood), layer="buildings", fps=0)
    emit("room_void", "Outside room • cutout", "Floors", Image.new("RGBA", (24, 24), "#17131c"), layer="terrain", fps=0)
    for key, name, wood in (("parquet", "Camphor parquet", ELM), ("oak_parquet", "Oak parquet", OAK),
                            ("rush", "Woven rush mat", ("#756039", "#af824c", "#cbac6a", "#e1bd74", "#f6d595"))):
        emit(key, name, "Floors", [parquet(wood, i, key == "rush") for i in range(4)], layer="terrain", fps=0)
    for key, title, kind, wood, plaster in [
        ("mist", "Cloud blue silk", "silk", WALNUT, ("#546477", "#94a8b3", "#b9cccc", "#d1dcce", "#eff1d5")),
        ("lotus", "Lotus and pale oak", "plum", OAK, ("#875650", "#a79369", "#f3ceae", "#d98181", "#fff0c7")),
        ("ivory", "Limewash and walnut", "paper", WALNUT, ("#ac8569", "#d5b992", "#f3e2be", "#e4d1ac", PAPER)),
        ("tea", "Green tea wainscot", "tea", ELM, ("#6c6853", "#96905e", "#c9c686", "#b9b574", "#f2de95")),
        ("slats", "Honey cedar slats", "slats", CEDAR, None),
        ("walnut", "Dark walnut panels", "panel", WALNUT, None),
        ("brick", "Smoke brick and oak", "brick", OAK, None),
    ]:
        frames = [_wall(i & 1 != 0, i & 2 != 0, kind, wood, plaster) for i in range(4)]
        emit("a_inside_"+key, title, "Interior walls", frames, layer="buildings", block=(24, 10), join=True)
    for key, (name, frames, block) in list(finishes.items()):
        if key == "room_void":
            continue
        wall = key.startswith("a_inside_")
        if not wall and frames[0].height != 24:
            continue
        images = [worn(frame, key, i) for i, frame in enumerate(frames)]
        emit(key+"_worn", "Damaged • "+name, "Damaged walls" if wall else "Damaged floors",
             images, layer="buildings" if wall else "terrain", block=block, join=wall, fps=0)
    for key, name, image in [
        ("jade", "Jade lattice window", _window(PAINT, RICE, 2, "diamond")),
        ("pearl", "Pearl window", _round_window(OAK, DAY)),
        ("ember", "Lantern glow window", _window(WALNUT, LIT, 1)),
        ("silk", "Lake view • red drapes", drapes(LACQUER)),
        ("lake", "Lake view • jade drapes", drapes(PAINT)),
        ("panorama", "Mountain panorama", _window(WALNUT, None, 3, scene="day")),
    ]:
        light = dict(light="#ffb44d", radius=52) if key == "ember" else {}
        emit("room_window_"+key, name, "Interior windows", image, layer="decor", **light)
    for key, name, image in [
        ("fan", "Painted plum fan", fan()), ("shelf", "Tea jars and herbs", shelf()),
        ("scroll", "River peaks scroll", _landscape()), ("knot", "Red silk knot", _knot()),
    ]:
        emit("room_hanging_"+key, name, "Wall hangings", image, layer="decor")


def _landscape():
    c = Canvas(48, 48)
    c.box(4, 10, 43, 36, INK)
    c.box(5, 11, 42, 35, PAPER)
    c.paste(_vista(34, 19), 7, 14)
    c.box(36, 27, 38, 30, RED)
    for y in (9, 35):
        _beam(c, 2, y, 45, 4, ELM)
    return c.im


def _knot():
    c = Canvas(24, 48)
    c.line(LACQUER[0], 12, 9, 12, 36)
    for x, y in [(12, 15), (7, 20), (17, 20), (12, 25), (12, 20)]:
        for r, col in [(5, LACQUER[0]), (4, LACQUER[3]), (3, RED)]:
            c.line(col, x-r, y, x, y-r, x+r, y, x, y+r, x-r, y)
    c.box(11, 19, 13, 21, SUN)
    c.box(10, 33, 14, 40, RED)
    c.line(LACQUER[4], 11, 33, 11, 39)
    c.box(11, 31, 13, 33, GOLD)
    return c.im
