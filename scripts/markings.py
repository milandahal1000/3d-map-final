"""Bake road paint and signal approaches for the Kathmandu Valley."""

import json
from collections import defaultdict
from math import sqrt

import numpy as np
from shapely import LineString, Polygon, STRtree, linestrings, points

if __package__:
    from .traffic import ROOT, lanes
else:
    from traffic import ROOT, lanes

MAP = ROOT / "godot/map"


def xy(p):
    return (round(p.real, 4), round(-p.imag, 4))


def streets(roads):
    graph = defaultdict(dict)
    travel = set()
    for road in roads:
        tags = road["tags"]
        # Include public side roads when reserving space for turns and stop bars.
        if tags["highway"] in ("road", "service", "living_street"):
            road = dict(road, tags=dict(tags, highway="unclassified"))
        for a, b, *_ in lanes([road]):
            graph[a][b] = graph[b][a] = road["width_m"]
            travel.add((a, b))
    return graph, travel


def crossings(graph, junctions):
    for center in junctions:
        arms = graph[center]
        radius = max(arms.values()) / 2
        for neighbor, width in arms.items():
            # Follow the next bend rather than projecting paint off the edge of a short segment.
            prev, at = center, neighbor
            path = [xy(center), xy(neighbor)]
            length = abs(at - prev)
            while length < 25 and len(graph[at]) == 2:
                prev, at = at, next(n for n in graph[at] if n != prev)
                length += abs(at - prev)
                path.append(xy(at))
            room = length / 2 if at in junctions else length
            depth = min(3, width * 0.4)
            # Push crossings away from acute forks until adjacent stripes can no longer touch.
            outward = (neighbor - center) / abs(neighbor - center)
            cosine = max(((n - center) / outward).real / abs(n - center) for n in arms if n != neighbor)
            setback = radius * sqrt(max(0, 1 + cosine) / max(0.01, 1 - cosine))
            start = min(14, max(radius + 0.4, setback))
            if room < start + depth:
                # Tight shared links have no kerb between junctions. Use their outer approaches.
                if room < radius + 1.3:
                    continue
                depth = min(depth, room - radius - 0.1)
                start = room - depth - 0.1
            line = LineString(path)
            a, b = (complex(p.x, -p.y) for p in (line.interpolate(start), line.interpolate(start + depth)))
            if abs(a - b) > 1:
                yield center, neighbor, a, b, width


def junction_map(graph):
    junctions = {p: {} for p, arms in graph.items() if len(arms) >= 3}
    choices = list(crossings(graph, junctions))
    boxes = []
    for p, _, a, b, width in choices:
        arm = (b - a) / abs(b - a)
        b += 1.3 * arm  # Reserve room for the stop bar on narrow streets too.
        edge = 0.4j * arm * width
        boxes.append(Polygon([xy(a - edge), xy(a + edge), xy(b + edge), xy(b - edge)]))
    # A pair of very close junctions can share an approach. Paint the available space once.
    tree = STRtree(boxes)
    conflicts = [tree.query(box, predicate="intersects") for box in boxes]
    options = defaultdict(list)
    for i in sorted(range(len(choices)), key=lambda i: len(conflicts[i])):
        options[choices[i][0]].append(i)
    taken = set()
    for first in (True, False):
        for p in sorted(options, key=lambda p: len(options[p])):
            for i in options[p]:
                if i not in taken:
                    _, n, a, b, width = choices[i]
                    junctions[p][n] = a, b, width
                    taken.update(conflicts[i])
                    if first:
                        break
    return junctions


def controls(graph, travel, junctions, obstacles):
    # Group short links between adjoining carriageways on a single cycle.
    remaining = set(junctions)
    for center in junctions:
        if center not in remaining:
            continue
        group = [center] + [n for n in graph[center] if n in remaining and abs(n - center) < 14
                            and (n not in junctions[center] or center not in junctions[n])]
        remaining.difference_update(group)
        incoming = [(p, n) for p in group for n in graph[p] if n not in group and (n, p) in travel]
        if len(incoming) < 2 or any(n not in junctions[p] for p, n in incoming):
            continue
        axis = max(incoming, key=lambda arm: graph[arm[0]][arm[1]])
        reference = axis[0] - axis[1]
        arms, bars = [], []
        for p, n in incoming:
            a, b, width = junctions[p][n]
            direction = (a - b) / abs(b - a)
            point = b - direction * 1.1
            left = direction * 1j
            pole = point + left * (width / 2 + 0.3)
            if obstacles.query(LineString([xy(point), xy(pole)]), predicate="dwithin", distance=0.3).size:
                break
            phase = int(abs((reference / direction).real) < abs(reference) * 0.707)
            arms.append({"point": xy(point), "direction": xy(direction), "width": width, "phase": phase})
            edge = left * (width * 0.4)
            inside = left * 0.08 if (p, n) in travel else -edge
            bars.append((*xy(point + inside), *xy(point + edge), 0.35))
        if len(arms) == len(incoming) and len({a["phase"] for a in arms}) == 2:
            yield {"center": xy(sum(group) / len(group)), "arms": arms}, bars


def link_lanes(signals, lanes):
    ends = lanes[lanes[:, 3].astype(int), :2]
    vectors = ends - lanes[:, :2]
    lengths = np.linalg.norm(vectors, axis=1)
    segments = STRtree(linestrings(np.stack([lanes[:, :2], ends], axis=1)))
    for junction in signals:
        first_bar = {}
        for arm in junction["arms"]:
            # Check the full road for inbound traffic. Some approaches pinch into a single lane.
            direction = np.array(arm["direction"])
            edge = direction[::-1] * [1, -1] * (arm["width"] / 2)
            point = np.array(arm["point"])
            stop = LineString([point - edge, point + edge])
            arm["lanes"] = []
            for index in sorted(segments.query(stop, predicate="intersects")):
                alignment = vectors[index] @ direction / lengths[index]
                if alignment > 0.55:
                    distance = (point - lanes[index, :2]) @ direction / alignment
                    # Acute forks can intersect two bars in the same phase. Stop at the first.
                    if index not in first_bar or distance < first_bar[index][0]:
                        first_bar[index] = distance, arm
        for index, (distance, arm) in first_bar.items():
            arm["lanes"].append([int(index), round(float(distance), 4)])


def zebra_sites(roads, junctions):
    """Select through streets where both ends of a crossing lead to pavement."""
    eligible = set()
    for road in roads:
        tags = road["tags"]
        if (tags["highway"] in {"primary", "secondary", "tertiary", "trunk"}
                and road["width_m"] >= 6 and tags.get("bridge", "no") == "no"
                and tags.get("junction") != "roundabout"):
            eligible.update(frozenset((a, b)) for a, b, *_ in lanes([road]))
    paths = np.fromfile(MAP / "footpaths.bin", "<f4").reshape(-1, 4)
    sidewalks = STRtree(linestrings(paths[:, :2], indices=np.cumsum(paths[:, 2] == 0) - 1))
    accepted = []
    for p, arms in junctions.items():
        for n, (a, b, width) in arms.items():
            if frozenset((p, n)) not in eligible or abs(b - a) < 2.2:
                continue
            midpoint = (a + b) / 2
            edge = 1j * (b - a) / abs(b - a) * (width / 2 + 1)
            if not all(sidewalks.query(points(xy(end)), predicate="dwithin", distance=3).size
                       for end in (midpoint + edge, midpoint - edge)):
                continue
            if any(abs(midpoint - other) < 12 for other in accepted):
                continue
            accepted.append(midpoint)
            yield a, b, width


def bake():
    roads, walls = [], []
    for layer in ("extension", "bhaktapur", "lalitpur", "north", "osm"):
        data = json.loads((ROOT / f"data/processed/{layer}.json").read_text())
        walls.extend(Polygon(b["outer"], b["holes"]) for b in data["buildings"])
        if layer != "osm":
            roads.extend(data["roads"])
    graph, travel = streets(roads)
    junctions = junction_map(graph)
    paint = []
    sites = list(zebra_sites(roads, junctions))
    for a, b, width in sites:
        # Zebra blocks run parallel to travel, evenly spaced across the carriageway.
        count = round(width)
        step = 0.8j * (b - a) / abs(b - a) * width / count
        for i in range(count):
            offset = (i - (count - 1) / 2) * step
            paint.append((*xy(a + offset), *xy(b + offset), 0.43))
    signals = []
    for junction, bars in controls(graph, travel, junctions, STRtree(walls)):
        signals.append(junction)
        paint.extend(bars)
    link_lanes(signals, np.fromfile(MAP / "traffic.bin", "<f4").reshape(-1, 4))

    # Clip centre lines around crossing zones, including approaches on the next road segment.
    dashes = []
    for p, arms in graph.items():
        for q, width in arms.items():
            two_way = (p, q) in travel and (q, p) in travel
            if xy(p) >= xy(q) or width < (5 if two_way else 7):
                continue
            length = abs(q - p)
            direction = (q - p) / length
            count = round(length / 6)
            for i in range(count):
                mid = p + (i + 0.5) * (q - p) / count
                dashes.append((*xy(mid - 1.25 * direction), *xy(mid + 1.25 * direction), 0.16))
    dashed = np.asarray(dashes, dtype="<f4")
    segments = STRtree(linestrings(dashed[:, :4].reshape(-1, 2, 2)))
    limits = [max(graph[p].values()) / 2 + min(3, max(graph[p].values()) * 0.4) + 2 for p in junctions]
    _, hits = segments.query(points([xy(p) for p in junctions]), predicate="dwithin", distance=limits)
    stripes = linestrings(np.asarray(paint)[:, :4].reshape(-1, 2, 2))
    _, overlap = segments.query(stripes, predicate="dwithin", distance=0.6)
    i, j = segments.query(segments.geometries, predicate="dwithin", distance=0.18)
    dashed = np.delete(dashed, np.r_[hits, overlap, j[i < j]], axis=0)
    output = np.vstack((np.asarray(paint, dtype="<f4"), dashed))
    output.tofile(MAP / "markings.bin")
    (MAP / "junctions.json").write_text(json.dumps(signals, separators=(",", ":")) + "\n")
    print(len(junctions), "intersections,", len(sites), "zebras,", len(signals),
          "signal groups,", len(dashed), "dashes,", len(output), "stripes")


if __name__ == "__main__":
    bake()
