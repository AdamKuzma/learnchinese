"""Salvage, loose wood and the old cottage's trail marker."""
from PIL import Image, ImageDraw

INK, DARK, RED, OAK, CUT, LIT = "#362029", "#5c3531", "#874936", "#b77345", "#e5a55c", "#ffe098"


def build(emit, finishes):
    planks = []
    for i, clean in enumerate(finishes["wood"][1]):
        tile = clean.copy()
        brush = ImageDraw.Draw(tile)
        y = 8 if i % 2 == 0 else 1
        brush.polygon([(6,y), (19,y), (16,y+2), (21,y+3), (15,y+4),
                       (19,y+7), (4,y+7), (9,y+5), (3,y+4), (8,y+2)], DARK)
        brush.polygon([(9,y+1), (17,y+1), (14,y+3), (17,y+6), (7,y+6),
                       (11,y+4), (7,y+3)], INK)
        brush.line((4,y+8, 9,y+6, 7,y+5), LIT)
        brush.line((14,y+4, 21,y+3), CUT)
        brush.line((12,y+6, 14,y+10, 11,y+12, 12,y+14), DARK)
        planks.append(tile)
    emit("wood_broken", "Broken • Honey pine", "Damaged floors", planks, "terrain", fps=0)
    panels = []
    for clean in finishes["a_inside_ivory"][1]:
        panel = clean.copy()
        brush = ImageDraw.Draw(panel)
        brush.polygon([(3,22), (7,15), (11,18), (17,12), (20,20), (18,24),
                       (21,28), (12,31), (5,27)], "#bb8961")
        brush.polygon([(5,22), (8,17), (11,20), (17,15), (18,21), (16,25),
                       (19,27), (11,29), (6,26)], INK)
        brush.line((7,21, 17,21), RED, 2)
        brush.line((6,20, 17,20), OAK)
        brush.line((7,26, 12,26), OAK, 2)
        brush.line((17,15, 14,11, 16,8, 12,6), DARK)
        brush.line((7,25, 9,30, 6,32), DARK)
        panels.append(panel)
    emit("a_inside_ivory_broken", "Broken • Limewash and walnut", "Damaged walls",
         panels, "buildings", (24, 10), fps=0, join=True)

    def canvas(w, h):
        nonlocal image, d
        image = Image.new("RGBA", (w, h))
        d = ImageDraw.Draw(image)
        d.ellipse((1, h-6, w-2, h-1), (43, 22, 31, 78))

    def timber(x, y, u, v):
        d.rectangle((x, y, u, v), INK)
        d.rectangle((x+1, y+1, u-1, v-1), RED)
        d.line((x+1, v-2, x+1, y+1, u-1, y+1), CUT)
        d.line((x+2, v-1, u-1, v-1), DARK)

    def stick(x, y, u, v):
        d.line((x, y, u, v), INK, 5)
        d.line((x, y, u, v), OAK, 3)
        d.line((x, y-1, u, v-1), CUT)
        d.rectangle((u-1, v-1, u+1, v+1), INK)
        d.point((u, v), LIT)

    image = d = None
    canvas(24, 29)
    timber(4, 1, 8, 22)
    timber(16, 3, 20, 20)
    timber(4, 3, 19, 8)
    timber(2, 16, 6, 27)
    timber(16, 18, 20, 22)
    d.polygon([(4, 13), (19, 14), (22, 21), (1, 19)], INK)
    d.polygon([(5, 14), (18, 15), (20, 19), (3, 18)], OAK)
    d.line((4, 17, 20, 18), CUT)
    d.line((11, 14, 10, 16, 13, 17, 12, 19), DARK)
    stick(11, 27, 20, 25)
    emit("i_broken_chair", "Broken chair", "Broken furniture", image, "decor", (17, 10))

    canvas(42, 27)
    for x, y in [(5, 6), (31, 6), (3, 13), (33, 14)]:
        timber(x, y, x+5, y+11)
    timber(1, 10, 40, 17)
    d.polygon([(5, 1), (36, 1), (41, 13), (0, 13)], INK)
    for y in (2, 6, 10):
        x = 6 - y//2
        d.rectangle((x, y, 41-x, y+2), OAK)
        d.line((x, y, 41-x, y), CUT)
        d.line((x+4, y+1, x+10, y+1), RED)
    d.polygon([(20, 1), (25, 1), (20, 6), (26, 9), (19, 14), (18, 17),
               (14, 17), (15, 13), (21, 9), (16, 7)], INK)
    d.line((19, 1, 15, 7, 20, 9, 14, 13), LIT)
    d.line((23, 9, 29, 8, 32, 5), DARK)
    d.line((25, 22, 29, 20), CUT, 2)
    emit("i_broken_table", "Split pine table", "Broken furniture", image, "decor", (36, 18))

    canvas(36, 51)
    timber(4, 2, 31, 21)
    timber(2, 1, 6, 46)
    timber(29, 1, 33, 46)
    d.rectangle((6, 14, 29, 42), "#291e25")
    for y in (15, 20, 25, 30, 35):
        if y in (25, 30):
            timber(6, y, 12, y+4)
            timber(23, y, 29, y+4)
            d.polygon([(12, y), (17, y+2), (13, y+2), (15, y+4), (12, y+3)], CUT)
            d.polygon([(23, y), (19, y+4), (24, y+3)], OAK)
        else:
            timber(6, y, 29, y+4)
    d.rounded_rectangle((8, 11, 26, 18), 3, "#b79976", INK)
    d.line((10, 12, 24, 12), "#f4d9a9", 2)
    d.polygon([(5, 18), (28, 19), (27, 23), (15, 22), (10, 25), (5, 23)], "#436562")
    d.line((6, 19, 27, 20), "#8aab88")
    timber(2, 39, 33, 46)
    for x in (1, 29):
        timber(x, 36, x+5, 49)
    emit("i_broken_bed", "Bed with snapped slats", "Broken furniture", image, "decor", (32, 37))

    for i in range(2):
        canvas(24, 17)
        if i:
            stick(3, 5, 19, 13)
            d.line((8, 7, 7, 3, 5, 1), DARK, 2)
            d.point((6, 2), CUT)
        else:
            stick(3, 13, 20, 4)
            d.line((13, 8, 15, 3), DARK, 2)
            d.line((5, 13, 8, 11), LIT)
        emit("n_stick" if not i else "n_stick_fork", "Loose stick" if not i else "Forked stick",
             "Gathering", image, "ground")

    canvas(24, 31)
    timber(9, 4, 14, 29)
    timber(1, 2, 22, 19)
    d.rectangle((3, 4, 20, 16), DARK)
    d.rectangle((8, 9, 15, 14), CUT)
    d.rectangle((11, 11, 12, 14), DARK)
    d.line((5, 10, 11, 5, 18, 10), LIT, 2)
    emit("s_cottage_trail", "Cottage trail sign", "Gathering", image, "decor")
