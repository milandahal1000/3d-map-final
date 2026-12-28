"""Build a contemporary infill layer from the Geofabrik Nepal OSM extract.

The dated survey is authoritative for roads, walks and heritage courtyards.
Keep modern infill off those features, even if the newer mapping differs.
"""
from collections import defaultdict
import json
from pathlib import Path
import sys
import zlib

import numpy as np
from pyproj import Transformer

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "data/raw"
MAP = ROOT / "godot/map"
SOURCE = RAW / "modern.osm.pbf"
CACHE = RAW / "modern-valley.jsonl"


def extract():
    import osmium
    projector = Transformer.from_crs(4326, 32645, always_xy=True)
    x0, y0 = projector.transform(85.3066, 27.7039)
    stream = (osmium.FileProcessor(SOURCE, osmium.osm.NODE | osmium.osm.WAY)
              .with_locations().with_filter(osmium.filter.EntityFilter(osmium.osm.WAY))
              .with_filter(osmium.filter.KeyFilter("building")))
    print("Reading", SOURCE, flush=True)
    n = 0
    with CACHE.with_suffix(".tmp").open("w") as out:
        for way in stream:
            if len(way.nodes) < 4 or not way.is_closed():
                continue
            start = way.nodes[0].location
            if not start.valid() or not (85.17 < start.lon < 85.58 and 27.39 < start.lat < 27.83):
                continue
            if way.tags["building"] in ("no", "roof", "shed", "ruins", "construction"):
                continue
            nodes = [node.location for node in way.nodes]
            if not all(p.valid() for p in nodes):
                continue
            x, y = projector.transform([p.lon for p in nodes], [p.lat for p in nodes])
            ring = [(round(a-x0, 2), round(b-y0, 2)) for a, b in zip(x, y)]
            if min(max(x)-min(x), max(y)-min(y)) < 4.0:
                continue
            level = way.tags.get("building:levels", "")
            out.write(json.dumps([way.id, level, ring], separators=(",", ":")) + "\n")
            n += 1
    CACHE.with_suffix(".tmp").replace(CACHE)
    print("Valley candidates", n, flush=True)



def exclusion_index():
    import shapely as shp

    protected = []
    data = ROOT / "data/processed"
    for name in ["osm", "extension", "lalitpur", "north", "bhaktapur", "valley"]:
        chunk = json.loads((data / (name + ".json")).read_text())
        for region in (chunk.values() if name == "valley" else [chunk]):
            protected.extend(shp.Polygon(b["outer"]) for b in region["buildings"])
            protected.extend(shp.LineString(r["line"]).buffer(r.get("width_m", 5) / 2 + 1,
                             quad_segs=1) for r in region.get("roads", []) if len(r["line"]) >= 2)
    # These paths include inferred sidewalks not represented as OSM ways.
    paths = np.fromfile(MAP / "footpaths.bin", "<f4").reshape(-1, 4)
    for run in np.split(paths, np.flatnonzero(paths[:, 2] == 0)[1:]):
        if len(run) > 1:
            protected.append(shp.LineString(run[:, :2] * (1, -1)))
    for deck in json.loads((MAP / "bridges.json").read_text()):
        protected.append(shp.LineString([(x, -z) for x, z in deck["path"]]).buffer(deck["width"] + 2))
    sites = json.loads((MAP / "stream_city.json").read_text())
    for entry in sites["valley"].values():
        x, z, w, d = entry["bounds"]
        protected.append(shp.box(x, -z-d, x+w, -z))
    for name in ["walks", "districts", "bhaktapur_walks", "lalitpur_walks"]:
        for item in json.loads((MAP / (name + ".json")).read_text()):
            x, z = item.get("spawn", item["target"])[:2]
            protected.append(shp.Point(x, -z).buffer(20))
    protected.append(shp.box(-350, -620, 1250, 1400))
    return shp.STRtree(protected)


def build():
    import shapely as shp
    import region
    from stream_map import heights

    existing = exclusion_index()
    grid = heights()
    outlines = json.loads((MAP / "valley_map.json").read_text())["outlines"]
    area = shp.union_all([shp.Polygon([(x, -y) for x, y in ring]).buffer(0) for ring in outlines])
    shp.prepare(area)
    groups = defaultdict(list)
    with CACHE.open() as stream:
        for line in stream:
            # A stable sample of ordinary homes plus tall buildings. The layer
            # describes what is mapped now, not the construction dates.
            way, level, ring = json.loads(line)
            floors = int(level) if level.isdecimal() else 0
            if way % 7 and floors < 5:
                continue
            if len(ring) > 48 or len(set(map(tuple, ring[:-1]))) != len(ring) - 1:
                continue
            shape = shp.Polygon(ring)
            if not 45 < shape.area < 2200 or not shape.is_valid or not area.contains(shape):
                continue
            if len(existing.query(shape, predicate="dwithin", distance=1.25)):
                continue
            x, y = ring[0]
            levels = min(20, floors or (2 + way % 3))
            groups[int(x // 360), int(-y // 360)].append({
                "outer": ring if shape.exterior.is_ccw else ring[::-1], "holes": [],
                "levels": levels, "height_m": levels*3.1, "id": f"way/{way}",
                "class": "contemporary",
            })
    from building_sites import outlines as footprints, set_ground

    buildings = [b for rows in groups.values() for b in rows]
    set_ground(buildings, footprints(buildings), grid)
    tiles = []
    with (MAP / "modern_blocks.bin").open("wb") as stream:
        for key, rows in sorted(groups.items()):
            raw = region.mesh(rows, grid, [])
            blob = zlib.compress(raw, 4)
            pts = np.array([p for row in rows for p in row["outer"]]) * (1, -1)
            tiles.append([*pts.min(axis=0), *pts.max(axis=0), stream.tell(), len(blob), len(raw), len(rows)])
            stream.write(blob)
    (MAP / "modern.json").write_text(json.dumps(tiles, separators=(",", ":")))
    print("Buildings", sum(t[-1] for t in tiles), "blocks", len(tiles))


if __name__ == "__main__":
    if "--extract" in sys.argv:
        extract()
    else:
        build()
