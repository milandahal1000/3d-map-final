"""Bake clear stretches of pavement and footways for the walking crowds."""

import json
from pathlib import Path

import numpy as np
from shapely import (
    LineString,
    Point,
    Polygon,
    STRtree,
    buffer,
    get_parts,
    linestrings,
    points,
    union_all,
)
from shapely.ops import substring

ROOT = Path(__file__).resolve().parents[1]
MAP = ROOT / "godot/map"
MIN_LENGTH = 11
FOOT = {"pedestrian", "footway", "path", "steps"}


def plaza_path(road):
    # The Vatsala steps project farther west than the surveyed temple walls.
    # Bend the walk through the square while preserving both junctions.
    if road["id"] == "way/197122576":
        points = list(road["line"])
        x, north = points[1]
        points[1] = (x - 4.25, north)
        return points
    return road["line"]


def pavements(layer):
    for area in layer["areas"]:
        if area["id"] == "way/184884797":
            # Two paths across Tundikhel's public field, clear of the northern military ground.
            field = Polygon(area["outer"]).buffer(-8)
            for z in (313, 347):
                yield LineString([(680, -z), (980, -z)]).intersection(field)
    for road in layer["roads"]:
        tags = road["tags"]
        if tags["highway"] in ("construction", "cycleway", "motorway") or "tunnel" in tags:
            continue
        if tags.get("access", "yes") not in ("yes", "designated", "official", "permissive"):
            continue
        line = LineString(plaza_path(road))
        if tags["highway"] in FOOT:
            yield line
        elif tags.get('bridge', 'no') == 'no':
            for side in (-1, 1):
                yield line.offset_curve(side * (road["width_m"] * .5 + 1.05), quad_segs=3)


def exclusions(city, layers):
    obstacles = []
    for layer in [*layers, city, *city["valley"].values()]:
        obstacles.extend(Polygon(b["outer"], b["holes"]) for b in layer["buildings"])
    obstacles.extend(Polygon(ring) for ring in city["water"].values())
    for layer in layers:
        for area in layer["areas"]:
            if area["tags"].get("natural") == "water" or "waterway" in area["tags"]:
                obstacles.append(Polygon(area["outer"], area["holes"]))
        for river in layer["rivers"]:
            obstacles.append(LineString(river["line"]).buffer(river["width_m"] / 2))
    # The stupa circuit, sunken courtyard and rebuilt Dharahara plinth extend beyond the walls.
    obstacles.extend(
        [
            Point(*city["valley"]["boudha"]["pin"][:2]).buffer(49),
            Point(581.4, -342.9).buffer(19),
            Point(552.3, -378.42).buffer(14),
        ]
    )
    obstacles.extend(points(np.asarray(city["trees"])[:, :2]))
    obstacles.extend(points(np.vstack(city["poles"])))
    # Allow for the 29 cm passing offset used in crowd.gd. Traffic uses south-positive Z.
    lanes = np.fromfile(MAP / "traffic.bin", "<f4").reshape(-1, 4)
    xy = lanes[:, :2] * [1, -1]
    segments = linestrings(np.stack((xy, xy[lanes[:, 3].astype(int)]), axis=1))
    clearance = np.where(lanes[:, 2] == 4, 1.12, 1.68)
    walls = buffer(obstacles, .74, quad_segs=3)
    # A road need not carry through traffic. Keep pedestrians off its full
    # carriageway, including side streets, bends and unsignalled junctions.
    roads = [r for layer in layers for r in layer["roads"]
             if r["tags"]["highway"] not in FOOT and "tunnel" not in r["tags"]]
    pavement = buffer([LineString(r["line"]) for r in roads],
                      [r["width_m"] / 2 + .82 for r in roads], quad_segs=8)
    return STRtree(np.concatenate((walls, pavement, buffer(segments, clearance, quad_segs=3))))


def routes(city, layers):
    # The raised Rani Pokhari footbridge crosses a water polygon.
    yield substring(LineString(city["bridge"]), 1, -3)
    blocked = exclusions(city, layers)
    for layer in layers:
        for line in pavements(layer):
            if line.length < MIN_LENGTH:
                continue
            nearby = blocked.query(line, predicate="intersects")
            if len(nearby):
                line = line.difference(union_all(blocked.geometries[nearby]))
            yield from get_parts(line)


def bake():
    city = json.loads((MAP / "city.json").read_text())
    layers = [
        json.loads((ROOT / f"data/processed/{name}.json").read_text())
        for name in ("extension", "bhaktapur", "lalitpur", "north")
    ]
    paths = []
    for route in routes(city, layers):
        if route.length < MIN_LENGTH:
            continue
        # Measure the actual Godot positions. Float32 rounding reaches millimetres in the hills.
        xy = (np.asarray(route.simplify(.05).coords) * [1, -1]).astype("<f4").astype(float)
        distance = np.r_[0, np.cumsum(np.linalg.norm(np.diff(xy, axis=0), axis=1))]
        if distance[-1] >= MIN_LENGTH:
            paths.append(np.column_stack((xy, distance, np.full(len(xy), distance[-1]))))
    data = np.vstack(paths).astype("<f4")
    print(len(paths), "paths,", len(data), "points,", round(sum(p[-1, 2] for p in paths) / 1000, 2), "km")
    data.tofile(MAP / "footpaths.bin")


if __name__ == "__main__":
    bake()
