"""Bake directed, left-hand traffic lanes from the April 2015 street layers."""

import json
from collections import defaultdict, deque
from itertools import pairwise
from pathlib import Path

import numpy as np
from shapely import LineString, Polygon, STRtree

ROOT = Path(__file__).resolve().parents[1]
SPEED = {"trunk": 11, "primary": 10, "secondary": 8, "tertiary": 6, "residential": 4, "unclassified": 4}


def lanes(roads):
    for road in roads:
        tags = road["tags"]
        kind = tags["highway"].removesuffix("_link")
        width = road["width_m"]
        speed = SPEED.get(kind, 0)
        if not speed or width < 3.5 or "tunnel" in tags or tags.get("area") == "yes":
            continue
        if any(
            tags.get(k, "yes") not in {"yes", "permissive", "designated"}
            for k in ("access", "vehicle", "motor_vehicle", "motorcar", "motorcycle")
        ):
            continue
        one = tags.get("oneway", "yes" if tags.get("junction") == "roundabout" else "no")
        if width < 5.5 and one == "no":
            speed = 4
        points = [complex(x, n) for x, n in road["line"]]
        for reverse in [False, True]:
            if one != "no" and reverse != (one == "-1"):
                continue
            for a, b in pairwise(reversed(points) if reverse else points):
                if abs(b - a) < 0.01:
                    continue
                # Coordinates still use north positive. Multiplication by i turns left.
                direction = (b - a) / abs(b - a)
                shift = 0 if one != "no" and width < 8 else direction * 1j * min(2.15, width * 0.23)
                yield a, b, direction, shift, speed


def turn_points(edge, successor):
    a, b, direction, shift, _ = edge
    _, end, turn, offset, _ = successor
    q = b + shift - min(3.0, abs(b - a) * 0.4) * direction
    r = b + offset + min(3.0, abs(end - b) * 0.4) * turn
    if (direction / turn).real < 0.96:
        return q, (q + 2 * b + shift + offset + r) / 4, r
    return q, r


def clear(obstacles, points, clearance):
    line = LineString([(p.real, p.imag) for p in points])
    return not obstacles.query(line, predicate="dwithin", distance=clearance).size


def through(edges, cars, obstacles):
    # Remove dead ends recursively, so a vehicle never vanishes at the end of a street.
    outgoing = defaultdict(list)
    for i, (a, _, _, _, speed) in enumerate(edges):
        if not cars or speed > 4:
            outgoing[a].append(i)
    options = []
    incoming = defaultdict(list)
    for i, (a, b, direction, _, speed) in enumerate(edges):
        choices = {}
        for j in outgoing[b]:
            _, end, turn, _, target = edges[j]
            straight = (direction / turn).real
            if end != a and straight > -0.55:
                # A rounded turn can cut through a corner even when both straights are clear.
                if not clear(obstacles, turn_points(edges[i], edges[j]), 1.0 if cars else 0.5):
                    continue
                choices[j] = straight - 0.05 * abs(speed - target)
                incoming[j].append(i)
        options.append(choices)
    dead = deque(i for i, choices in enumerate(options) if not choices)
    while dead:
        j = dead.popleft()
        for i in incoming[j]:
            del options[i][j]
            if not options[i]:
                dead.append(i)

    return [max(links, key=links.get) if links else None for links in options]


def network(roads, buildings, deck_flags=None):
    bridges = {(a, b) for road in roads if road['tags'].get('bridge', 'no') != 'no'
               for a, b, *_ in lanes([road])}
    obstacles = STRtree([Polygon(b["outer"], b["holes"]) for b in buildings])
    edges = []
    for a, b, direction, shift, speed in lanes(roads):
        # Move towards the centre if a building crowds the kerb. Reserve narrow gaps for bikes.
        for limit, clearance in ((abs(shift), 1.0), (1.15, 1.0), (0.68, 0.5)):
            if clearance < 1.0:
                speed = 4
            offset = direction * 1j * min(limit, abs(shift))
            if clear(obstacles, (a + offset, b + offset), clearance):
                edges.append((a, b, direction, offset, speed))
                break
    cars, bikes = through(edges, True, obstacles), through(edges, False, obstacles)
    # Each straight links to the best through lane or turn. Round the join inside the junction.
    starts, joins, rows = {}, {}, []
    for i, (a, b, direction, shift, speed) in enumerate(edges):
        j = cars[i] if speed > 4 else None
        if j is None:
            j, speed = bikes[i], 4
        if j is None:
            continue
        entry = a + shift + min(3.0, abs(b - a) * 0.4) * direction
        points = (entry, *turn_points(edges[i], edges[j])[:-1])
        starts[i] = len(rows)
        for point in points:
            if deck_flags is not None:
                # Include the rounded connector from the approach onto the deck.
                deck_flags.append((a, b) in bridges or (point != entry and edges[j][:2] in bridges))
            rows.append([point.real, -point.imag, speed, len(rows) + 1])
        joins[len(rows) - 1] = j
    for row, j in joins.items():
        rows[row][3] = starts[j]
    return np.array(rows, dtype="<f4")


def bake():
    roads, buildings = [], []
    for name in ("extension", "bhaktapur", "lalitpur", "north", "osm"):
        layer = json.loads((ROOT / f"data/processed/{name}.json").read_text())
        buildings.extend(layer["buildings"])
        if name != "osm":  # The district streets already include the detailed core.
            roads.extend(layer["roads"])
    deck_flags = []
    rows = network(roads, buildings, deck_flags)
    length = np.linalg.norm(rows[rows[:, 3].astype(int), :2] - rows[:, :2], axis=1)
    assert np.isfinite(rows).all() and length.min() > 0
    east = (rows[:, 0] > 10000) & (rows[:, 1] < 5000)
    for label, region in (("Bhaktapur", east), ("Kathmandu and Lalitpur", ~east)):
        print(
            label,
            len(rows[region]),
            "points",
            round(length[region].sum() / 1000, 2),
            "lane km",
        )
    np.asarray(deck_flags, dtype="u1").tofile(ROOT / "godot/map/traffic_decks.bin")
    rows.tofile(ROOT / "godot/map/traffic.bin")


if __name__ == "__main__":
    bake()
