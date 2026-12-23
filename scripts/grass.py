"""Bake one bit per square metre of walkable grass from the terrain masks."""

import json
import zlib
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
MAP = ROOT / "godot/map"


def bake():
    city = json.loads((MAP / "city.json").read_text())
    x0, z0, w, h = city["grid"]["surface"]
    mask = Image.new("1", (w, h))

    def place(cover, bounds, inset=0.0):
        x, z, width, depth = bounds
        # Streams also use green to encode flow direction. Only pure green denotes vegetation.
        green = Image.fromarray((np.asarray(cover)[:, :, :3] == [0, 255, 0]).all(axis=2))
        green = green.convert("L").resize((width, depth), Image.Resampling.BILINEAR)
        allowed = green.point(lambda p: 255 if p > 245 else 0, "1")
        dx, dz = round(width * inset), round(depth * inset)
        mask.paste(allowed.crop((dx, dz, width - dx, depth - dz)), (x - x0 + dx, z - z0 + dz))

    place(Image.open(MAP / "regional_cover.png"), city["grid"]["region"])
    place(Image.open(MAP / "bhaktapur_cover.png"), city["grid"]["bhaktapur"])
    place(Image.open(MAP / "cover.png"), city["grid"]["bounds"], 0.03)
    atlas = Image.open(MAP / "sites_cover.png")
    side = atlas.width // 2
    for i, site in enumerate(city["valley"].values()):
        x, z = (i % 2) * side, (i // 2) * side
        place(atlas.crop((x, z, x + side, z + side)), site["bounds"], 0.02)

    # Building outlines are a separate layer and can overlap park polygons.
    draw = ImageDraw.Draw(mask)
    districts = json.loads((ROOT / "data/processed/extension.json").read_text())
    east = json.loads((ROOT / "data/processed/bhaktapur.json").read_text())
    for layer in (city, districts, east, *city["valley"].values()):
        for b in layer["buildings"]:
            draw.polygon([(x - x0, -n - z0) for x, n in b["outer"]], 0)
    assert mask.getpixel((895 - x0, 317 - z0)) and mask.getpixel((847 - x0, -283 - z0))
    for x, z in [(859, -285), (874, -427), (4202, -656)]:
        assert not mask.getpixel((x - x0, z - z0))
    (MAP / "grass.bin").write_bytes(zlib.compress(mask.tobytes(), 9))


if __name__ == "__main__":
    bake()
