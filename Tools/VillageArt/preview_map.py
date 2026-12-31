#!/usr/bin/env python3
"""Draws a map's scene art with a labelled pixel grid and its walkable areas,
blockers, exits, NPC slots, spots, zones and occluders on top. Use it to
author or check LearnChinese/Game/Maps/vg_map_<id>.json.

    .venv/bin/python Tools/VillageArt/preview_map.py village out.png
    .venv/bin/python Tools/VillageArt/preview_map.py apartmentA out.png --home
    .venv/bin/python Tools/VillageArt/preview_map.py village out.png 0 0 320 360   # crop x y w h
    SCALE=2 ... --grid    # grid only, no map data

Green = walkable, red = blocked, yellow = exit, cyan = spot (dashed = where to
stand), blue = room zone, purple = occluder, pink dot = NPC slot, white
triangle = spawn point.
"""

import json
import os
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent
GAME = ROOT.parent.parent / "LearnChinese" / "Game"
SCALE = int(os.environ.get("SCALE", "3"))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    flags = {a for a in sys.argv[1:] if a.startswith("--")}
    map_id, out_path = args[0], args[1]
    data = json.loads((GAME / "Maps" / f"vg_map_{map_id}.json").read_text())
    if "--home" in flags:
        data = {**data, **data["home"]}

    image = Image.open(GAME / "Art" / f"{data['image']}.png").convert("RGBA")
    x0, y0, width, height = (int(v) for v in args[2:6]) if len(args) >= 6 else (0, 0, *image.size)
    view = image.crop((x0, y0, x0 + width, y0 + height)).resize((width * SCALE, height * SCALE), Image.NEAREST)
    overlay = Image.new("RGBA", view.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)
    font = ImageFont.load_default()

    def to_view(x, y):
        return (x - x0) * SCALE, (y - y0) * SCALE

    def box(rect, fill, outline, label=None, width=2):
        x, y, w, h = rect
        ax, ay = to_view(x, y)
        bx, by = to_view(x + w, y + h)
        draw.rectangle((ax, ay, bx, by), fill=fill, outline=outline, width=width)
        if label:
            draw.text((ax + 3, ay + 2), label, fill=(255, 255, 255, 255), font=font)

    if "--grid" not in flags:
        for zone in data.get("zones", []):
            for rect in zone["rects"]:
                box(rect, (40, 90, 255, 28), (90, 140, 255, 160), zone["id"], width=1)
        for rect in data.get("walk", []):
            box(rect, (60, 220, 90, 55), (60, 255, 90, 200))
        for rect in data.get("block", []):
            box(rect, (230, 40, 40, 90), (255, 60, 60, 230))
        for occluder in data.get("occluders", []):
            box(occluder["rect"], (160, 80, 255, 70), (190, 120, 255, 230), f"occ {occluder['baseY']}")
        for exit_ in data.get("exits", []):
            box(exit_["rect"], (255, 220, 0, 110), (255, 235, 0, 255), "> " + exit_["to"])
        for spot in data.get("spots", []):
            if "rect" in spot:
                box(spot["rect"], (0, 200, 255, 60), (0, 220, 255, 255), spot["id"])
            else:
                x, y = spot["at"]
                w = spot["width"]
                box((x - w / 2, y - w, w, w), (255, 140, 0, 80), (255, 160, 0, 255), spot["id"])
            if "stand" in spot:
                box(spot["stand"], (0, 0, 0, 0), (0, 255, 255, 255), "@" + spot["id"], width=1)
        for npc in data.get("npcs", []):
            x, y = to_view(npc["x"], npc["y"])
            draw.ellipse((x - 9, y - 9, x + 9, y + 9), fill=(255, 0, 200, 220), outline=(255, 255, 255, 255))
            draw.text((x + 11, y - 6), npc["slot"], fill=(255, 255, 255, 255), font=font)
            if "reach" in npc:
                box(npc["reach"], (0, 0, 0, 0), (255, 0, 200, 255), "@" + npc["slot"], width=1)
        for name, spawn in data.get("spawns", {}).items():
            x, y = to_view(spawn["x"], spawn["y"])
            draw.polygon([(x, y - 9), (x + 8, y + 6), (x - 8, y + 6)], fill=(255, 255, 255, 230), outline=(0, 0, 0, 255))
            draw.text((x + 10, y - 4), name, fill=(255, 255, 255, 255), font=font)

    for gx in range((x0 // 10) * 10, x0 + width + 1, 10):
        major = gx % 50 == 0
        ax, _ = to_view(gx, 0)
        draw.line((ax, 0, ax, view.size[1]), fill=(255, 255, 255, 110 if major else 35), width=1)
        if major:
            draw.rectangle((ax + 1, 0, ax + 24, 11), fill=(0, 0, 0, 170))
            draw.text((ax + 2, 0), str(gx), fill=(255, 255, 0, 255), font=font)
    for gy in range((y0 // 10) * 10, y0 + height + 1, 10):
        major = gy % 50 == 0
        _, ay = to_view(0, gy)
        draw.line((0, ay, view.size[0], ay), fill=(255, 255, 255, 110 if major else 35), width=1)
        if major:
            draw.rectangle((0, ay + 1, 24, ay + 12), fill=(0, 0, 0, 170))
            draw.text((1, ay + 1), str(gy), fill=(255, 255, 0, 255), font=font)

    Image.alpha_composite(view, overlay).convert("RGB").save(out_path)
    print(out_path, view.size)


if __name__ == "__main__":
    main()
