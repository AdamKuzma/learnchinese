"""Rebuild the bundled sprite atlas. Run with Python 3 and Pillow, from any directory."""
import json
from pathlib import Path

from PIL import Image, ImageDraw

import architecture
import cottage
import crops
import furniture
import giants
import interior
import nature
import rooms
import street
import terrain
import traveler

ROOT = Path(__file__).resolve().parents[2] / "LearnChinese/Game"
OUTPUT = ROOT / "WorldKit/Art"


def icon(sheet, catalog):
    im = Image.new("RGBA", (128, 128))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((10, 10, 117, 117), radius=25, fill="#14272d", outline="#3e6061", width=2)
    d.ellipse((33, 21, 95, 83), fill="#ffcb79")
    for y, top, side in [(83, "#408981", "#235051"), (76, "#87e1b5", "#428e85")]:
        d.polygon([(20, y), (64, y-21), (108, y), (108, y+5), (64, y+26), (20, y+5)], side)
        d.polygon([(20, y), (64, y-21), (108, y), (64, y+21)], top)
    x, y, w, h = catalog["n_pine_cloud"]["frames"][0]
    tree = sheet.crop((x, y, x+w, y+h))
    tree.thumbnail((68, 68), Image.Resampling.NEAREST)
    im.alpha_composite(tree, (64-tree.width//2, 83-tree.height))
    im.resize((1024, 1024), Image.Resampling.NEAREST).save(ROOT.parents[1] / "WorldEditor/JadeStudio.icns")


def main():
    catalog, sprites, finishes = {}, [], {}
    x = y = bottom = 0

    def emit(key, name, category, image, layer="nature", block=(0, 0), light=None,
             fps=3, radius=60, night=True, join=False):
        nonlocal x, y, bottom
        assert key not in catalog, key
        frames = [image] if isinstance(image, Image.Image) else image
        if category == "Floors" or (category == "Interior walls" and join and block == (24, 10)):
            finishes[key] = (name, frames, block)
        assert frames and (not join or len(frames) == 4), key
        rectangles = []
        for frame in frames:
            w, h = frame.size
            assert frame.size == frames[0].size and frame.getbbox() and w <= 1024, key
            if x + w > 1024:
                x, y = 0, bottom + 1
            sprites.append((frame.convert("RGBA"), (x, y)))
            rectangles.append([x, y, w, h])
            x += w + 1
            bottom = max(bottom, y + h)
        catalog[key] = dict(id=key, name=name, category=category, layer=layer, frames=rectangles,
                            fps=fps, join=join, block=block)
        if light:
            catalog[key]["light"] = dict(color=light, intensity=0.8, softness=0.82, radius=radius, night=night)

    for module in [terrain, nature, architecture, street, interior, giants, traveler, crops]:
        module.build(emit)
    rooms.build(emit, finishes)
    furniture.build(emit, catalog, sprites)
    cottage.build(emit, finishes)

    sheet = Image.new("RGBA", (1024, bottom))
    for image, location in sprites:
        sheet.paste(image, location)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    sheet.save(OUTPUT / "JadeAtlas.png", optimize=True)
    (OUTPUT / "JadeCatalog.json").write_text(json.dumps(list(catalog.values()), indent=1, ensure_ascii=False) + "\n")
    icon(sheet, catalog)
    count = sum(entry["category"] != "_internal" and entry.get("views", [key])[0] == key
                for key, entry in catalog.items())
    print(f"{count} assets • {len(sprites)} frames • {sheet.size}")


if __name__ == "__main__":
    main()
