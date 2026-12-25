"""Keep the mapped bridge paths, splitting decks at shared street nodes."""

import json
from collections import Counter
from pathlib import Path

from shapely import LineString, STRtree, get_coordinates, get_parts, points

ROOT = Path(__file__).resolve().parents[1]
RANI = "way/169116990"  # Dedicated landmark model and collision profile.


def overhead(path, width, tree, lower):
    """Project the lower road corridor onto the deck, allowing for oblique crossings."""
    line = LineString(path)
    start, end = line.length, 0
    for i in tree.query(line, predicate="crosses"):
        street = tree.geometries[i]
        # Extend the survey line beyond both ends of a short pedestrian span.
        def extend(p, q):
            a, b = complex(*p), complex(*q)
            c = a + 25 * (a - b) / abs(a - b)
            return c.real, c.imag

        survey = LineString([extend(path[0], path[1]), *path, extend(path[-1], path[-2])])
        corridor = street.buffer(lower[i]["width_m"] * .5 + .5)
        overlap = survey.buffer(width * .5 + .65, cap_style="flat").intersection(corridor)
        for part in get_parts(overlap):
            if part.intersects(street.intersection(line)):
                distances = survey.project(points(get_coordinates(part))) - 25
                start, end = min(start, distances.min()), max(end, distances.max())
    if end > start:
        return [round(float(start), 3), round(float(end), 3)]
    return []


def spans(roads):
    lower = [r for r in roads if r["tags"].get("bridge", "no") == "no"
             and r["tags"]["highway"] not in {"footway", "path", "steps", "pedestrian", "cycleway", "construction"}]
    tree = STRtree([LineString([(x, -n) for x, n in r["line"]]) for r in lower])
    uses = Counter(tuple(p) for r in roads for p in r["line"])
    for road in roads:
        tags = road["tags"]
        if tags.get("bridge", "no") == "no" or road["id"] == RANI:
            continue
        points = road["line"]
        first = 0
        for i in range(1, len(points)):
            if i == len(points) - 1 or uses[tuple(points[i])] > 1:
                # Preserve each shared street node as a deck endpoint.
                path = [[x, -north] for x, north in points[first:i + 1]]
                yield {
                    "id": road["id"],
                    "width": road["width_m"],
                    "foot": tags["highway"] in {"footway", "steps", "pedestrian", "path"},
                    "path": path,
                    "under": overhead(path, road["width_m"], tree, lower),
                }
                first = i


def decks(roads):
    segments = list(spans(roads))
    # At a branching pedestrian overpass, continue across elevated landings.
    # Only the free ends descend to the pavement.
    links = Counter(tuple(d["path"][i]) for d in segments if d["foot"] for i in (0, -1))
    high = set()
    for d in segments:
        if d["foot"] and d["under"]:
            length = LineString(d["path"]).length
            for i, gap in ((0, d["under"][0]), (-1, length - d["under"][1])):
                node = tuple(d["path"][i])
                if gap < 11 and links[node] > 1:
                    high.add(node)
    # Include intermediate bends between two nearby elevated branches.
    for d in segments:
        if d["foot"] and LineString(d["path"]).length < 16:
            a, b = (tuple(d["path"][i]) for i in (0, -1))
            if (a in high and links[b] == 2) or (b in high and links[a] == 2):
                high.update((a, b))
    for d in segments:
        if d["foot"]:
            raised = [tuple(d["path"][i]) in high for i in (0, -1)]
            if any(raised):
                d["raised"] = raised
        yield d


if __name__ == "__main__":
    streets = []
    for area in ("extension", "bhaktapur", "lalitpur", "north"):
        streets.extend(json.loads((ROOT / f"data/processed/{area}.json").read_text())["roads"])
    baked = list(decks(streets))
    (ROOT / "godot/map/bridges.json").write_text(json.dumps(baked, separators=(",", ":")) + "\n")
    print(len({s["id"] for s in baked}), "mapped ways,", len(baked), "decks")
