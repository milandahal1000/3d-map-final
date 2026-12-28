"""Build the offline, seekable Godot map cache from the checked-in GIS products.

No downloads or source edits. Keep coordinates in metres and graph row IDs stable
so a person or a vehicle can cross any number of streaming boundaries.
"""
from collections import defaultdict
from pathlib import Path
import json
import math
import random
import struct
import zlib

import numpy as np

MAP = Path(__file__).resolve().parents[1] / "godot/map"


def read(name):
    return json.loads((MAP / f"{name}.json").read_text())


class Tiles:
    def __init__(self, name):
        self.path = MAP / f"stream_{name}.bin"
        self.file = self.path.open("wb")
        self.file.write(b"KTM1" + bytes(4))
        self.index = bytearray()

    def put(self, coord, raw):
        data = zlib.compress(raw, 4)
        self.index.extend(struct.pack("<5i", *coord, self.file.tell(), len(data), len(raw)))
        self.file.write(data)

    def finish(self):
        offset = self.file.tell()
        self.file.write(self.index)
        self.file.seek(4)
        self.file.write(struct.pack("<I", offset))
        self.file.close()
        print(self.path.name, len(self.index) // 20, self.path.stat().st_size, flush=True)


def groups(name, points, step):
    tiles = Tiles(name)
    buckets = defaultdict(list)
    for p in points:
        buckets[math.floor(p[0] / step), math.floor(p[1] / step)].append(p)
    for xy, rows in buckets.items():
        tiles.put(xy, np.asarray(rows, dtype="<f4").tobytes())
    tiles.finish()


def pavement():
    """Assign each strip to one 100 m tile, even on long uninterrupted paths."""
    paths = np.fromfile(MAP / "footpaths.bin", "<f4").reshape(-1, 4).tolist()
    buckets = defaultdict(list)
    for i, (x, z, start, length) in enumerate(paths[:-1]):
        if start >= length:
            continue
        a, b = paths[i + 1][:2]
        count = max(1, math.ceil(math.hypot(a - x, b - z) / 1.8))
        # Keep the exact subdivision and UV phase on both sides of a cut.
        for first in range(0, count, 16):
            end = min(first + 16, count)
            t = (first + end) / (2 * count)
            key = math.floor((x + (a-x)*t) / 100), math.floor((z + (b-z)*t) / 100)
            buckets[key].append((i, first, count))
    tiles = Tiles("pavement")
    for key, rows in buckets.items():
        tiles.put(key, np.asarray(rows, dtype="<i4").tobytes())
    tiles.finish()


def streets():
    groups("paint", np.fromfile(MAP / "markings.bin", "<f4").reshape(-1, 5), 112)
    lanes = np.fromfile(MAP / "traffic.bin", "<f4").reshape(-1, 4).tolist()
    rng = random.Random(2071)

    def vehicles():
        for i, (x, z, speed, dest) in enumerate(lanes):
            a, b = lanes[int(dest)][:2]
            length = math.hypot(a - x, b - z)
            spacing = 155 if speed == 4 else 33 if speed < 9 else 19
            d = rng.random() * spacing
            while d < length:
                yield x + (a - x) * d / length, z + (b - z) * d / length, i
                d += spacing

    groups("drivers", vehicles(), 235)
    lights = []
    stops = []
    for junction in read("junctions"):
        for arm in junction["arms"]:
            offset = (sum(junction["center"]) + 15 * arm["phase"]) % 30
            lights.append([*arm["point"], *arm["direction"], arm["width"] / 2, offset])
            for i, along in arm["lanes"]:
                x, z, _, dest = lanes[i]
                a, b = lanes[int(dest)][:2]
                stops.append((i, math.hypot(a - x, b - z) - along, offset))
    groups("lights", lights, 160)
    np.asarray(stops, "<f4").tofile(MAP / "stream_stops.bin")

    def people():
        paths = np.fromfile(MAP / "footpaths.bin", "<f4").reshape(-1, 4).tolist()
        for i, (x, z, start, _) in enumerate(paths[:-1]):
            if start == 0:
                d = rng.uniform(2, 14)
            a, b, end, _ = paths[i + 1]
            while d < end:
                t = (d - start) / (end - start)
                yield x + (a - x) * t, z + (b - z) * t, i, d
                d += 18

    groups("people", people(), 100)
    pavement()


def heights():
    south = read("lalitpur")["grid"]
    north = read("north")["grid"]
    x, z = [np.asarray(north[k], "<f4") for k in ("east", "south")]
    left, top, rim = north["insert"]
    base = np.fromfile(MAP / "lalitpur_heights.bin", "<f4").reshape(-1, len(south["east"]))
    edge = np.fromfile(MAP / "north_heights.bin", "<f4")
    y = np.empty((len(z), len(x)), "<f4")
    y[:top] = edge[:top * len(x)].reshape(top, -1)
    band = edge[top * len(x):].reshape(len(z) - top, -1)
    width = base.shape[1] - 2 * rim
    y[top:, :left] = band[:, :left]
    y[top:, left:left + width] = base[rim:rim + len(band), rim:rim + width]
    y[top:, left + width:] = band[:, left:]
    return x, z, y


def landscape():
    x, z, y = heights()
    # Preserve central differences at shared boundaries, even where spacing changes.
    dz, dx = [g / np.gradient(axis).reshape(shape) for g, axis, shape in
              zip(np.gradient(y), (z, x), ((-1, 1), (1, -1)))]
    normals = np.stack((-dx, np.ones_like(y), -dz), -1)
    normals /= np.linalg.norm(normals, axis=-1, keepdims=True)
    tiles = Tiles("terrain")

    def encode(rows, cols):
        a, b = np.meshgrid(x[cols], z[rows])
        return (np.stack((a, y[rows, cols], b), -1).tobytes()
                + normals[rows, cols].tobytes())

    for j in range(0, len(z) - 1, 64):
        for i in range(0, len(x) - 1, 64):
            tiles.put((i, j), encode(slice(j, j + 65), slice(i, i + 65)))
    # A single coarse mesh (one vertex in 64) keeps the distant hills in view.
    rows = np.unique(np.r_[0:len(z):8, len(z)-1])
    cols = np.unique(np.r_[0:len(x):8, len(x)-1])
    tiles.put((-1, -1), struct.pack("<2I", len(cols), len(rows)) +
              encode(rows[:, None], cols[None, :]))
    tiles.finish()


def catalog():
    city = read("city")
    for k in ("east", "south", "y"):
        city["grid"].pop(k)
    city["detailed_count"] = len(city.pop("buildings")) + len(city.pop("district_details"))
    for site in city["valley"].values():
        city["detailed_count"] += len(site.pop("buildings"))
    city["detailed_count"] -= len(city.get("omitted_details", []))
    groups("trees", ((x, -z, h) for x, z, h in city.pop("trees")), 110)
    (MAP / "stream_city.json").write_text(json.dumps(city, separators=(",", ":")))


if __name__ == "__main__":
    catalog()
    landscape()
    streets()
