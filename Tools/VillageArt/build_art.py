#!/usr/bin/env python3
"""Turns the raw generated art in ./raw into the game-ready PNGs the Village
mini-game loads from LearnChinese/Game/Art.

    python3 -m venv .venv && .venv/bin/pip install numpy pillow
    .venv/bin/python Tools/VillageArt/build_art.py

Scenes are downsampled 2x and palette-reduced so they read as chunky pixel
art. Characters and props are drawn on a flat magenta backdrop; they are keyed
out, sliced into cells, and exported at twice the scene's pixel density so
faces stay readable (the game draws them at half size).
"""

import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent
RAW = ROOT / "raw"
OUT = ROOT.parent.parent / "LearnChinese" / "Game" / "Art"
MAPS = ROOT.parent.parent / "LearnChinese" / "Game" / "Maps"

# Texture pixels per world unit for sprites. Scenes are 1 px per unit.
SPRITE_DENSITY = 2
# World-unit height of the tallest adult in the NPC lineup.
ADULT_HEIGHT = 42

SCENES = [
    "village", "garden", "office", "shop",
    "apartment_a", "apartment_b",
    # The same flats after the player furnishes and moves in.
    "apartment_a_home", "apartment_b_home",
]

# The furnished edit of apartment A lost its wall air conditioner and
# calendar, which the story needs, so that strip of wall is copied back from
# the original: (scene, source scene, x, y, w, h, dx, dy) in raw pixels, where
# (dx, dy) is how far the edit drifted from the original.
PATCHES = [
    ("apartment_a_home", "apartment_a", 416, 44, 262, 104, -2, -1),
]

NPC_IDS = ["wang", "lin", "li", "zhang", "chen", "liu", "grandpa", "kid"]
PROP_IDS = ["sofa", "wardrobe", "desk", "curtains", "boxes", "dust"]

# Generated signs come out as gibberish glyphs, so real words are painted over
# them: (scene, x, y, w, h, text, plaque colour, ink colour) in scene pixels.
SIGNS = [
    ("village", 208, 68, 46, 15, "租房", (150, 96, 52), (58, 30, 22)),
    ("shop", 356, 63, 45, 31, "家具", (196, 160, 108), (70, 40, 28)),
]

CJK_FONTS = [
    "/System/Library/Fonts/STHeiti Medium.ttc",
    "/System/Library/Fonts/PingFang.ttc",
    "/System/Library/Fonts/Hiragino Sans GB.ttc",
]


# ---------------------------------------------------------------- scenes

def build_scene(name):
    image = Image.open(RAW / f"{name}.jpg").convert("RGB")
    for scene, source, x, y, w, h, dx, dy in PATCHES:
        if scene == name:
            original = Image.open(RAW / f"{source}.jpg").convert("RGB")
            image.paste(original.crop((x, y, x + w, y + h)), (x + dx, y + dy))
    width, height = image.size[0] // 2, image.size[1] // 2
    small = image.resize((width, height), Image.BOX)
    for scene, x, y, w, h, text, plaque, ink in SIGNS:
        if scene == name:
            paint_sign(small, (x, y, w, h), text, plaque, ink)
    small = small.quantize(colors=192, method=Image.MEDIANCUT, dither=Image.NONE)
    small.save(OUT / f"vg_scene_{name}.png", optimize=True)
    return width, height


def paint_sign(image, rect, text, plaque, ink):
    x, y, w, h = rect
    draw = ImageDraw.Draw(image)
    frame = tuple(int(c * 0.62) for c in plaque)
    draw.rectangle((x, y, x + w - 1, y + h - 1), fill=plaque, outline=frame)
    font = load_cjk_font(min(h - 2, (w - 2) // len(text)))
    # Render 1-bit so the glyphs stay on the pixel grid.
    mask = Image.new("1", (w, h), 0)
    mask_draw = ImageDraw.Draw(mask)
    box = mask_draw.textbbox((0, 0), text, font=font)
    tx = (w - (box[2] - box[0])) // 2 - box[0]
    ty = (h - (box[3] - box[1])) // 2 - box[1]
    mask_draw.text((tx, ty), text, font=font, fill=1)
    image.paste(Image.new("RGB", (w, h), ink), (x, y), mask)


def load_cjk_font(size):
    for path in CJK_FONTS:
        if Path(path).exists():
            return ImageFont.truetype(path, size)
    raise SystemExit("No CJK font found for sign painting.")


# ---------------------------------------------------------------- sprites

def load_rgb(name):
    return np.asarray(Image.open(RAW / name).convert("RGB")).astype(np.int32)


def foreground_mask(rgb):
    """True where a pixel belongs to a sprite rather than the magenta backdrop."""
    border = np.concatenate([
        rgb[:12].reshape(-1, 3), rgb[-12:].reshape(-1, 3),
        rgb[:, :12].reshape(-1, 3), rgb[:, -12:].reshape(-1, 3),
    ])
    backdrop = np.median(border, axis=0)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    distance = np.sqrt(((rgb - backdrop) ** 2).sum(axis=2))
    is_backdrop = (r - g > 80) & (b - g > 40) & (distance < 120)
    return ~is_backdrop


def erode(mask):
    padded = np.pad(mask, 1, constant_values=False)
    return (padded[1:-1, 1:-1] & padded[:-2, 1:-1] & padded[2:, 1:-1]
            & padded[1:-1, :-2] & padded[1:-1, 2:])


def components(mask, min_area=400):
    """Bounding boxes (x0, y0, x1, y1) of connected sprite blobs."""
    height, width = mask.shape
    todo = bytearray(mask.astype(np.uint8).tobytes())
    boxes = []
    for start in np.flatnonzero(mask):
        start = int(start)
        if not todo[start]:
            continue
        todo[start] = 0
        stack = [start]
        area, x0, x1, y0, y1 = 0, width, 0, height, 0
        while stack:
            index = stack.pop()
            y, x = divmod(index, width)
            area += 1
            x0, x1, y0, y1 = min(x0, x), max(x1, x), min(y0, y), max(y1, y)
            if x > 0 and todo[index - 1]:
                todo[index - 1] = 0
                stack.append(index - 1)
            if x < width - 1 and todo[index + 1]:
                todo[index + 1] = 0
                stack.append(index + 1)
            if y > 0 and todo[index - width]:
                todo[index - width] = 0
                stack.append(index - width)
            if y < height - 1 and todo[index + width]:
                todo[index + width] = 0
                stack.append(index + width)
        if area >= min_area:
            boxes.append((x0, y0, x1 + 1, y1 + 1))
    return merge_fragments(boxes)


def merge_fragments(boxes):
    """Folds loose bits (a dangling key ring, a broom tip) into the sprite they overlap."""
    boxes = sorted(boxes, key=lambda b: -(b[2] - b[0]) * (b[3] - b[1]))
    merged = []
    for box in boxes:
        for index, big in enumerate(merged):
            overlap_x = min(box[2], big[2]) - max(box[0], big[0])
            overlap_y = min(box[3], big[3]) - max(box[1], big[1])
            if overlap_x > -6 and overlap_y > -6 and overlap_x > 0.5 * (box[2] - box[0]) - 6:
                merged[index] = (min(box[0], big[0]), min(box[1], big[1]),
                                 max(box[2], big[2]), max(box[3], big[3]))
                break
        else:
            merged.append(box)
    return merged


def grid_order(boxes, rows):
    """Sorts boxes into reading order for a sheet with the given row count."""
    by_y = sorted(boxes, key=lambda b: (b[1] + b[3]) / 2)
    per_row = len(by_y) // rows
    ordered = []
    for row in range(rows):
        ordered.append(sorted(by_y[row * per_row:(row + 1) * per_row], key=lambda b: b[0]))
    return ordered


def downsample(rgb, mask, scale):
    """Area-averages a keyed sprite, then snaps alpha so edges stay hard."""
    height, width = mask.shape
    out_w, out_h = max(1, round(width * scale)), max(1, round(height * scale))
    alpha = mask.astype(np.float32)
    premultiplied = (rgb.astype(np.float32) * alpha[..., None]).clip(0, 255).astype(np.uint8)
    colour = np.asarray(Image.fromarray(premultiplied).resize((out_w, out_h), Image.BOX)).astype(np.float32)
    coverage = np.asarray(
        Image.fromarray((alpha * 255).astype(np.uint8)).resize((out_w, out_h), Image.BOX)
    ).astype(np.float32) / 255
    out = np.zeros((out_h, out_w, 4), np.uint8)
    keep = coverage >= 0.5
    out[..., :3] = (colour / np.maximum(coverage, 1e-3)[..., None]).clip(0, 255)
    out[..., 3] = keep * 255
    out[~keep] = 0
    return out


def cut(rgb, mask, box, scale):
    x0, y0, x1, y1 = box
    return downsample(rgb[y0:y1, x0:x1], erode(mask[y0:y1, x0:x1]), scale)


def trim(sprite):
    ys, xs = np.where(sprite[..., 3] > 0)
    return sprite[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def place(sprite, width, height, anchor_x=None):
    """Bottom-aligns a sprite on a transparent canvas, centred on anchor_x."""
    sprite = trim(sprite)
    h, w = sprite.shape[:2]
    if anchor_x is None:
        anchor_x = w / 2
    canvas = np.zeros((height, width, 4), np.uint8)
    left = int(round(width / 2 - anchor_x))
    left = max(0, min(width - w, left))
    canvas[height - h:height, left:left + w] = sprite
    return canvas


def head_centre(sprite):
    """Horizontal centre of the top third, which stays put while limbs swing."""
    sprite = trim(sprite)
    top = sprite[: max(1, sprite.shape[0] // 3), :, 3] > 0
    xs = np.where(top.any(axis=0))[0]
    return (xs.min() + xs.max() + 1) / 2


def breathe(sprite):
    """Second idle frame: everything above the waist sinks one pixel."""
    out = sprite.copy()
    ys = np.where(sprite[..., 3].any(axis=1))[0]
    top, bottom = ys.min(), ys.max()
    waist = int(top + (bottom - top) * 0.62)
    out[top + 1:waist + 1] = sprite[top:waist]
    out[top] = 0
    return out


def save(sprite, name):
    Image.fromarray(sprite).save(OUT / f"{name}.png", optimize=True)


def build_npcs():
    rgb = load_rgb("npc_lineup.jpg")
    mask = foreground_mask(rgb)
    boxes = grid_order(components(mask), rows=1)[0]
    assert len(boxes) == len(NPC_IDS), f"expected {len(NPC_IDS)} NPCs, found {len(boxes)}"
    tallest = max(b[3] - b[1] for b in boxes)
    scale = ADULT_HEIGHT * SPRITE_DENSITY / tallest
    sizes = {}
    for npc, box in zip(NPC_IDS, boxes):
        sprite = trim(cut(rgb, mask, box, scale))
        h, w = sprite.shape[:2]
        canvas = place(sprite, w + 2, h + 2)
        save(canvas, f"vg_npc_{npc}_0")
        save(breathe(canvas), f"vg_npc_{npc}_1")
        sizes[npc] = (w + 2, h + 2)
    return sizes


def build_player():
    rgb = load_rgb("player_sheet.jpg")
    mask = foreground_mask(rgb)
    rows = grid_order(components(mask), rows=3)
    tallest = max(b[3] - b[1] for row in rows for b in row)
    scale = (ADULT_HEIGHT - 2) * SPRITE_DENSITY / tallest
    frames = [[trim(cut(rgb, mask, box, scale)) for box in row] for row in rows]
    width = max(f.shape[1] for row in frames for f in row) + 8
    height = max(f.shape[0] for row in frames for f in row) + 2

    def on_canvas(frame):
        return place(frame, width, height, head_centre(frame))

    # Every generated frame in a row shows the same leg forward, so a real
    # cycle is built from one good step: step, stand, mirrored step, stand.
    down_step = on_canvas(frames[0][PLAYER_FRONT_STEP])
    up_step = on_canvas(frames[2][PLAYER_BACK_STEP])
    side_a = on_canvas(frames[1][PLAYER_SIDE_STEPS[0]])
    side_b = on_canvas(frames[1][PLAYER_SIDE_STEPS[1]])
    cycles = {
        "down": [down_step, stand(down_step), mirror_legs(down_step), stand(down_step)],
        "up": [up_step, stand(up_step), mirror_legs(up_step), stand(up_step)],
        # Side frames face left; the game mirrors them to walk right.
        "side": [side_a, legs_together(side_a), side_b, legs_together(side_b)],
    }
    for direction, cycle in cycles.items():
        for index, frame in enumerate(cycle):
            save(frame, f"vg_player_{direction}_{index}")
    return width, height


# Which generated cell supplies the step pose for each direction. In the side
# row cells 0, 2 and 3 face left and cell 1 faces right, so 1 is skipped.
PLAYER_FRONT_STEP = 1
PLAYER_BACK_STEP = 1
PLAYER_SIDE_STEPS = (0, 3)
# Fraction of sprite height where the trousers start.
LEG_LINE = 0.72


def leg_split(frame, centre=None):
    """Row where the legs begin and the column the hips sit on."""
    ys = np.where(frame[..., 3].any(axis=1))[0]
    top, bottom = ys.min(), ys.max()
    row = int(top + (bottom - top) * LEG_LINE)
    if centre is None:
        # Hands hang beside the hips, so only trouser-blue pixels are trusted.
        band = frame[row:row + 3].astype(np.int32)
        blue = (band[..., 3] > 0) & (band[..., 2] > band[..., 0] + 20)
        xs = np.where(blue.any(axis=0))[0]
        if xs.size == 0:
            xs = np.where(band[..., 3].any(axis=0))[0]
        centre = (xs.min() + xs.max()) / 2
    return row, centre


def leg_columns(frame, row, centre):
    """Columns the legs occupy, symmetric about the body axis. Hands hang just
    outside this span and must stay where they are."""
    xs = np.where(frame[row + 5:, :, 3].any(axis=0))[0]
    reach = max(centre - xs.min(), xs.max() - centre)
    return int(np.floor(centre - reach)), int(np.ceil(centre + reach)) + 1


def mirror_legs(frame):
    """Opposite step: flips the legs around the body axis."""
    row, centre = leg_split(frame, centre=(frame.shape[1] - 1) / 2)
    left, right = leg_columns(frame, row, centre)
    out = frame.copy()
    for x in range(max(0, left), min(frame.shape[1], right)):
        source = int(round(2 * centre - x))
        out[row:, x] = frame[row:, source] if 0 <= source < frame.shape[1] else 0
    return out


def stand(frame):
    """Standing pose: the planted leg mirrored onto the lifted one."""
    row, centre = leg_split(frame, centre=(frame.shape[1] - 1) / 2)
    left, right = leg_columns(frame, row, centre)
    out = frame.copy()
    width = frame.shape[1]
    split = int(np.ceil(centre))
    legs = frame[row:, :, 3] > 0

    def lowest(columns):
        rows = np.where(legs[:, columns].any(axis=1))[0]
        return rows.max() if rows.size else -1

    planted_is_left = lowest(slice(0, split)) >= lowest(slice(split, width))
    for x in range(max(0, left), min(width, right)):
        on_left = x < centre
        if on_left == planted_is_left:
            continue
        source = int(round(2 * centre - x))
        out[row:, x] = frame[row:, source] if 0 <= source < width else 0
    return out


def legs_together(frame):
    """Side-view passing pose: each leg of the stride is sheared back under the hips."""
    row, centre = leg_split(frame)
    height, width = frame.shape[:2]
    out = frame.copy()
    out[row:] = 0
    split = int(round(centre))
    span = max(1, height - 1 - row)
    feet = frame[height - 5:, :, 3] > 0

    def shear_for(columns, target):
        xs = np.where(feet[:, columns].any(axis=0))[0]
        if xs.size == 0:
            return 0.0
        foot = columns.start + (xs.min() + xs.max()) / 2
        return (target - foot) / span

    halves = [
        (slice(split, width), shear_for(slice(split, width), centre + 2)),
        (slice(0, split), shear_for(slice(0, split), centre - 2)),
    ]
    for columns, shear in halves:
        for y in range(row, height):
            shift = int(round(shear * (y - row)))
            for x in range(columns.start, columns.stop):
                target = x + shift
                if frame[y, x, 3] and 0 <= target < width:
                    out[y, target] = frame[y, x]
    return out


def build_portraits(size=112):
    rgb = load_rgb("npc_portraits.jpg")
    mask = foreground_mask(rgb)
    rows = grid_order(components(mask), rows=2)
    boxes = [box for row in rows for box in row]
    assert len(boxes) == len(NPC_IDS), f"expected {len(NPC_IDS)} portraits, found {len(boxes)}"
    largest = max(max(b[2] - b[0], b[3] - b[1]) for b in boxes)
    scale = size / largest
    for npc, box in zip(NPC_IDS, boxes):
        save(place(cut(rgb, mask, box, scale), size, size), f"vg_portrait_{npc}")


def build_player_portrait(size=112):
    """Crops the player's head from the front-facing walk frame for dialogue."""
    rgb = load_rgb("player_sheet.jpg")
    mask = foreground_mask(rgb)
    x0, y0, x1, y1 = grid_order(components(mask), rows=3)[0][0]
    head_bottom = y0 + int((y1 - y0) * 0.62)
    scale = size / max(x1 - x0, head_bottom - y0)
    save(place(cut(rgb, mask, (x0, y0, x1, head_bottom), scale), size, size), "vg_portrait_player")


def build_props():
    rgb = load_rgb("props.jpg")
    mask = foreground_mask(rgb)
    boxes = grid_order(components(mask), rows=1)[0]
    assert len(boxes) == len(PROP_IDS), f"expected {len(PROP_IDS)} props, found {len(boxes)}"
    # Interiors are drawn ~1.5x larger than the street, so props follow suit.
    scale = SPRITE_DENSITY / 2.9
    sizes = {}
    for prop, box in zip(PROP_IDS, boxes):
        sprite = trim(cut(rgb, mask, box, scale))
        save(sprite, f"vg_prop_{prop}")
        sizes[prop] = (sprite.shape[1], sprite.shape[0])
    return sizes


def flood_ground(piece, edges, tolerance=26):
    """Mask of the ground around an object: everything reachable from the
    chosen edges of the cut-out through gently changing colours. The object's
    dark outline stops the fill, so highlights inside it survive."""
    h, w = piece.shape[:2]
    ground = np.zeros((h, w), bool)
    stack = []
    if "t" in edges:
        stack += [(0, x) for x in range(w)]
    if "b" in edges:
        stack += [(h - 1, x) for x in range(w)]
    if "l" in edges:
        stack += [(y, 0) for y in range(h)]
    if "r" in edges:
        stack += [(y, w - 1) for y in range(h)]
    seeds = np.array([piece[y, x] for y, x in stack])
    typical = np.median(seeds, axis=0)
    stack = [(y, x) for (y, x), c in zip(stack, seeds) if np.abs(c - typical).sum() < 90]
    for y, x in stack:
        ground[y, x] = True
    while stack:
        y, x = stack.pop()
        colour = piece[y, x]
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < h and 0 <= nx < w and not ground[ny, nx]:
                if np.abs(piece[ny, nx] - colour).sum() < tolerance:
                    ground[ny, nx] = True
                    stack.append((ny, nx))
    return ground


def build_occluders():
    """Cuts the pieces of scenery a character can walk behind (gate roofs,
    lantern posts) out of each scene, as listed in the map JSON. An occluder
    with "keyEdges" has ground showing around the object; the ground colours
    is flood-filled away starting from those edges (t, l, r, b)."""
    for stale in OUT.glob("vg_occ_*.png"):
        stale.unlink()
    count = 0
    for map_path in sorted(MAPS.glob("vg_map_*.json")):
        data = json.loads(map_path.read_text())
        scene = np.asarray(Image.open(OUT / f"{data['image']}.png").convert("RGB")).astype(np.int32)
        for index, occluder in enumerate(data.get("occluders", [])):
            x, y, w, h = occluder["rect"]
            piece = scene[y:y + h, x:x + w]
            alpha = np.full((h, w), 255, np.uint8)
            edges = occluder.get("keyEdges", "")
            if edges:
                alpha[flood_ground(piece, edges)] = 0
            cutout = np.dstack([piece.astype(np.uint8), alpha])
            save(cutout, f"vg_occ_{data['id']}_{index}")
            count += 1
    return count


def build_banner():
    """Wide crop of the street for the Settings entry card and title screen."""
    scene = Image.open(OUT / "vg_scene_village.png").convert("RGB")
    scene.crop((40, 36, 400, 216)).save(OUT / "vg_banner.png", optimize=True)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name in SCENES:
        print(f"scene {name}: {build_scene(name)}")
    print("npcs:", build_npcs())
    print("player frame:", build_player())
    build_portraits()
    build_player_portrait()
    print("props:", build_props())
    build_banner()
    print("occluders:", build_occluders())
    total = sum(p.stat().st_size for p in OUT.glob("*.png"))
    print(f"{len(list(OUT.glob('*.png')))} PNGs, {total // 1024} KB")


if __name__ == "__main__":
    main()
