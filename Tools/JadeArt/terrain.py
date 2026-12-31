"""Small repeatable ground patterns. Frames at zero FPS are seeded variations."""
from random import Random
from PIL import Image, ImageDraw


def tile(base):
    im = Image.new("RGBA", (24, 24), "#" + base)
    return im, ImageDraw.Draw(im)


def scatter(d, r, colors, amount):
    for _ in range(amount):
        x, y = r.randrange(24), r.randrange(24)
        d.line((x, y, x + r.choice([0, 0, 1, 2]), y), "#" + r.choice(colors))


def furrows(d, variant):
    """Broken ridges of sunlit clay. Meet the next tile at the same depth."""
    r = Random(5813 + variant)
    for y in (1, 9, 17):
        x = 0
        while x < 24:
            end = min(23, x + r.randint(3, 8))
            top = y if x == 0 or end == 23 else y + r.choice([-1, 0, 0, 1])
            d.rectangle((x, top, end, top+1), r.choice(["#76432f", "#824933", "#854c30"]))
            d.line((x, top+2, end, top+2), "#ae6738")
            d.line((x, top+3, end, top+3), r.choice(["#bf7b43", "#b2713d", "#b77440"]))
            d.line((x, top+4, end-1, top+4), "#a9673a")
            d.point((x+1, top+1), "#66392c")
            x = end + 1
        for _ in range(6):
            x, k = r.randint(0, 22), y + r.randint(0, 5)
            d.line((x, k, x+r.choice([0, 1, 2]), k), r.choice(["#8c5032", "#995b34", "#a5673a"]))
            d.point((x, k-1), r.choice(["#c9874b", "#b37341", "#dc9b57"]))


def meadow(key, palette):
    # Each density has eight independent tile faces. Leave the outside of a
    # clump in the base tone: overlapping fields are shaded in world space.
    r = Random("meadow/" + key)
    base, cool, shade, under, sun, tip = ["#" + c for c in palette.split()]
    result = []
    for density in range(3):
        for variant in range(8):
            im, d = tile(base[1:])
            for _ in range(r.randint(2, 6)):
                x, y = r.randint(3, 20), r.randint(2, 21)
                tint = r.choice([cool, cool, sun])
                for _ in range(r.randint(2, 6)):
                    a, b = x + r.randint(-3, 3), y + r.randint(-2, 2)
                    d.line((a, b, a + r.randint(1, 4), b), tint)
            for _ in range(r.randint(3, 7)):
                x, y = r.randint(1, 22), r.randint(2, 22)
                d.line((x, y, x + 1, y), cool)
                d.point((x, y-1), sun)
            count = [0, 2, 5][density] + r.choice([0, 0, 1, 2])
            if variant in (2, 6):
                count //= 2
            for i in range(count):
                x, y = r.randint(3, 20), r.randint(6, 22)
                tall = density == 2 and i % 2 == 1
                d.line((x-2, y, x+3, y), cool)
                d.line((x-1, y, x+1, y), under if tall else shade)
                for direction in (-1, 0, 1):
                    h = r.randint(2, 4) if tall else r.randint(1, 2)
                    a = x + direction
                    d.line((a, y-1, a + direction, y-h), shade)
                    d.point((a+direction, y-h-1), tip if direction <= 0 else sun)
                if key == "bloom" and i % 2 == 0:
                    d.line((x-1, y-3, x+1, y-3), r.choice(["#ffefe2", "#fad793", "#f4b8b7"]))
                    d.point((x, y-4), "#fff1bd")
                if key == "clover":
                    for a, b in [(-2, -2), (0, -3), (1, -1)]:
                        d.line((x+a, y+b, x+a+1, y+b), shade)
                        d.point((x+a, y+b-1), sun)
            result.append(im)
    return result


def outcrop():
    """Paint-through, impassable rock for the manual Rock face tile. Keep
    the outer strata aligned between variants; vary fractures and moss."""
    result = []
    for variant in range(6):
        rng = Random(1205+variant)
        im, d = tile("483440")
        for y, height in [(2, 8), (10, 7), (17, 6)]:
            joints = [-1, rng.randint(5, 15), 24]
            for a, b in zip(joints, joints[1:]):
                tip = rng.randint(a+2, b-2)
                base = y+height
                rim = rng.choice(["#cf945c", "#bb8556", "#c08757"])
                d.polygon([(a, y+2), (tip, y), (b, y+1), (b-2, base-2),
                           (tip, base), (a, base-1)], "#72483f")
                d.polygon([(a, y+2), (tip, y), (b-1, y+1), (b-3, base-3),
                           (tip, base-2), (a, base-3)], "#965f42")
                d.polygon([(a, y+2), (tip, y), (b-2, y+1), (tip-1, y+3), (a, y+4)], rim)
                d.line((a+1, y+2, tip-1, y+1), "#e0ad72")
                d.line((b-1, y+2, b-3, base-2), "#56383a")
        d.rectangle((0, 0, 23, 1), "#a3ba68")
        for x in range(0, 24, 2):
            h = rng.choice([2, 3, 4, 5, 7])
            d.line((x, 2, x, h), "#3f6242", 2)
            d.line((x, 1, x, h-1), "#789f4a")
            d.point((x, 1), "#cee280")
        result.append(im)
    return result


def build(emit):
    r = Random(3284)

    def add(key, name, images, group="Terrain", fps=0):
        emit(key, name, group, images, layer="terrain", fps=fps)

    for key, name, colors in [
        ("grass", "Tea meadow", "a3ba68 96b060 7e9e53 698452 b1c46e d0d983"),
        ("moss", "Shaded moss", "71975d 648c58 507b54 3d6650 82a362 a5bb6d"),
        ("dry", "Golden grass", "c4bc72 b6ae65 9d995d 827951 d1c576 ebd788"),
        ("lawn", "Spring lawn", "a6c875 9bbc69 7dab5e 66965b b5d17b dbe68e"),
        ("clover", "River clover", "81aa69 75a061 608d58 4c7954 96b96a c3db80"),
        ("bloom", "Wildflower grass", "a7bd70 9bb16a 839f58 728b55 b7c875 d1dd89"),
        ("sage", "Silver sage", "96af83 8da77b 74966f 5e816a a4bc8b c6d699"),
    ]:
        add(key, name, meadow(key, colors))

    for key, name, colors in [
        ("dirt", "Packed earth", "c99961 b88956 a87b4e d3a970 e7bf7a"),
        ("path", "Ochre path", "e1ba7d d8ad71 be915f eec68a f9d896"),
        ("sand", "River sand", "ecd291 dfbf7d ceae6e f3db99 f9e7ab"),
        ("gravel", "Gravel", "b29d83 a08c76 837264 cab69a e9d4ad"),
        ("soil", "Rich soil", "996039 885532 75472e b07542 c08d4a"),
    ]:
        colors = colors.split()
        variants = []
        for i in range(12):
            im, d = tile(colors[0])
            scatter(d, r, [colors[1], colors[3]], 52 if key == "gravel" else 13)
            if key == "soil":
                furrows(d, i)
            else:
                for _ in range(6 if key == "gravel" else i % 4):
                    x, y = r.randint(2, 20), r.randint(3, 21)
                    d.line((x-1, y, x+2, y), "#" + colors[1])
                    d.line((x, y, x+1, y), "#" + colors[2])
                    d.line((x, y-1, x+1, y-1), "#" + colors[4])
                    d.point((x+3, y-2), "#" + colors[2])
            variants.append(im)
        add(key, name, variants)

    for key, name, colors in [
        ("water", "Jade river", "4297a3 489da7 3e909e 70bcb8 c4e8cd"),
        ("deep_water", "Indigo pool", "356b91 397296 32668a 5a9caa a9d7ce")
    ]:
        base, middle, shade, shine, glint = ["#" + c for c in colors.split()]
        frames = []
        for i in range(8):
            im, d = tile(base[1:])
            for x, y, phase in [(1, 3, 0), (13, 9, 5), (4, 16, 3), (17, 22, 2)]:
                j = (i + phase) % 8
                x += [0, 1, 2, 3, 4, 3, 2, 1][j]
                d.line((x-2, y, x+6, y), middle, 2)
                d.line((x-3, y+2, x+1, y+2), shade)
                if j < 5:
                    d.line((x, y, x + min(j, 4-j) + 1, y), shine)
                if j == 2:
                    d.point((x+4, y-1), glint)
            frames.append(im)
        add(key, name, frames, fps=4)

    for key, name, colors, dx, dy in [
        ("stone", "Slate road", "6d6968 908c83 a29b8a b3aa96 c2b9a0", 12, 8),
        ("brick", "Brick lane", "875d48 ae7656 bd8967 c48b68 dba974", 12, 6),
        ("flag", "Courtyard stone", "807971 b2aca0 b8ae9b bdb59f d4cdb5", 24, 12),
        ("tile", "Porcelain tile", "7e8780 d6c7aa d7ceb2 cec8b0 f1e6c7", 12, 12),
        ("jade_tile", "Jade tile", "405860 60827e 688d85 6b9389 89ad97", 12, 12),
        ("wood", "Honey pine", "825039 c18a56 c78a54 d3975b ebae6b", 24, 8),
        ("wood_dark", "Black walnut", "4e302b 865039 92573b 995d40 b97653", 24, 6),
        ("wood_pale", "Pale oak", "a47651 dfa96e dfb27a e8b778 f4cb8c", 24, 6),
        ("wood_red", "Rosewood", "692f2a 994634 a45339 b85e42 d87c52", 12, 6),
    ]:
        colors = ["#" + c for c in colors.split()]
        variants = []
        for _ in range(4):
            im, d = tile(colors[0][1:])
            for y in range(0, 24, dy):
                offset = 0 if "tile" in key else (y // dy % 2) * dx // 2
                for x in range(-offset, 24, dx):
                    fill = r.choice(colors[1:4])
                    d.rectangle((x, y, x+dx-2, y+dy-2), fill)
                    d.line((x+1, y, x+dx-3, y), colors[4])
                    d.line((x, y+1, x, y+dy-3), colors[4])
                    if key.startswith("wood"):
                        for _ in range(4):
                            k, j = r.randint(1, dx-4), r.randint(1, dy-2)
                            d.line((x+k, y+j, x+min(dx-2, k+r.randint(2, 7)), y+j), r.choice(colors[1:4]))
                        d.point((x+2, y+dy-3), colors[0])
                    elif "tile" in key:
                        d.polygon([(x+5, y+3), (x+7, y+5), (x+5, y+7), (x+3, y+5)], colors[4])
                    else:
                        d.point((x, y), colors[0])
                        d.point((x+dx-2, y+dy-2), colors[0])
            variants.append(im)
        add(key, name, variants, "Floors" if "tile" in key or key.startswith("wood") else "Terrain")

    for key, name in [
        ("cliff", "Rock face"), ("stairs", "Stone stairs"), ("wood_stairs", "Timber stairs"),
        ("wood_bridge", "Cedar bridge ↕"), ("stone_bridge", "Stone bridge ↕"),
        ("slope", "Earth slope"), ("stepping", "Stepping stones"),
    ]:
        im, d = tile("499eab" if key == "stepping" else "805841")
        if key == "cliff":
            add(key, name, outcrop())
            continue
        elif key == "stepping":
            for x, y, w in [(1, 1, 12), (9, 9, 13), (3, 17, 12)]:
                d.rounded_rectangle((x, y+1, x+w, y+7), 3, "#397b84")
                d.rounded_rectangle((x, y, x+w, y+6), 2, "#908778")
                d.rounded_rectangle((x, y, x+w, y+4), 2, "#b8ac95")
                d.line((x+2, y, x+w-2, y), "#d3c8ae")
        elif key == "slope":
            im, d = tile("c79258")
            scatter(d, r, ["dea664", "b9804e"], 25)
            for y in range(4, 24, 6):
                d.line((3, y, 10, y-1, 19, y), "#dfae6c")
        else:
            wood = "wood" in key
            colors = ["#6e4133", "#b67948", "#dc9c59", "#f3bb74"] if wood else ["#5d5b59", "#8e8276", "#b8ad99", "#ded1b2"]
            for y in range(0, 24, 6):
                d.rectangle((0, y, 23, y+5), colors[0])
                d.rectangle((0, y, 23, y+(4 if "bridge" in key else 3)), colors[2])
                d.line((0, y, 23, y), colors[3])
                d.line((r.randint(1, 8), y+2, r.randint(10, 16), y+2), colors[1])
            if "bridge" in key:
                for x in [0, 20]:
                    d.rectangle((x, 0, x+3, 23), colors[0])
                    d.rectangle((x, 0, x+2, 23), colors[1])
                    d.line((x, 0, x, 23), colors[3])
                    d.rectangle((x, 0, x+3, 3), colors[2], colors[0])
                add(key + "_h", name.replace("↕", "↔"), im.transpose(Image.Transpose.ROTATE_90))
        add(key, name, im)
