"""Place small groups of river stones along the baked high-water margins."""

import json
from pathlib import Path

import numpy as np
from PIL import Image
from shapely import LineString, Polygon, STRtree, points

ROOT = Path(__file__).resolve().parents[1]
MAP = ROOT / "godot/map"


def bank_sites():
    grid = json.loads((MAP / "city.json").read_text())["grid"]
    left, top, width, depth = grid["region"]
    with Image.open(MAP / "regional_cover.png") as cover:
        shore = np.asarray(cover.getchannel("B"))
    # Only dry margins touching the narrower river or pond. Exclude the old city's walled ponds.
    edge = np.zeros(shore.shape, bool)
    wet = shore >= 198
    for axis in (0, 1):
        edge |= np.roll(wet, 1, axis) | np.roll(wet, -1, axis)
    v, u = np.nonzero(edge & ~wet)
    rng = np.random.default_rng(2071)
    x = left + (u + rng.uniform(0.06, 0.94, len(u))) * width / shore.shape[1]
    z = top + (v + rng.uniform(0.06, 0.94, len(v))) * depth / shore.shape[0]
    x0, z0, w, h = grid["bounds"]
    outside = (x < x0) | (x > x0 + w) | (z < z0) | (z > z0 + h)
    selected = outside & (rng.random(len(x)) < 0.23)
    xy = np.column_stack((x[selected], -z[selected]))

    district = json.loads((ROOT / "data/processed/extension.json").read_text())
    obstacles = STRtree(
        [LineString(r["line"]).buffer(r["width_m"] / 2) for r in district["roads"]]
        + [Polygon(b["outer"]) for b in district["buildings"]]
    )
    # Each cluster fits within 1.3 metres, including the widest outlying pebble.
    clear = np.ones(len(xy), bool)
    clear[obstacles.query(points(xy), predicate="dwithin", distance=1.4)[0]] = False
    return (xy[clear] * [1, -1]).astype("<f4")


if __name__ == "__main__":
    sites = bank_sites()
    assert np.isfinite(sites).all() and len(sites)
    sites.tofile(MAP / "stones.bin")
    print(f"{len(sites)} stone clusters")
