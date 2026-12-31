"""One 24px planting site, from a freshly covered seed to a ripe vegetable."""
from nature import (_Sprite, _blade, _fleck, _rosette, INK, WOOD, JADE, LIME,
                    MOSS, LEAF, WILLOW, SCARLET, GOLD, CREAM, IRIS)


def leek(p, stage):
    # Fan out from a single shoot into a clump with blanched stems.
    for i, x in enumerate([[0], [0], [-2, 2], [-4, 2, 0], [-5, 5, -2, 1]][stage]):
        h = 3 + 3*stage + (i % 3) - abs(x)//2
        y = 6 - i//2
        p.line(JADE[3], (x, y), (x, y+stage), width=2)
        p.line(CREAM[7] if stage > 2 else JADE[6], (x, y), (x, y+stage))
        for side in (-1, 1):
            _blade(p, x, y+stage-1, side*(2+i%2)+x//3, h-stage+(i+side)%3,
                   1, JADE, 5 if side < 0 else 3, 1)
        if stage > 2:
            p.line(JADE[6], (x, y+stage), (x+1, y+h-2))


def cabbage(p, stage):
    if stage == 1:
        _blade(p, 0, 6, -4, 4, 2, LIME, 5)
        _blade(p, 0, 6, 3, 3, 1, LIME, 4)
        return
    _rosette(p, 0, 7, 2*stage+1, stage*3, LEAF, stage-1)
    if stage == 2:
        _blade(p, 0, 6, -1, 7, 2, LIME, 5)
        return
    r = stage+1
    p.oval(LIME[2], 0, 6+r, r, r+1)
    p.oval(LIME[5], -1, 7+r, r-1, r)
    for sign in (-1, 1):
        for j in (0, 1):
            x = sign*(r+2-j*2)
            y = 9+r-j*2
            _blade(p, 0, 5, x, y-6, 2, LIME, 3+j, 1)
            p.line(LIME[6], (0, 5), (x//2, 8), (x, y-1))
        p.line(CREAM[7], (0, 5), (sign*2, 9), (sign*3, 10))
    _fleck(p, -2, 6+2*r, LIME[7])
    if stage == 4:
        p.line(CREAM[7], (0, 5), (-1, 11), (-3, 14), (-3, 16))
        p.dots(LIME[7], (1, 16), (-4, 13), (3, 13))


def carrot(p, stage):
    y = 5 + max(0, stage-2)*2
    if stage >= 3:
        r = 2*stage-4
        p.oval(SCARLET[2], 0, y-1, r, r-1)
        p.oval(SCARLET[5], -1, y, r-1, r-2)
        p.line(SCARLET[7], (-r+1, y), (-r+2, y+1), (0, y+1))
        p.dots(SCARLET[3], (1, y-1), (2, y-1))
    for i, dx in enumerate((-1, 1, 0, -2, 2, -1, 1)[:2*stage]):
        x = dx*(2+stage//2)+i%2
        h = 3+stage*2-abs(dx)-i%2
        p.line(LEAF[2], (0, y), (x, y+h))
        for j in range(h, 1, -3):
            a, b = round(x*j/h), y+j
            p.line(WILLOW[5-i%2], (a-1, b+1), (a, b-1), (a+1, b))
            p.dots(WILLOW[7], (a-1, b+1))


def potato(p, stage):
    for i, dx in enumerate([0, -4, 4, -6, 6][:stage+1]):
        x, y = dx, 8+stage*2-i
        p.line(MOSS[2], (0, 6), (x, y), width=2)
        for side in (-1, 1):
            u, v = x+side*2, y+side
            p.oval(MOSS[2], u, v, 2, 2)
            p.oval(MOSS[5-i%2], u, v+1, 2, 1)
            p.dots(MOSS[7], (u-1, v+2))
    if stage >= 3:
        for x, y in [(-3, 11), (3, 14), (-1, 17)][:stage-1]:
            p.dots(IRIS[6], (x-1, y), (x, y-1), (x+1, y), (x, y+1))
            p.dots(GOLD[6], (x, y))
    if stage == 4:
        for x, y in ((-4, 6), (4, 7), (0, 5)):
            p.oval(WOOD[2], x, y, 3, 2)
            p.oval(WOOD[6], x, y+1, 3, 1)
            p.dots(CREAM[6], (x-1, y+2), (x, y+2))
            p.dots(WOOD[3], (x+1, y+1))


def build(emit):
    for draw, tint in ((leek, JADE), (cabbage, LIME), (carrot, SCARLET), (potato, WOOD)):
        for stage, label in enumerate(("Sown", "Sprout", "Young", "Growing", "Ripe")):
            p = _Sprite((24, 24), stage, 0)
            p.shadow(7+stage, 3, 5)
            p.oval(WOOD[1], 0, 5, 6, 2)
            p.oval(WOOD[3], -1, 6, 5, 1)
            if stage == 0:
                # A small colour-coded marker distinguishes bare soil from a seed.
                p.line(WOOD[5], (4, 6), (5, 12))
                p.rect(tint[3], 3, 10, 7, 13)
                p.rect(tint[6], 3, 12, 6, 13)
                p.dots(CREAM[6], (-4, 6), (-1, 7), (1, 5))
            else:
                draw(p, stage)
            p.dots(WOOD[5], (-5, 5), (-3, 4), (3, 4))
            emit(f"n_farm_{draw.__name__}_{stage}", f"{draw.__name__.title()} · {stage+1} {label}",
                 "Crops", p.finish(INK), fps=0)
