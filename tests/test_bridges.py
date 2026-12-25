"""Verify the bridge deck bake against the playable April 2015 road layers."""

import json
import unittest
from collections import Counter
from itertools import pairwise

from scripts.bridges import RANI, ROOT, decks


class BridgesTest(unittest.TestCase):
    def test_road_links(self):
        paths = json.loads((ROOT / "godot/map/bridges.json").read_text())
        roads = []
        for area in ("extension", "bhaktapur", "lalitpur"):
            roads.extend(json.loads((ROOT / f"data/processed/{area}.json").read_text())["roads"])
        self.assertEqual(paths, list(decks(roads)))
        nodes = Counter(tuple(p) for road in roads for p in road["line"])
        mapped = {
            r["id"]: r for r in roads
            if r["tags"].get("bridge", "no") != "no" and r["id"] != RANI
        }
        self.assertEqual({d["id"] for d in paths}, set(mapped))
        for key, road in mapped.items():
            segments = []
            for deck in paths:
                if deck["id"] != key:
                    continue
                self.assertEqual(road["width_m"], deck["width"])
                points = [[x, -z] for x, z in deck["path"]]
                self.assertTrue(all(nodes[tuple(p)] == 1 for p in points[1:-1]), key)
                self.assertTrue(all(a != b for a, b in pairwise(points)), key)
                segments.extend(pairwise(points))
            self.assertEqual(segments, list(pairwise(road["line"])), key)
