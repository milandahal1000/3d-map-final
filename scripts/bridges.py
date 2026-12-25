"""Keep the mapped bridge paths, splitting decks at shared street nodes."""

import json
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RANI = "way/169116990"  # Dedicated landmark model and collision profile.


def decks(roads):
    uses = Counter(tuple(p) for r in roads for p in r["line"])
    for road in roads:
        tags = road["tags"]
        if tags.get("bridge", "no") == "no" or road["id"] == RANI:
            continue
        points = road["line"]
        first = 0
        for i in range(1, len(points)):
            if i == len(points) - 1 or uses[tuple(points[i])] > 1:
                # Both ends meet the terrain, including side streets partway over a bridge.
                yield {
                    "id": road["id"],
                    "width": road["width_m"],
                    "foot": tags["highway"] in {"footway", "steps", "pedestrian", "path"},
                    "path": [[x, -north] for x, north in points[first:i + 1]],
                }
                first = i


if __name__ == "__main__":
    streets = []
    for area in ("extension", "bhaktapur", "lalitpur"):
        streets.extend(json.loads((ROOT / f"data/processed/{area}.json").read_text())["roads"])
    spans = list(decks(streets))
    (ROOT / "godot/map/bridges.json").write_text(json.dumps(spans, separators=(",", ":")) + "\n")
    print(len({s["id"] for s in spans}), "mapped ways,", len(spans), "decks")
