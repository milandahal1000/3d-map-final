"""Bake illustrative street furniture against the offline Valley map.

Geometry tests use GIS easting/northing. The 80 m tile records use Godot
easting/south and radians, as in shop_windows.py.
"""
from collections import defaultdict
from math import atan2, floor
from pathlib import Path
import json

import numpy as np
import shapely as geo
from shapely import LineString, Polygon, STRtree

if __package__:
    from .stream_map import MAP, Tiles, read
else:
    from stream_map import MAP, Tiles, read

ROOT = Path(__file__).resolve().parents[1]
ROUTES = {"trunk", "primary", "secondary", "tertiary", "unclassified", "residential"}
CELL = 80


def save(name, groups):
    tiles = Tiles(name)
    for key, rows in sorted(groups.items()):
        tiles.put(key, np.asarray(rows, dtype="<f4").tobytes())
    tiles.finish()
    print(name, sum(map(len, groups.values())), "placements", flush=True)


def cell(x, north):
    return floor(float(np.float32(x)) / CELL), floor(float(np.float32(-north)) / CELL)


def streets(layers):
    for layer in layers:
        for row in layer["roads"]:
            tags = row["tags"]
            if tags["highway"] in ROUTES and "tunnel" not in tags and tags.get("area") != "yes":
                yield row


def walkways():
    paths = np.fromfile(MAP / "footpaths.bin", "<f4").reshape(-1, 4)
    xy = paths[:, :2] * [1, -1]
    segments = np.stack((xy[:-1], xy[1:]), axis=1)
    return STRtree(geo.linestrings(segments[paths[:-1, 2] < paths[:-1, 3]]))


def occupied(city, layers):
    objects = [Polygon(b["outer"], b["holes"]) for layer in [*layers, city, *city["valley"].values()]
               for b in layer["buildings"]]
    objects.extend(Polygon(ring) for ring in city["water"].values())
    for layer in layers:
        objects.extend(Polygon(a["outer"], a["holes"]) for a in layer["areas"]
                       if a["tags"].get("natural") == "water" or "waterway" in a["tags"])
        objects.extend(LineString(r["line"]).buffer(r["width_m"] / 2) for r in layer["rivers"])
    return STRtree(objects)


def utilities(city, roads, lines, walls, paths):
    # Preserve the old-city network and its lamp grid. Exclude existing poles,
    # transit stops, signals, trees and pedestrian routes before sampling.
    fixed = [*np.vstack(city["poles"]), *np.asarray(city["trees"])[:, :2]]
    fixed.extend((s["point"][0], -s["point"][1]) for s in read("transit_stops"))
    fixed.extend((a["point"][0], -a["point"][1]) for j in read("junctions") for a in j["arms"])
    fixtures = STRtree(geo.points(fixed))
    width = np.array([r["width_m"] / 2 for r in roads])
    streets = STRtree(geo.buffer(lines, width + .16, quad_segs=8))
    main = STRtree(geo.points(np.vstack(city["poles"])))
    lanes = np.fromfile(MAP / "traffic.bin", "<f4").reshape(-1, 4)
    xy = lanes[:, :2] * [1, -1]
    traffic = STRtree(geo.linestrings(np.stack((xy, xy[lanes[:, 3].astype(int)]), axis=1)))
    groups = defaultdict(list)
    placed = defaultdict(list)

    def clear(point):
        if streets.query(point, predicate="intersects").size:
            return False
        for tree, distance in [(paths, .735), (walls, .6), (fixtures, 1.9), (main, 18.), (traffic, 1.65)]:
            if tree.query(point, predicate="dwithin", distance=distance).size:
                return False
        x, y = floor(point.x / 9), floor(point.y / 9)
        return not any(point.distance(old) < 9 for i in range(x-1, x+2) for j in range(y-1, y+2)
                       for old in placed.get((i, j), ()))

    def write(run):
        if len(run) < 2:
            return
        poles = []
        for i, p in enumerate(run):
            a, b = run[max(i-1, 0)], run[min(i+1, len(run)-1)]
            # Local X runs across the road. Shared endpoints use the same
            # bisector, including where a span leaves the pole's tile.
            poles.append((p.x, -p.y, atan2(b.x-a.x, a.y-b.y)))
            placed[floor(p.x/9), floor(p.y/9)].append(p)
        for p, other in zip(poles, poles[1:] + poles[-1:]):
            groups[cell(p[0], -p[1])].append((*p, *other))

    for i, road in enumerate(roads):
        tags = road["tags"]
        if width[i] < 2.25 or tags.get("bridge", "no") != "no" or tags.get("junction") == "roundabout":
            continue
        # Keep coverage sparse on small side streets.
        if tags["highway"] in {"residential", "unclassified"} and i % 3:
            continue
        line = lines[i]
        if line.length < 23:
            continue
        for side in ([1, -1] if width[i] >= 5.5 else [1]):
            for edge in geo.get_parts(line.offset_curve(side * (width[i] + .26), quad_segs=3)):
                run = []
                for distance in np.arange(6 if side == 1 else 12, edge.length-4, 22.):
                    point = edge.interpolate(distance)
                    if not clear(point):
                        continue
                    if run:
                        span = LineString([run[-1], point])
                        if not 12 < span.length < 37 or walls.query(span, predicate="dwithin", distance=.57).size:
                            write(run)
                            run = []
                    run.append(point)
                write(run)
    return groups


def build():
    city = read("city")
    layers = [json.loads((ROOT / f"data/processed/{name}.json").read_text())
              for name in ("extension", "bhaktapur", "lalitpur", "north")]
    roads = list(streets(layers))
    lines = [LineString(r["line"]) for r in roads]
    walls = occupied(city, layers)
    paths = walkways()
    save("utilities", utilities(city, roads, lines, walls, paths))


if __name__ == "__main__":
    build()
