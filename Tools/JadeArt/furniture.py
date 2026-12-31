"""Directional room sprites. Project depth at half scale, keep uprights vertical."""
from PIL import ImageOps

from interior import (Sprite, INK, TEAK, ELM, ROSE, GOLD, JADE, RED, BLUE, IVORY,
                      PLUM, CELADON, CHINA, IRON, LEAF, leg, plank, panel, grain,
                      cloth, cushion, diamond, flower, curtain, case, tea, table,
                      stack, board, produce, basin, tap, pot, flame, bowl, plate)


def quilt(s, x, y, w, h, pal, motif):
    cloth(s, x, y, w, h, pal)
    for j in range(y+4, y+h-3, 6):
        for i in range(x+4+(j//6 % 2)*4, x+w-3, 9):
            if motif == "bamboo":
                s.l(pal[1], i-2, j+2, i+2, j-2)
                s.l(pal[5], i, j, i, j-2, i-1, j-2)
                s.l(pal[4], i, j, i+2, j)
            elif motif == "cloud":
                s.l(pal[1], i-3, j, i-2, j-1, i+1, j-1, i+2, j, i+1, j+1, i, j+1)
                s.r(i-3, j+1, 3, 1, IVORY[5])
            elif motif == "lotus":
                diamond(s, i, j, 3, 2, pal[1], IVORY[4])
                s.p(i, j, GOLD[2])
            else:
                flower(s, i, j, IVORY, pal[0])
    s.r(x+2, y+h-5, w-5, 1, pal[4])
    s.r(x+2, y+h-4, w-5, 1, pal[1])


def sleeper(key, view):
    """Headboard, pillows, turned-down edge and near rail drawn in depth order."""
    motif = key.split("_")[-1]
    pal = {"jade": JADE, "red": RED, "blue": BLUE, "bed": RED,
           "lotus": PLUM, "cloud": BLUE, "bamboo": LEAF}[motif]
    canopy = key == "canopy_bed"
    wide = "double" in key or canopy
    wood = ROSE if canopy or motif == "lotus" else ELM if motif == "bamboo" else TEAK
    side = view == "right"
    w = 68 if side else 50 if wide else 32
    d = (26 if wide else 17) if side else 36
    s = Sprite(w, d+16)
    for x in (1, w-5):
        leg(s, x, d+2, 13, wood)
    panel(s, 1, d+6, w-2, 6, wood)
    cloth(s, 1, 9, w-2, d, IVORY)
    if side:
        panel(s, 0, 0, 7, d+12, wood)
        for j in range(3, d+12, 6):
            s.r(1, j, 4, 1, wood[5])
        for j in ([8, 20] if wide else [10]):
            cloth(s, 6, j, 16, 12, IVORY)
            s.r(9, j+2, 1, 7, IVORY[4])
        quilt(s, 20, 8, 48, d+2, pal, motif)
        cloth(s, 19, 8, 8, d+2, pal)
        s.r(22, 9, 1, d-1, IVORY[5])
        s.r(61, 10, 1, d-4, IVORY[4])
        cushion(s, 11, d, pal)
    else:
        back = view == "back"
        for x in ([3, 25] if wide else [5]):
            cloth(s, x, 33 if back else 9, 22, 12, IVORY)
            s.r(x+3, 11 if not back else 35, 13, 1, IVORY[5])
        quilt(s, 0, 8 if back else 19, w, 26, pal, motif)
        cloth(s, 1, 29 if back else 18, w-2, 7, pal)
        s.r(3, 32 if back else 21, w-6, 1, IVORY[4])
        y = 38 if back else 0
        panel(s, 0, y, w, 12, wood)
        for x in (1, w-5):
            leg(s, x, y, 13, wood)
            s.r(x, y+1, 4, 2, GOLD[2])
        for x in range(9, w-5, 7):
            if motif == "bamboo":
                s.r(x, y+2, 2, 8, ELM[1])
            else:
                diamond(s, x, y+6, 3, 2, wood[0], wood[5])
    if not canopy:
        return s
    surround = Sprite(w+8, d+32)
    surround.paste(s, 4, 16)
    for x in (3, w+1):
        leg(surround, x, 1, d+29, ROSE)
    surround.paste(curtain(w+8, d+24, RED), 0, 0)
    plank(surround, 0, 0, w+8, 5, ROSE)
    for x in range(7, w, 7):
        surround.r(x, 7, 1, 4, GOLD[0])
        surround.r(x-1, 11, 3, 2, GOLD[2])
    return surround


def seat(key, side):
    pal = {"jade": JADE, "red": RED, "linen": IVORY}[key.split("_")[-1]]
    single = key.startswith("armchair")
    w = 30 if side or single else 54
    d = 27 if side and not single else 16
    s = Sprite(w, d+20)
    for x in (2, w-6):
        leg(s, x, d+10, 9)
    panel(s, 1, d+9, w-2, 7)
    if side:
        cloth(s, 3, 9, w-3, d+4, pal)
        for y in range(10, d+6, 9):
            cloth(s, 6, y, 24, 11, pal)
        cloth(s, 2, 1, 28, 10, pal)
        cloth(s, 0, 0, 9, d+14, pal)
        cushion(s, 7, 7, RED if pal == JADE else JADE)
        cloth(s, 5, d, w-5, 14, pal)
        s.r(7, d+5, w-10, 1, pal[4])
    else:
        cloth(s, 0, 0, w, 30, pal)
        for x in range(5, w-3, 8):
            s.r(x, 4, 1, 22, pal[2])
            s.p(x+1, 7, pal[5])
        panel(s, 1, 24, w-2, 7)
    return s


def desk(key, side):
    w, d, rise, wood = {
        "coffee_table": (42, 11, 11, ELM), "dining_table": (56, 15, 17, TEAK),
        "bench": (38, 7, 11, ELM), "tea_table": (44, 12, 12, ROSE),
        "writing_desk": (50, 11, 19, TEAK)
    }[key]
    if side:
        w, d = 2*d+2, w//2
    top = 9 if key in ("writing_desk", "tea_table") else 0
    s = Sprite(w, top+d+rise)
    s.paste(table(w, d+rise, d, wood), 0, top)
    if key == "writing_desk":
        panel(s, 3, top+d+2, w-6, 11, wood)
        stack(s, 3, 13, 3)
        s.cut(w-16, top+d-6, 12, 7, IVORY[5], IVORY[1])
        s.l(INK, w-14, top+d-1, w-6, top+d-5)
        s.cut(w-9, 4, 7, 9, JADE[2], INK)
        s.r(w-7, 0, 1, 7, TEAK[1])
    elif key == "tea_table":
        tea(s, w//2-12, d//2-1)
    else:
        # Opposite grain and corner pegs on a symmetrical top.
        grain(s, 2, 2, w-4, d-3, wood, 3)
        for x in (3, w-4):
            s.p(x, d-2, wood[0])
    return s


def cabinet(key, side, width, height):
    wood = {"wardrobe": ROSE, "bath_cabinet": CELADON, "vanity": ROSE}.get(key, TEAK)
    d = width//2 if side else 6
    w = (22 if key == "wardrobe" else 18) if side else width
    h = height+d-6
    if key in ("tv_stand", "vanity"):
        h = 27+d-6
    s = case(w, h, d, wood)
    panel(s, 3, d+3, w-6, h-d-10, wood)
    if side:
        s.r(w-4, d+3, 2, h-d-9, wood[1])
        for y in range(d+5, h-7, 12):
            s.r(w-4, y, 2, 3, GOLD[1])
        if key in ("tea_cabinet", "bookcase"):
            s.r(w-5, 3, 2, d-3, wood[1])
            for y in (d+14, d+28, d+41):
                s.r(3, y, w-7, 2, wood[1])
                s.p(4, y, GOLD[2])
    else:
        for x in range(9, w-5, 7):
            s.r(x, d+5, 1, h-d-14, wood[2])
        for y in range(d+6, h-8, 16):
            panel(s, 2, y, w-4, 4, wood)
    return s


def fixture(key, side, width):
    stove = key in ("stove", "wok_stove")
    wood = IRON if stove else CELADON if key == "washbasin" else ELM
    w, d = (24, width//2) if side else (width, 9)
    s = Sprite(w, d+27)
    s.paste(case(w, d+19, d, wood), 0, 8)
    panel(s, 3, d+11, w-6, 9, wood)
    if side:
        s.r(w-3, d+9, 2, 12, wood[1])
    if stove:
        for j in range(3):
            s.r(5, d+13+j*2, w-10, 1, IRON[1])
        for x, y in ([(7, 9), (7, 14)] if side else [(2, 9), (13, 9)]):
            s.o(x, y, 9, 5, IRON[0], IRON[5])
        if key == "wok_stove":
            pot(s, 1, 1, "wok")
    elif key in ("sink", "washbasin"):
        basin(s, 2, 8, w-4, d)
        tap(s, 1 if side else 9, 5 if side else 10)
    elif key == "counter_prep":
        s.paste(board(), 1 if side else 24, 6)
        s.paste(produce("greens"), 1, 15 if side else 1)
    else:
        s.image = s.image.crop((0, 8, w, d+27))
    return s


def appliance(key, side):
    if key == "fridge":
        s = Sprite(24, 45)
        cloth(s, 0, 0, 24, 44, CELADON)
        panel(s, 1, 1, 22, 8, CELADON)
        if side:
            s.r(20, 4, 2, 37, CELADON[1])
            for y in (12, 26):
                s.r(21, y, 3, 7, IRON[1])
        else:
            s.r(3, 11, 18, 26, IRON[1], INK)
            for y in range(13, 36, 3):
                s.r(4, y, 16, 1, IRON[3])
            s.r(9, 38, 5, 4, IRON[1])
        return s
    if key == "toilet":
        s = Sprite(26 if side else 20, 30)
        cloth(s, 4, 14, 14, 15, CHINA)
        s.o(4 if side else 0, 9 if side else 1, 21 if side else 20, 12, CHINA[3], INK)
        s.o(6 if side else 2, 10 if side else 2, 17, 7, CHINA[5], CHINA[1])
        cloth(s, 0, 0 if side else 6, 9 if side else 20, 18, CHINA)
        s.r(2, 3 if side else 9, 4, 1, IRON[2])
        return s
    if key == "shower":
        s = Sprite(32, 52)
        basin(s, 0, 36, 32, 15)
        cloth(s, 1, 2, 30, 42, CHINA)
        if side:
            s.r(5, 4, 23, 38, BLUE[2], IRON[1])
            s.l(CHINA[4], 7, 17, 18, 6)
            s.l(CHINA[3], 12, 17, 22, 7)
            s.r(25, 19, 3, 11, IRON[3], INK)
        else:
            for y in range(9, 42, 8):
                s.r(3, y, 25, 1, CHINA[2])
            s.r(13, 6, 4, 36, IRON[3], INK)
        return s
    w, d = (31, 24) if side else (48, 14)
    s = Sprite(w, d+17)
    for x in (5, w-9):
        leg(s, x, d+7, 10)
    cloth(s, 2, 9, w-4, d+5, CHINA)
    basin(s, 0, 4, w, d)
    s.cut(4, 8, w-8, d-7, JADE[3], JADE[1])
    for x in range(6, w-8, 6):
        s.r(x, 9+x%5, 4, 1, CHINA[5])
    tap(s, 3 if side else w-11, d-3)
    cloth(s, w-12 if side else 4, 1, 10, 9, PLUM)
    return s


def upright(key, side):
    if key == "tv":
        w = 10 if side else 36
        s = Sprite(w, 25)
        s.r(w//2-2, 16, 4, 7, IRON[2])
        s.r(0, 22, w, 3, IRON[1], INK)
        s.cut(2, 0, w-4, 21, IRON[2], INK)
        if side:
            s.r(6, 2, 1, 16, BLUE[4])
        else:
            for y in range(4, 16, 2):
                s.r(6, y, 24, 1, IRON[0])
        return s
    if key == "screen":
        s = Sprite(14 if side else 56, 64 if side else 43)
        for j in range(3):
            x, y = (j % 2 * 4, j*12) if side else (18*j, 3 if j != 1 else 0)
            w = 10 if side else 20
            leg(s, x+2, y+29, 10, ROSE)
            panel(s, x, y, w, 36, ROSE)
            if not side:
                s.r(x+3, y+3, 14, 27, IVORY[3], GOLD[1])
                for dy in range(6, 30, 5):
                    s.r(x+3, y+dy, 14, 1, IVORY[2])
            else:
                s.r(x+1, y+4, 2, 5, GOLD[1])
        return s
    w = 12 if side else 24
    s = Sprite(w, 42)
    for x in (0, w-4):
        leg(s, x, 21, 21)
    s.o(1, 0, w-2, 36, TEAK[1], INK)
    s.o(3, 2, w-6, 32, TEAK[2], TEAK[4])
    s.r(w//2-1, 5, 2, 26, TEAK[0])
    s.r(w-3, 14, 2, 5, GOLD[1])
    return s


def view_for(key, front, side, frame):
    w, h = front.size
    if "bed" in key:
        return sleeper(key, "right" if side else "back").image
    if key.startswith(("sofa_", "armchair_")):
        return seat(key, side).image
    if key in ("bench", "tea_table", "dining_table", "coffee_table", "writing_desk"):
        return desk(key, side).image
    if key in ("round_table", "stool", "tea_service", "dumpling_table"):
        # Circular tops retain their outline. Move settings, not the legs.
        if key in ("round_table", "stool"):
            return front.copy()
        from interior import dining
        s = dining("bare")
        if key == "tea_service":
            s.o(13, 4, 28, 16, JADE[1], IVORY[4])
            tea(s, 8 if side else 14, 3)
            bowl(s, 32 if side else 4, 6, "empty")
        else:
            plate(s, 25, 13, "dumplings")
            for x, y in ([(14, 1), (28, 10)] if side else [(7, 8), (37, 2)]):
                bowl(s, x, y, "rice")
        return s.image
    if key in ("screen", "tv", "mirror"):
        return upright(key, side).image
    if key in ("tv_stand", "vanity"):
        body = cabinet(key, side, w, h)
        top = upright("tv" if key == "tv_stand" else "mirror", side)
        s = Sprite(body.image.width, body.image.height+21)
        s.paste(body, 0, 21)
        s.paste(top, (s.image.width-top.image.width)//2, 0)
        return s.image
    if key in ("bookcase", "tea_cabinet", "wardrobe", "sideboard", "dresser", "nightstand", "bath_cabinet"):
        return cabinet(key, side, w, h).image
    if key.startswith("counter") or key in ("sink", "stove", "wok_stove", "washbasin"):
        return fixture(key, side, w).image
    if key in ("toilet", "fridge", "tub", "shower"):
        return appliance(key, side).image
    if key == "fireplace":
        w, d = (24, 22) if side else (50, 6)
        s = Sprite(w, d+33)
        s.r(1, d, w-2, 31, TEAK[0], INK)
        for y in range(d+3, d+27, 5):
            for x in range(2, w-2, 8):
                s.r(x, y, min(7, w-2-x), 4, ROSE[2+(x+y)%2])
        plank(s, 0, 0, w, d, ROSE)
        if side:
            s.r(w-8, d+6, 8, 22, IRON[0], INK)
            flame(s, w-5, d+25, 10+frame, frame)
        s.r(0, d+26, w, 5, IRON[2], INK)
        return s.image
    raise ValueError("Missing furniture profile: "+key)


def build(emit, catalog, sprites):
    for key, name in [("bed_bamboo", "Bamboo garden bed"), ("double_bed_lotus", "Lotus brocade double bed"),
                      ("bed_cloud", "Cloud embroidery bed")]:
        emit("i_"+key, name, "Bedroom", sleeper(key, "front").image,
             layer="furniture", block=(48 if "double" in key else 30, 36))
    chair = ["i_chair_"+d for d in ("front", "right", "back", "left")]
    for key in chair:
        catalog[key]["views"] = chair
    images = {location: image for image, location in sprites}
    for key, entry in list(catalog.items()):
        if key in chair or key == "i_bamboo":
            continue
        if entry["layer"] != "furniture" and key not in ("i_tv", "i_fireplace"):
            continue
        originals = [images[(x, y)] for x, y, _, _ in entry["frames"]]
        views = [key] + [key+"__"+d for d in ("right", "back", "left")]
        entry["views"] = views
        right = [view_for(key[2:], f, True, i) for i, f in enumerate(originals)]
        back = [view_for(key[2:], f, False, i) for i, f in enumerate(originals)]
        for variant, frames in zip(views[1:], (right, back, [ImageOps.mirror(f) for f in right])):
            block = entry["block"]
            if frames is not back and block != (0, 0) and key not in (
                    "i_stool", "i_round_table", "i_tea_service", "i_dumpling_table"):
                block = (frames[0].width-2, min(frames[0].height, max(7, block[0]//2)))
            emit(variant, entry["name"], entry["category"], frames, layer=entry["layer"],
                 block=block, fps=entry["fps"])
            catalog[variant]["views"] = views
            if "light" in entry:
                catalog[variant]["light"] = entry["light"]
