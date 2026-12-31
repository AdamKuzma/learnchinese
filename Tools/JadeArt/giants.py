"""Landmark trees for Jade Studio. Positions are pixels above the root collar.

Each tree has its own scaffold and overlapping planes of foliage. The heartwood
and the big shade masses stay still; only the lighter growth catches the wind.
"""

from math import hypot, pi, sin

from nature import (
    BARK, GOLD, INK, JADE, LEAF, MOSS, NEEDLE, RIVER, SAKURA, SCARLET, SLATE,
    WILLOW, WOOD, _Sprite, _blade, _branch, _fleck, _flower, _grass, _moss, _mushroom,
    _ramp, _shoot, _stone, _tuft,
)


def _wood(p, c, *limbs):
    """Carry broken ridges of bark around the bends of a tapered limb."""
    for nodes in limbs:
        _branch(p, nodes, c)
        for (x, y, r), (u, v, s) in zip(nodes, nodes[1:]):
            if r < 4:
                continue
            length = hypot(u-x, v-y)
            dx, dy = (u-x)/length, (v-y)/length
            # Local normal points toward the sunlit side.
            nx, ny = (-dy, dx) if dx+dy >= 0 else (dy, -dx)
            for band, tone in ((-.66, 1), (-.26, 2), (.18, 3), (.54, 4), (.76, 5)):
                start = p.rng.randrange(4)
                while start < length:
                    end = min(length, start+p.rng.randint(4, 14))
                    shift = p.rng.uniform(-.11, .11)
                    path = []
                    for t in (start, (start+end)/2, end):
                        w = r+(s-r)*t/length
                        d = (band+shift)*w
                        path.append((x+dx*t+nx*d, y+dy*t+ny*d))
                        shift += p.rng.uniform(-.09, .09)
                    if w >= 3:
                        p.line(c[tone], *path, width=2 if w > 9 and tone < 5 else 1)
                        a, b = path[0]
                        p.dots(c[tone+1], (a+nx, b+ny))
                    start = end+p.rng.randint(1, 4)


def _knot(p, x, y, w, h, c):
    """A dark hollow with a rolled lip and a split above it."""
    p.line(c[1], (x-w, y), (x+1, y+h+3), (x, y+h+6))
    p.line(c[5], (x-w-1, y), (x-2, y+h+1))
    p.oval(c[1], x, y, w+1, h+1)
    p.oval(c[4], x, y-1, w, h)
    p.oval(c[0], x, y, w-1, h-1)
    p.line(c[2], (x-w+2, y-1), (x, y-h+2), (x+w-2, y-h+3))
    p.line(c[5], (x-w, y-3), (x-1, y-h-1), (x+1, y-h-1))
    p.dots(c[6], (x-w, y-2), (x-w, y-1))


def _foot(p, r, c=WOOD):
    """Splayed buttresses. Only the collar itself blocks a walking character."""
    p.shadow(3*r+4, 7, 9, 2)
    for side, reach, level in ((1, 2.6, 10), (-1, 2.4, 9), (1, 1.8, 5),
                               (-1, 1.6, 5), (-1, .36, 3)):
        x = side*round(reach*r)
        a = round(x*.37)
        b = round(x*.68)+p.rng.randint(-2, 2)
        top = r+6+p.rng.randrange(5)
        _branch(p, [(a, top, r//4), (a+side, 13, r//3),
                    (b, level+3, r//4), (x, level, 1)], c)
        p.line(c[1], (a+2, top+1), (a+side+2, 13), (b+2, level+2), (x, level))
        p.line(c[4], (a-1, top), (a+side-2, 14), (b-1, level+4), (x, level+1))
        p.line(c[5], (a+side-2, 14), (b-1, level+4))
        if reach > 1:
            _moss(p, b, level+3, 2+r//5)
    for x in (-2*r, r+2, 2*r+1):
        for i in range(5):
            _blade(p, x, 7, i*3-6, p.rng.randint(5, 10)-abs(i-2)*2, 1, MOSS, 3+i%3, 1)


def _crown(p, palette, *sites, kind="leaf"):
    """Sites, back to front: x, height, half-width, half-height, exposure."""
    for i, (x, y, w, h, light) in enumerate(sites):
        if w <= 18 or light > 0:
            x += p.wind(i+y)
        _tuft(p, x, y, w, h, palette, light, kind)


def _camphor(p):
    # A high dome, with windows below it between the big lateral limbs.
    _crown(p, JADE, (-58, 102, 35, 25, -2), (56, 99, 41, 24, -2),
           (3, 117, 57, 37, -2), (-40, 134, 41, 32, -1), (46, 129, 42, 33, -1))
    _wood(p, WOOD,
          [(-7, 50, 11), (-30, 64, 9), (-59, 68, 6), (-78, 81, 4), (-84, 99, 1)],
          [(-41, 66, 5), (-48, 77, 3), (-45, 91, 1)],
          [(-72, 77, 3), (-90, 76, 2), (-99, 88, 0)],
          [(1, 45, 12), (23, 59, 10), (48, 62, 7), (69, 75, 4), (70, 95, 1)],
          [(38, 61, 5), (50, 74, 4), (48, 86, 2), (38, 97, 0)],
          [(61, 70, 4), (83, 66, 2), (97, 83, 0)],
          [(-8, 54, 12), (-17, 78, 9), (-29, 92, 6), (-28, 121, 2)],
          [(0, 22, 17), (1, 36, 16), (-4, 50, 15), (1, 66, 13),
           (16, 80, 10), (20, 103, 7), (7, 127, 3)])
    _foot(p, 17)
    p.line(WOOD[1], (-8, 17), (-4, 35), (-9, 49), (-8, 60), (-15, 72), width=2)
    p.line(WOOD[4], (-10, 15), (-6, 33), (-11, 47), (-10, 53), width=2)
    p.line(WOOD[5], (6, 48), (6, 58), (13, 69), (18, 73))
    _knot(p, 2, 37, 6, 9, WOOD)
    _knot(p, -9, 59, 3, 4, WOOD)
    for x, y, w in ((-54, 73, 7), (-30, 70, 6), (34, 66, 6), (2, 25, 4), (-14, 23, 3)):
        _moss(p, x, y, w)
    _mushroom(p, 17, 5, 4, SCARLET, True)
    _mushroom(p, 24, 4, 3, SCARLET, True)
    _crown(p, LEAF,
           (83, 93, 27, 22, -2), (-83, 100, 25, 24, -1), (26, 144, 42, 35, -1),
           (-66, 131, 31, 25, 0), (65, 132, 31, 28, -1), (-17, 154, 43, 31, 0),
           (89, 108, 20, 20, -1), (70, 99, 24, 18, -1), (52, 119, 26, 23, 0),
           (-87, 111, 19, 16, 0), (-64, 102, 24, 20, 0), (-45, 126, 31, 27, 0),
           (-21, 98, 24, 19, -1), (8, 104, 26, 20, -1), (23, 128, 34, 25, 0),
           (-11, 126, 23, 24, 0), (-44, 157, 20, 18, 1), (37, 158, 25, 19, 0),
           (7, 166, 24, 23, 0), (-19, 173, 27, 21, 1),
           (-55, 143, 16, 14, 0), (69, 133, 18, 15, 0), (-31, 145, 20, 16, 1),
           (-8, 153, 17, 14, 0), (0, 117, 19, 16, 0), (-36, 105, 18, 17, 0),
           (-91, 86, 16, 12, -1), (-73, 87, 12, 10, -1), (85, 78, 15, 12, -1),
           (25, 92, 18, 13, -1), (-16, 83, 14, 10, -1), (-2, 88, 10, 8, 0))
    # Small pendant sprays break up the broad eaves of the canopy.
    _crown(p, LEAF, (-95, 78, 9, 7, -1), (-65, 84, 8, 7, 0), (63, 87, 12, 9, -1),
           (-81, 128, 13, 11, 0), (33, 146, 13, 10, 0), (94, 96, 11, 9, -1))
    for x, y, drop in ((-97, 79, 14), (-90, 77, 8), (-64, 84, 14), (25, 86, 11),
                       (64, 84, 10), (84, 73, 16), (91, 76, 12)):
        a = x+p.wind(x)
        p.line(LEAF[1], (x, y), (a+1, y-6), (a, y-drop))
        for i in range(0, drop, 3):
            side = 1 if i%2 else -1
            _blade(p, a, y-i, 3*side, -4, 1, LEAF, 4-i//7)


def _needles(p, x, y, w, h, light):
    """A fan of needles projecting past the soft body of a bough."""
    _tuft(p, x, y, w, h, NEEDLE, light, "pine")
    for i in range(-w+2, w, 4):
        a = x+i
        b = y+round((h-1)*(1-(i/w)**2)**.5)-p.rng.randrange(3)
        lean = round(i*3/w)
        tone = 4+light-int(i > w//3)
        for j in (-2, 0, 2):
            p.line(NEEDLE[tone], (a, b-2), (a+j+lean, b+2-abs(j)//2))
        p.line(NEEDLE[tone+1], (a, b), (a+lean, b+2))
        p.dots(NEEDLE[tone+2], (a+lean-1, b+1))


def _cone(p, x, y):
    p.oval(WOOD[0], x, y, 2, 4)
    for i in range(3):
        _fleck(p, x-1, y-2+i*2, WOOD[3+i%2])
        p.dots(WOOD[5], (x-1, y-1+i*2), (x+1, y-2+i*2))


def _pine(p):
    # The far side of the spire is visible through gaps in the near skirts.
    _crown(p, NEEDLE, (2, 68, 39, 16, -2), (6, 96, 45, 21, -2),
           (-3, 123, 38, 20, -2), (3, 149, 34, 18, -2), (1, 173, 25, 15, -1),
           (-2, 197, 19, 16, -1), (2, 217, 12, 15, -1), kind="pine")
    _wood(p, WOOD,
          [(-1, 36, 4), (-12, 43, 3), (-16, 52, 1), (-21, 54, 0)],
          [(3, 31, 3), (14, 35, 2), (16, 39, 1)],
          [(0, 15, 11), (-1, 30, 9), (2, 68, 8), (-1, 108, 7), (2, 159, 5),
           (0, 189, 4), (3, 223, 2), (2, 237, 0)])
    _foot(p, 11)
    _knot(p, 3, 30, 3, 5, WOOD)
    _stone(p, -19, 5, 8, 10, SLATE, True)
    _stone(p, -27, 4, 5, 5, SLATE)
    # Alternating drooping laterals, each ending in an upturned spray.
    for i, (y, left, right, tilt) in enumerate((
            (70, 58, 51, -5), (96, 47, 56, 4), (119, 48, 39, -3),
            (143, 36, 42, 3), (164, 33, 30, 6), (185, 29, 23, -3),
            (204, 17, 21, 1), (220, 12, 10, 2))):
        for side, reach in ((1, right), (-1, left)):
            x = side*reach
            tip = y-reach//3+side*tilt
            _branch(p, [(0, y-3, 4-i//3), (x//3, y-10, 3-i//3),
                        (x*3//4, tip-1, 2), (x, tip+6, 0)])
            _branch(p, [(x//2, (y+tip)//2-5, 2), (x*2//3, tip+10, 1)])
            if i < 3:
                _cone(p, x-side*5, tip-6)
                _cone(p, x-side*10, tip-4)
            light = int(side < 0)-1+int(i > 4)
            _tuft(p, x*2//3, tip+7, reach//3+5, 11, NEEDLE, light-1, "pine")
            _needles(p, x+p.wind(i+side), tip+5, 10+i%3, 7, light)
            _needles(p, x*2//3, (tip+y)//2+6, 15-i//2, 10, light)
            _needles(p, x//3+p.wind(i), y+6, 14-i//2, 11, light)
        _needles(p, 2+tilt, y-3, 17-i, 10, -1+int(i > 3))
    _needles(p, 2, 225, 10, 11, 0)
    _needles(p, 2+p.wind(), 233, 6, 7, 1)
    for dx in (-4, -2, 0, 2, 4):
        _blade(p, 2+p.wind(), 235, dx, 9-abs(dx), 1, NEEDLE, 5-int(dx > 0))


def _pad(p, x, y, w, h, light):
    """Low, wind-pruned terraces of pine, flat in shade and tufted on top."""
    _tuft(p, x, y, w, h, NEEDLE, light-2, "pine")
    for i, (a, b, r) in enumerate(((.56, .22, .48), (-.58, .14, .47),
                                   (.15, .44, .42), (-.23, .69, .52))):
        sway = p.wind(i+x) if i != 2 else 0
        _needles(p, x+round(a*w)+sway, y+round(b*h), round(r*w),
                 round(.85*h), light-int(i == 0))


def _cloud(p):
    _stone(p, -4, 7, 25, 20, SLATE, True)
    _wood(p, WOOD,
          [(-13, 47, 7), (-34, 44, 5), (-51, 50, 4), (-66, 49, 2), (-73, 59, 1)],
          [(-51, 49, 3), (-54, 62, 2), (-48, 66, 0)],
          [(10, 77, 7), (-11, 87, 6), (-35, 85, 5), (-53, 97, 3), (-58, 111, 1)],
          [(-45, 91, 3), (-67, 98, 2), (-78, 110, 0)],
          [(-24, 85, 4), (-26, 102, 3), (-12, 115, 1)],
          [(15, 85, 7), (31, 77, 6), (52, 76, 5), (67, 86, 4), (84, 87, 2), (96, 98, 0)],
          [(44, 76, 4), (60, 69, 3), (70, 70, 2), (80, 80, 0)],
          [(54, 77, 3), (51, 95, 2), (58, 102, 0)],
          [(12, 118, 5), (27, 115, 4), (46, 124, 2), (67, 126, 0)],
          [(0, 18, 14), (2, 27, 13), (-15, 45, 12), (-17, 55, 11),
           (-8, 66, 10), (14, 77, 9), (22, 91, 8), (20, 101, 7),
           (6, 115, 7), (2, 124, 6), (7, 134, 5), (28, 149, 2)])
    _foot(p, 14)
    _stone(p, 18, 5, 11, 12, RIVER, True)
    _stone(p, 29, 4, 6, 6, SLATE)
    # Bleached exposed wood on the outside of the old lightning scar.
    p.poly(WOOD[4], (-5, 23), (-5, 29), (-20, 45), (-23, 55), (-19, 62),
           (-11, 67), (12, 77), (-13, 61), (-16, 53), (-15, 46), (-2, 31))
    p.line(WOOD[6], (-6, 32), (-19, 46), (-21, 55), (-17, 61), (-6, 68))
    p.line(WOOD[1], (1, 23), (0, 31), (-12, 47), (-13, 54), (-8, 62), (10, 74))
    _knot(p, 16, 89, 3, 4, WOOD)
    for x, y, w in ((-24, 50, 5), (-32, 89, 6), (44, 80, 7), (25, 105, 3)):
        _moss(p, x, y, w)
    for site in ((-64, 60, 28, 9, 0), (-43, 68, 17, 8, -1), (76, 78, 21, 7, -1),
                 (73, 99, 32, 11, 0), (47, 104, 21, 8, 0), (-68, 112, 34, 10, 0),
                 (-41, 121, 23, 10, 1), (-15, 109, 25, 10, 0), (52, 131, 29, 10, 0),
                 (26, 140, 29, 10, 0), (-12, 142, 31, 11, 0), (8, 154, 33, 11, 1)):
        _pad(p, *site)
    _branch(p, [(-57, 98, 2), (-67, 92, 1), (-82, 94, 0)])
    _needles(p, -80+p.wind(2), 97, 12, 5, 0)


def _tresses(p, *locks):
    """Long sprays start in an arch and curl back under their own weight."""
    for x, y, w, length, bend, sun in locks:
        for j in range(-w, w+1, 3):
            drop = length-p.rng.randrange(16)-round(.34*length*(j/w)**2)
            bow = bend+p.rng.randint(-3, 3)
            phase = p.rng.random()*pi
            wind = p.wind(x+j//6)
            shade = sun-int(j > 0)-p.rng.randrange(2)
            spine = []
            for i in range(drop):
                t = i/drop
                a = x+j+round(bow*sin(t*2.8)+t*(3*sin(t*6+phase)+wind*t))
                spine.append((a, y-i))
            if sun >= 3:
                p.line(WILLOW[shade-1], *spine[:drop*3//4], width=3)
            p.line(WILLOW[max(0, shade-1)], *spine)
            stride = 2 if sun == 4 else 3
            for i in range((j//3)%3, drop-2, stride):
                a, b = spine[i]
                side = 1 if (i//stride+j)%2 else -1
                v = max(1, shade+int(i < drop*.6)-int(i > drop*.85))
                p.line(WILLOW[v], (a, b), (a+side, b-1), (a+side, b-3))
                p.line(WILLOW[v+1], (a-1, b), (a+side-1, b-1))
                if (i+j)%5 == 0:
                    p.dots(WILLOW[v+2], (a, b-1), (a-1, b))


def _willow(p):
    _tresses(p, (-44, 118, 16, 74, -11, 1), (45, 109, 15, 82, 14, 1),
             (0, 127, 23, 55, 7, 1), (-63, 121, 13, 83, -8, 2))
    _wood(p, WOOD,
          [(0, 53, 9), (-20, 72, 7), (-44, 82, 5), (-55, 103, 4), (-72, 122, 1)],
          [(-36, 78, 5), (-59, 86, 3), (-71, 97, 2), (-79, 98, 0)],
          [(-20, 71, 6), (-21, 94, 4), (-36, 122, 1)],
          [(16, 81, 8), (46, 85, 6), (63, 105, 4), (77, 114, 1)],
          [(35, 83, 5), (40, 102, 4), (54, 126, 1)],
          [(0, 17, 13), (-7, 32, 12), (-6, 49, 11), (3, 65, 10), (19, 84, 9),
           (22, 100, 7), (14, 126, 5), (-3, 147, 1)])
    _foot(p, 13)
    _stone(p, -20, 5, 11, 8, RIVER, True)
    _stone(p, -30, 4, 5, 5, RIVER)
    _knot(p, -9, 44, 3, 6, WOOD)
    p.line(WOOD[1], (-3, 23), (-5, 39), (-3, 51), (6, 64), (18, 74), width=2)
    p.line(WOOD[4], (-5, 48), (2, 61), (17, 75))
    p.line(WOOD[5], (-10, 56), (-6, 61), (-4, 66))
    p.line(WOOD[2], (-9, 54), (-4, 62), (2, 67), (8, 76))
    p.line(WOOD[4], (-1, 26), (-1, 38), (3, 48))
    p.line(WOOD[1], (-23, 73), (-21, 81), (-23, 93))
    _moss(p, -13, 30, 3)
    _moss(p, 33, 87, 6)
    _crown(p, WILLOW, (3, 123, 59, 31, -2), (-53, 115, 33, 24, -1),
           (56, 110, 33, 23, -1), (38, 136, 37, 25, 0), (-30, 139, 41, 24, 0),
           (7, 150, 36, 30, 0), (-10, 165, 28, 20, 1))
    _tresses(p, (-77, 113, 11, 101, -14, 3), (77, 109, 12, 100, 14, 3),
             (-54, 132, 13, 105, -14, 4), (52, 130, 12, 100, 15, 3),
             (-37, 134, 10, 78, -10, 3), (37, 139, 11, 83, 10, 4),
             (-9, 145, 17, 57, -9, 3), (14, 144, 13, 71, 7, 3))
    _crown(p, WILLOW, (-75, 120, 18, 14, -1), (75, 116, 18, 16, -1),
           (-56, 132, 21, 17, 0), (57, 133, 23, 18, 0), (30, 147, 24, 23, 0),
           (-27, 147, 26, 21, 0), (-2, 152, 22, 16, 1))
    # Shorter sunlit locks lap over the breaks in the lower curtain.
    _tresses(p, (-65, 126, 6, 50, -13, 4), (65, 122, 7, 57, 12, 4),
             (-43, 149, 9, 56, -14, 4), (42, 146, 9, 62, 14, 4),
             (2, 145, 8, 61, -3, 4), (-18, 155, 8, 51, -13, 4),
             (23, 160, 6, 47, 12, 4))
    _crown(p, WILLOW, (-44, 152, 16, 12, 0), (40, 150, 18, 13, 0),
           (-19, 163, 18, 15, 1), (17, 163, 22, 14, 0), (1, 153, 16, 12, 0))


def _drift(p, palette, *piles):
    """Scatter a few fallen petals or leaves in shallow ellipses at the feet."""
    for x, y, w in piles:
        p.shadow(w, 3, y, x)
        for i in range(w//2):
            a = x+p.rng.randint(-w, w)
            b = y+p.rng.randint(-2, 3)
            p.line(palette[2], (a-1, b), (a+1, b))
            _fleck(p, a, b, palette[4+i%4], bool(i%2))


def _cherry(p):
    _crown(p, SAKURA, (52, 99, 38, 26, -2), (-39, 86, 40, 24, -1),
           (4, 119, 44, 31, -1), (-56, 115, 29, 21, -1), kind="bloom")
    _wood(p, BARK,
          [(-6, 36, 8), (-26, 50, 7), (-55, 54, 5), (-78, 71, 3), (-80, 94, 1)],
          [(-60, 58, 4), (-77, 56, 3), (-95, 61, 1)],
          [(-35, 51, 5), (-52, 68, 4), (-54, 87, 2), (-69, 114, 1)],
          [(-5, 46, 8), (-17, 69, 7), (-13, 88, 4), (-26, 115, 2)],
          [(16, 68, 7), (42, 64, 6), (61, 74, 4), (88, 74, 2), (96, 89, 0)],
          [(38, 64, 4), (53, 54, 3), (76, 52, 1), (85, 58, 0)],
          [(58, 71, 3), (70, 90, 2), (64, 113, 1)],
          [(17, 66, 7), (37, 85, 5), (40, 109, 4), (65, 126, 0)],
          [(0, 18, 13), (-7, 30, 12), (-9, 42, 11), (-1, 57, 10),
           (18, 70, 9), (21, 81, 8), (15, 105, 6), (22, 144, 2)])
    _foot(p, 13, BARK)
    # Short horizontal marks of polished cherry bark.
    for x, y in ((-8, 25), (-4, 29), (-13, 35), (-7, 37), (-15, 43), (-6, 46),
                 (-10, 50), (-4, 59), (2, 57), (13, 67), (16, 75), (21, 78)):
        p.line(BARK[1], (x-2, y), (x+3, y))
        p.line(BARK[5], (x-2, y+1), (x, y+1))
    _knot(p, -12, 40, 3, 4, BARK)
    _drift(p, SAKURA, (-35, 8, 15), (26, 6, 13), (51, 10, 7), (-12, 5, 7))
    _crown(p, SAKURA,
           (-77, 91, 28, 19, 0), (-32, 116, 38, 26, 0), (63, 115, 30, 23, -1),
           (40, 132, 35, 24, 0), (83, 91, 26, 18, -1), (22, 138, 29, 24, 0),
           (-62, 113, 27, 21, 0), (-5, 131, 27, 20, 0), (14, 149, 29, 21, 1),
           (50, 140, 22, 18, 0), (76, 116, 18, 15, 0), (54, 104, 23, 17, 0),
           (21, 110, 27, 23, -1), (-17, 105, 22, 21, 0), (-40, 127, 23, 15, 1),
           (-11, 127, 19, 14, 1), (-59, 90, 21, 18, 0), (-90, 83, 20, 15, 0),
           (-88, 64, 16, 12, 0), (-46, 78, 19, 16, -1), (-29, 90, 15, 15, 0),
           (7, 98, 20, 17, 0), (-4, 78, 13, 12, -1), (44, 92, 16, 14, -1),
           (81, 85, 18, 15, 0), (97, 77, 12, 10, -1), (72, 57, 19, 12, -1),
           (55, 60, 12, 11, 0), kind="bloom")
    # The pendant flower trusses hang below the outer branches.
    for x, y, dx, drop in ((-93, 67, -8, 22), (-77, 68, 5, 13), (-42, 75, -9, 17),
                           (-2, 77, 7, 15), (39, 88, -11, 18), (94, 78, 11, 20),
                           (80, 59, 5, 18), (69, 53, -3, 9)):
        tip = x+dx+p.wind(x)
        p.line(BARK[1], (x, y), (tip, y-drop//2), (tip, y-drop))
        _tuft(p, tip, y-drop//2, 7, 6, SAKURA, -1, "bloom")
        for j in range(drop//2, drop+1, 3):
            _flower(p, tip+p.rng.randint(-2, 2), y-j, SAKURA, 2 if j < drop-4 else 1)
    for x, y in ((-90, 32), (-82, 26), (-48, 47), (29, 55), (73, 33), (94, 23)):
        _fleck(p, x+p.wind(y), y, SAKURA[5], x < 0)
    for x, y in ((-88, 87), (-51, 101), (-32, 122), (-5, 94), (30, 140),
                 (1, 152), (48, 103), (79, 85), (70, 61)):
        for j in range(4):
            _flower(p, x+p.wind(y)+p.rng.randint(-6, 6), y+p.rng.randint(-4, 4),
                    SAKURA, 2 if j == 0 else 1)


def _autumn(p, palette, *sites):
    """A few foreground sprays show the actual cut of the autumn leaves."""
    maple = palette == SCARLET
    for x, y, w, h, sun in sites:
        x += p.wind(y) if w <= 18 else 0
        _tuft(p, x, y, w, h, palette, sun, "maple" if maple else "leaf")
        for i in range(w//3):
            dx = p.rng.randint(-w+2, w-2)
            dy = p.rng.randint(-h+2, h-2)
            if (dx/w)**2+(dy/h)**2 > .9:
                continue
            a, b = x+dx, y+dy
            tone = min(6, 4+sun+int(dy > 0)+int(dx < 0))
            if maple:
                p.line(palette[tone-1], (a-2, b+1), (a, b-1), (a+2, b+1))
                p.line(palette[tone], (a-2, b-1), (a+2, b-1))
                p.line(palette[tone], (a, b-2), (a, b+2))
                p.dots(palette[tone+1], (a-1, b), (a, b+1))
            else:
                p.poly(palette[tone], (a, b-1), (a-2, b+1), (a+2, b+1))
                p.dots(palette[tone+1], (a-2, b+1), (a-1, b+2), (a+1, b+2))
        # Turn up the outermost pointed sprays or fan leaves against the sky.
        side = 1 if x > 0 else -1
        for i in range(3):
            a = x+side*(w-3-i*2)
            b = y+round(h*(i+1)/5)
            tone = min(6, 4+sun+i)
            if maple:
                p.line(SCARLET[tone-1], (a, b-2), (a+side*6, b+1))
                p.line(SCARLET[tone], (a+side, b+2), (a+side*3, b), (a+side*4, b-3))
                _fleck(p, a+side*2, b+1, SCARLET[tone+1])
            else:
                p.line(GOLD[tone-2], (a, b-4), (a+side*2, b+2))
                p.poly(GOLD[tone], (a+side, b), (a, b+4), (a+side*5, b+3))
                p.dots(GOLD[tone+1], (a, b+4), (a+side, b+5), (a+side*3, b+4))


def _maple(p):
    _crown(p, SCARLET, (-52, 90, 34, 19, -2), (39, 99, 40, 22, -2),
           (-5, 121, 44, 24, -2), (65, 73, 26, 15, -2), kind="maple")
    _wood(p, BARK,
          [(7, 41, 8), (34, 53, 6), (49, 52, 5), (72, 62, 2), (88, 79, 1)],
          [(30, 51, 5), (45, 67, 4), (50, 89, 2)],
          [(7, 52, 8), (28, 76, 6), (32, 98, 5), (67, 122, 1)],
          [(-3, 69, 7), (-23, 57, 6), (-53, 61, 4), (-71, 72, 3), (-89, 72, 1)],
          [(-48, 61, 3), (-57, 80, 3), (-76, 100, 0)],
          [(-26, 58, 4), (-36, 71, 3), (-33, 93, 1)],
          [(-12, 87, 7), (-46, 103, 5), (-63, 121, 2)],
          [(0, 16, 12), (7, 37, 10), (7, 53, 9), (-9, 79, 8),
           (-12, 101, 7), (-28, 127, 4), (-24, 155, 1)])
    _foot(p, 12, BARK)
    _knot(p, 10, 46, 3, 5, BARK)
    p.line(BARK[1], (4, 24), (8, 38), (5, 56), (-7, 76), width=2)
    _drift(p, SCARLET, (-30, 7, 14), (-20, 5, 9), (32, 7, 13), (54, 9, 6))
    _autumn(p, SCARLET,
            (29, 114, 36, 22, -1), (-34, 127, 32, 21, 0), (-62, 114, 30, 17, -1),
            (57, 119, 27, 16, 0), (33, 132, 25, 16, 0), (6, 145, 31, 19, 0),
            (-28, 153, 30, 19, 1), (-49, 140, 23, 14, 0), (10, 127, 27, 16, 0),
            (-68, 117, 22, 13, 0), (-44, 118, 21, 14, 1), (-18, 132, 22, 14, 1),
            (69, 102, 24, 14, -1), (42, 100, 23, 13, 0), (70, 108, 16, 11, 0),
            (49, 87, 15, 10, -1), (-18, 105, 25, 16, -1), (10, 104, 19, 14, 0),
            (-29, 94, 16, 11, 0), (-4, 90, 19, 12, 0),
            (-73, 84, 25, 15, -1), (-87, 75, 15, 11, 0), (-45, 84, 21, 14, 0),
            (-66, 92, 17, 12, 0), (79, 73, 23, 13, -1), (59, 78, 18, 14, 0),
            (83, 78, 17, 11, 0), (64, 62, 13, 10, -1), (22, 72, 15, 12, -1))


def _ginkgo(p):
    # Upright, candle-like limbs show through between the golden fans.
    _crown(p, GOLD, (1, 111, 49, 38, -2), (-30, 134, 32, 26, -1),
           (25, 149, 32, 28, -1), (1, 164, 26, 26, -1))
    _wood(p, WOOD,
          [(2, 48, 7), (22, 64, 5), (29, 86, 4), (50, 109, 2), (53, 127, 0)],
          [(22, 64, 4), (43, 76, 3), (53, 95, 1)],
          [(3, 65, 6), (15, 92, 5), (16, 128, 2), (33, 155, 1)],
          [(-1, 55, 7), (-24, 71, 5), (-44, 98, 4), (-49, 128, 1)],
          [(-23, 71, 4), (-48, 83, 3), (-56, 95, 1)],
          [(-4, 76, 6), (-19, 90, 4), (-25, 123, 3), (-38, 149, 1)],
          [(0, 16, 12), (-1, 36, 10), (3, 60, 9), (-4, 89, 8), (-7, 129, 6),
           (4, 148, 4), (2, 179, 1)])
    _foot(p, 12)
    _knot(p, -3, 34, 3, 4, WOOD)
    p.line(WOOD[5], (-2, 22), (1, 39), (0, 53), (2, 67))
    _drift(p, GOLD, (-41, 9, 12), (-24, 6, 16), (23, 5, 13), (45, 8, 18), (10, 7, 10))
    _autumn(p, GOLD,
            (47, 120, 24, 22, -1), (-50, 117, 21, 23, -1), (-46, 140, 20, 21, 0),
            (16, 161, 27, 21, 0), (-17, 157, 24, 24, 0), (-1, 180, 20, 18, 1),
            (40, 147, 19, 19, -1), (24, 138, 25, 20, 0), (-15, 141, 25, 23, 0),
            (-33, 147, 17, 17, 1), (-4, 161, 18, 20, 1), (17, 156, 16, 14, 0),
            (-41, 118, 24, 21, 0), (56, 106, 19, 17, -1), (38, 110, 20, 17, 0),
            (22, 119, 16, 18, 0), (-12, 112, 22, 21, 0), (-1, 127, 19, 18, 1),
            (-58, 103, 17, 16, 0), (-38, 99, 15, 14, -1), (-48, 111, 14, 15, 0),
            (51, 91, 17, 15, -1), (60, 103, 12, 14, 0), (31, 88, 15, 16, -1),
            (-1, 89, 16, 15, -1), (8, 100, 14, 17, 0), (-21, 97, 12, 12, 0))


CELADON = _ramp("19383b 21504c 286754 42875c 69aa65 93c873 bce487 f2efaa")
HONEY = _ramp("483429 73472a 9b672f bc8e3c dcb350 e6cd6d f9e790 fff3b3")


def _spray(p, x, y, reach, rise, palette, sun, phase):
    """A jointed side branch, with small fans along an arching spine."""
    side = 1 if reach > 0 else -1
    bend = p.wind(phase)
    tip = x+reach+bend
    dip = p.rng.randint(-3, 10)
    elbow = x+round(reach*.42), y+rise+3
    end = y+rise-dip
    p.line(palette[0], (x, y), elbow, (tip, end), width=2)
    p.line(palette[3+sun], (x, y+1), elbow, (tip, end+1))
    for i in range(3):
        u = x+round(reach*(.42+i*.28))+bend
        v = round(elbow[1]+(end-elbow[1])*i/2)
        # The top spray stands up to catch the light, the longer outer
        # leaves hang over the darker undersides of the next branch.
        for j, (dx, dy) in enumerate(((3, -16), (10, -13), (16, -6), (15, 2), (6, 10))):
            a = dx+p.rng.randint(-3, 3)
            b = dy+p.rng.randint(-3, 3) + (4 if i == 0 else -dip//2)
            light = min(6, max(1, 2+sun+j//2+p.rng.randint(0, 1)))
            _blade(p, u, v, side*a+p.wind(phase+j+i), b, 1 if j in (0, 4) else 2,
                   palette, light, 3 if j < 3 else 1)
        if i == 1:
            _blade(p, u, v, -side*6, -14, 2, palette, 3+sun, 2)


def _culm(p, x, height, lean, radius, stalk, leaves, sun, phase):
    """Tapered bamboo. Each internode has a pale wax band and a dark lip."""
    def centre(y):
        t = y / height
        return x + round(lean * (.42*t + .58*t*t))

    p.shadow(radius*2+4, 3, 6, x)
    joints = []
    start = p.rng.randint(4, 9)
    while start < height:
        joints.append(start)
        end = min(height, start+p.rng.randint(18, 25))
        a, b = centre(start), centre(end)
        r = max(1, round(radius*(1-.74*(start/height)**2)))
        for i in range(-r, r+1):
            t = i/r
            tone = 1 if abs(i) == r else 5 if t < -.3 else 4 if t <= 0 else 3 if t < .65 else 2
            p.line(stalk[max(0, tone+min(0, sun))], (a+i, start), (b+i, end))
        p.line(stalk[6+min(0, sun)], (a-r+1, start+3), (b-r+1, end-2))
        p.line(stalk[0], (a-r-1, start+1), (a, start), (a+r+1, start+1), width=2)
        p.line(stalk[5+sun], (a-r-1, start+2), (a, start+1), (a+r+1, start+2))
        p.line(stalk[6+sun], (a-r, start+2), (a-1, start+2))
        if r >= 3:
            p.line(stalk[2], (a+r-1, start+2), (a+r-2, start+6))
            p.dots(stalk[6], (a-r+2, start+4), (a-r+2, start+5))
        start = end
    for i, h in enumerate(joints):
        if h < height*.32 or h > height-8:
            continue
        side = 1 if (phase+i)%2 else -1
        reach = p.rng.randint(14, 27) if h > height*.53 else p.rng.randint(9, 17)
        _spray(p, centre(h), h+1, side*reach, p.rng.randint(4, 13), leaves, sun, phase+i)
        if h > height*.55 and (i+phase)%3 != 0:
            _spray(p, centre(h), h+2, -side*p.rng.randint(11, 23), 8, leaves, sun-1, phase+i+1)
    for side in (-1, 1):
        _spray(p, centre(height), height-4, side*p.rng.randint(10, 19),
               p.rng.randint(3, 10), leaves, sun, phase+side)
    for i in range(-2, 3):
        _blade(p, centre(height), height, i*6+lean//3+p.wind(i+phase),
               p.rng.randint(14, 22)-abs(i)*5, 1+i%2, leaves, min(6, 5+sun-int(i > 0)), 2)


def _jade_bamboo(p):
    # A tall, cool, open clump with an exposed central shaft and two saplings.
    p.shadow(33, 6, 7)
    _culm(p, 6, 181, 28, 3, CELADON, NEEDLE, -1, 2)
    _culm(p, -10, 155, -24, 3, CELADON, JADE, 0, 1)
    _culm(p, 0, 228, -9, 5, CELADON, JADE, 1, 3)
    _stone(p, -18, 5, 10, 10, RIVER, True)
    _shoot(p, 17, 4, 26)
    _shoot(p, 26, 6, 14)
    _grass(p, -6, 2, 13, 10, JADE, 22)
    _grass(p, 19, 3, 9, 8, LEAF, 12)


def _gold_bamboo(p):
    # A broad, arching screen of golden stems with a darker back row.
    p.shadow(52, 7, 8)
    for phase, (x, height, lean, width, sun) in enumerate((
            (-19, 134, -42, 3, -1), (21, 143, 41, 3, -1), (1, 176, -22, 3, -1),
            (14, 151, 30, 4, 0), (-13, 162, -31, 4, 0), (6, 194, 13, 5, 1),
            (-3, 112, -5, 3, 0))):
        _culm(p, x, height, lean, width, HONEY, LEAF if sun < 0 else WILLOW, sun, phase)
    _stone(p, 24, 5, 15, 12, SLATE, True)
    _stone(p, 37, 3, 6, 7, SLATE)
    _shoot(p, -25, 5, 21)
    _shoot(p, -34, 7, 13)
    _grass(p, 1, 3, 19, 13, WILLOW, 35)
    _grass(p, -27, 4, 12, 8, LEAF, 14)


def build(emit):
    for key, name, size, block, recipe in (
        ("camphor", "Ancient camphor", (238, 202), (37, 16), _camphor),
        ("pine", "Towering mountain pine", (156, 248), (24, 13), _pine),
        ("cloud", "Crag-top cloud pine", (234, 180), (31, 15), _cloud),
        ("willow", "Cascading willow", (222, 194), (29, 14), _willow),
        ("cherry", "Giant flowering cherry", (238, 178), (28, 14), _cherry),
        ("maple", "Scarlet ridge maple", (222, 180), (26, 13), _maple),
        ("ginkgo", "Golden temple ginkgo", (166, 206), (26, 13), _ginkgo),
        ("bamboo_jade", "Giant jade bamboo", (164, 260), (30, 12), _jade_bamboo),
        ("bamboo_gold", "Golden bamboo screen", (220, 226), (48, 13), _gold_bamboo),
    ):
        seed = sum(i*ord(c) for i, c in enumerate("giant_"+key, 1))
        frames = []
        for frame in range(4):
            p = _Sprite(size, seed, frame)
            recipe(p)
            frames.append(p.finish(INK))
        emit("n_giant_"+key, name, "Giant trees", frames, layer="nature", fps=3, block=block)
