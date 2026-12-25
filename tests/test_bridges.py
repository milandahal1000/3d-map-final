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
        for area in ("extension", "bhaktapur", "lalitpur", "north"):
            roads.extend(json.loads((ROOT / f"data/processed/{area}.json").read_text())["roads"])
        self.assertEqual(paths, list(decks(roads)))
        nodes = Counter(tuple(p) for road in roads for p in road["line"])
        # Clipping at a district boundary can split a way across two input files.
        mapped = {}
        for r in roads:
            if r["tags"].get("bridge", "no") == "no" or r["id"] == RANI:
                continue
            mapped.setdefault(r["id"], []).append(r)
        self.assertEqual({d["id"] for d in paths}, set(mapped))
        for key, pieces in mapped.items():
            segments = []
            for deck in paths:
                if deck["id"] != key:
                    continue
                self.assertEqual(pieces[0]["width_m"], deck["width"])
                points = [[x, -z] for x, z in deck["path"]]
                self.assertTrue(all(nodes[tuple(p)] == 1 for p in points[1:-1]), key)
                self.assertTrue(all(a != b for a, b in pairwise(points)), key)
                segments.extend(pairwise(points))
            self.assertEqual(segments, [pair for road in pieces for pair in pairwise(road["line"])], key)
