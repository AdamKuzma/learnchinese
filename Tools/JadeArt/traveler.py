"""The village traveler, drawn directly on the same pixel grid as Jade terrain.

Each character is one world pixel. Keep the shoe line fixed at row 39, with
the weight travelling between the boots rather than moving the whole sprite.
"""
from PIL import Image


INK = {
    # Ink, hair and saddle leather
    "x": "2b2130", "d": "3b262e", "b": "653c35", "m": "905439",
    "o": "bc7341", "l": "e6a45b", "h": "513035", "a": "814638",
    # Skin, cheek and eye
    "s": "c06a47", "p": "ef985c", "f": "ffc47f", "w": "ffe2a0",
    "c": "fa9367", "e": "291e2c", "k": "a66043",
    "W": "fff3d7", "G": "c9aaa0", "q": "d98252",
    # Scarf, jacket and indigo trousers
    "r": "902d34", "R": "d3432b", "t": "ff7642",
    "j": "a15531", "g": "dc802f", "y": "f5ae40", "Y": "ffda77",
    "n": "30304a", "u": "3b4767", "v": "53688a", "i": "7c93a4",
}
INK = {k: tuple(bytes.fromhex(rgb + "ff")) for k, rgb in INK.items()}


def stamp(im, x, y, pattern, mirror=False):
    for j, row in enumerate(pattern.split()):
        for i, key in enumerate(row):
            if key != ".":
                im.putpixel((x-i if mirror else x+i, y+j), INK[key])


# An uneven fringe, two tufts at the crown and a warm rim on the left.
HAIR = """
.......xx....x......
........xhhxxhx.....
..xxxxxhabahhhhxxx..
...xhbabhhhbhhhhdx..
..xhabhhhaahhbhhhxx.
.xhkbhhbahhhhdhddx..
xxahhhbhhhhdhhhdhhx.
.xhhhdhhdhhdhdddhxx.
"""

# Three rows for the eyes: lid, a single muted glint, then a chestnut
# lower iris. Keep the glints on the same side of both eyes.
FRONT = """
.xhhdhhddhhphdhddx..
xxhdhhdpdhpfwpdhdhx.
.xdhdppfdpffffppdxx.
..xdpfffpwwffffpdx..
.xsppheeffffeehppsx.
.xpfpWGeffffGeWfpsx.
.xspfwhmffffhmwfpsx.
..xspccfqffqfccpsx..
...xspfffbbfffpsx...
....xdppffffppdx....
......xdsppsdx......
"""

BACK = """
.xhhhhhhdhhddhhhddx.
xxhhdhdhhddhhhddhdx.
.xhdhdhhhdhdhddhdx..
..xhdhdhddhdhddhdx..
.xsddhdhddhddhdddsx.
.xpsddddhddddddsspx.
..xxsdddhdhddddsxx..
....xdddxdddxddx....
.....xxssddssxx.....
"""

PROFILE = """
......xx....x.....
.......xhhxxhx....
..xxxxhaaahhhxxx..
...xhabhhhbhhhdx..
.xxahhhaahhhbhhxx.
..xkbhbhhhhhdhhdx.
xxahhbhhhdhhhhhhdx
.xhdhhhdhhdhhddhx.
xhhdhhdhdddhhdhdx.
.xdhpdhdhddhhdddx.
..xpfpppddsppddhdx
..xffwfpdpffpsddx.
..xffeehpffspsddx.
.xwffGeWfpspsddx..
.xpffhmwffpddxdx..
..xffccffffssxx...
..xbkffffpssx.....
...xppppssdx......
....xxxxxx........
"""

COAT = """
..xmmggggmmx..
.xbmlyyyyombx.
xybmgyyyggmbgx
xyblgyyyggobjx
.xdmgyyyggmbx.
.xbmgyYjggmbx.
..xjyygjggjx..
..xgyyYjygjx..
..xjgygjgjbx..
..xbmmYobbdx..
..xjggjbjjbx..
..xxxxxxxxxx..
"""
SCARF = """
..xrrd.....drx..
.xtRRRrrrrrRRrx.
.xrRtRRRRRRRrrx.
..xrRRttRRrrrx..
...xrrRRRrrxx...
....xxrrrxx.....
......xxx.......
"""
PACK = """
.xxxxxxxxxx.
xolbllllblox
xombmooobomx
xmmbmmmmbmbx
xbdbddddbdbx
xomYbmmbYmbx
xmbdbbbbdmbx
xmbmooombbbx
.xbbmmmbbdx.
..xxxxxxxx..
"""
ROLL = """
..xxxxxxxxxxxxxx..
.xlolbllllllbolox.
xlmombomoooobolomx
xolmbbmmmmmmbmombx
.xbbbdbbbbbbdbbbx.
..xxxxxxxxxxxxxx..
"""
SLEEVE = """
.xmbx
.xYgx
xYygx
xygjx
xggjx
xjyjx
.xmbx
.xwpx
.xfpx
..xx.
"""


def legs(im, stride, back=False):
    stamp(im, 7, 27, """
        .xxxxxxxxxx.
        .xvvvvuuuux.
        .xuuunnnnux.
        .xvuunnnuux.
    """)
    for side in (-1, 1):
        step = side * stride * (-1 if back else 1)
        # The raised boot comes off the baseline; the supporting foot stays put.
        x = 7 if side == -1 else 18
        stamp(im, x, 30, """
            .xvvun
            .xvuux
            .xivux
            xuvnx.
            xvuxx.
            xombx.
        """, side == 1)
        shoe = """
            .xmmbx
            .xlomx
            xommbx
            xxxxxx
        """ if not back else """
            .xombx.
            .xmbbx.
            .xdddx.
            .xxxxx.
        """
        stamp(im, x+side, 36 + min(0, step*2), shoe, side == 1)


def standing(im, back, stride, bob):
    legs(im, stride, back)
    if not back:
        stamp(im, 4, 15+bob, ROLL)
    stamp(im, 6, 18+bob, COAT)
    for side in (-1, 1):
        stamp(im, 4 if side == -1 else 21, 20+bob-side*stride, SLEEVE, side == 1)
    if back:
        stamp(im, 7, 18+bob, PACK)
        stamp(im, 4, 15+bob, ROLL)
    else:
        stamp(im, 5, 16+bob, SCARF)
    stamp(im, 3, bob, HAIR)
    stamp(im, 3, 8+bob, BACK if back else FRONT)
    if back:
        stamp(im, 7, 16+bob, "xrrrRRRrrrx. .xrRRrrrrx.. ..xxxxxxx...")


def profile(im, stride, bob):
    if stride:
        stamp(im, 4, 29, """
            .....xnnnnnnnnnx...
            .....xuuunnnuuux...
            ....xuvvunnnuuunx..
            ...xuvvunxxxnuuunx.
            ...xvuunx...xnuuux.
            ..xuuunx.....xnbbbx
            ..xmbbx.......xmmox
            .xommbx......xombbx
            xllmmmx......xbbbxx
            xmbbbbx.......xxx..
            .xxxxx.............
        """)
        # Shade the far leg under the coat and swing the near arm against
        # the bright leg, so the side view reads as alternating footfalls.
        if stride == -1:
            stamp(im, 7, 30, "..xnnu .xnnn xnuu xuu")
            stamp(im, 4, 36, ".xbmbbx xommbbx xbbbbbx")
            stamp(im, 12, 29, "xuvvux .xuvvux ..xvivux ...xuvvux ....xuvvux")
            stamp(im, 17, 34, "xommbx .xllox xommbx")
        else:
            stamp(im, 7, 29, "....xvvvux ...xvvvux ..xvivux .xvuux xuuux")
    else:
        stamp(im, 8, 28, """
            .xvvvvunx
            .xuvvvunx
            ..xvvunx.
            ..xivunx.
            ..xvvunx.
            ..xvunx..
            ..xuuvx..
            ..xombx..
            ..xmmbx..
            .xlomox..
            xommbbx..
            xxxxxx...
        """)
    stamp(im, 8, 18+bob, """
        .xxxxxxxx
        xYygggmmbx
        xyyyggombx
        xYygjgbmbx
        xyggggbmbx
        xgyygjmbdx
        .xygjgmbdx
        .xggjjmbdx
        .xlmbbbbdx
        .xgygjjbbx
        .xxxxxxxx.
    """)
    stamp(im, 16, 15+bob, """
        ..xxxx.
        .xlolox
        xlombmx
        xomolbx
        xbmombx
        .xbbbx.
        .xlomx.
        .xombx.
        .xmYbx.
        .xombx.
        .xmbdx.
        ..xxx..
    """)
    stamp(im, 3, 16+bob, """
        ..xrrr....rrrx..
        .xtRRRrrrrRRRrx.
        .xrRtRRRRRrrrxx.
        ..xrRRRrrrxxx...
        .xrRrrxxx.......
        xrtRrx..........
        .xrrx...........
        ..xx............
    """)
    stamp(im, 2, bob, PROFILE)
    stamp(im, 11, 19+bob, "xombx xllox xombx xmbbx")
    stamp(im, 11+stride, 21+bob, ".xygx xYygx")
    stamp(im, 11+2*stride, 23+bob, "xygjx xggjx")
    stamp(im, 11+3*stride, 25+bob, "xgyjx xmbbx xwfpx .xpsx ..xx.")


def build(emit):
    for direction in ("down", "up", "side"):
        frames = []
        for stride, bob in [(1, 1), (0, 0), (-1, 1), (0, 0)]:
            im = Image.new("RGBA", (26, 40))
            if direction == "side":
                profile(im, stride, bob)
            else:
                standing(im, direction == "up", stride, bob)
            frames.append(im)
        emit("hero_" + direction, direction, "_internal", frames, fps=8)
