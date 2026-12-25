"""Check the paint, road topology and signal linkage across all street layers."""

import json
import unittest

import numpy as np
from shapely import STRtree, linestrings, points, polygons

from scripts.markings import MAP, ROOT, streets, xy


class MarkingsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.paint = np.fromfile(MAP / "markings.bin", "<f4").reshape(-1, 5)

    def test_crossings(self):
        zebras = self.paint[self.paint[:, 4] == 0.43]
        segments = STRtree(linestrings(zebras[:, :4].reshape(-1, 2, 2)))
        for layer in ("extension", "bhaktapur", "lalitpur"):
            graph, _ = streets(json.loads((ROOT / f"data/processed/{layer}.json").read_text())["roads"])
            junctions = [xy(p) for p, arms in graph.items() if len(arms) >= 3]
            self.assertTrue(junctions)
            hit, _ = segments.query(points(junctions), predicate="dwithin", distance=14.1)
            self.assertEqual(len(np.unique(hit)), len(junctions))

    def test_paint_clearance(self):
        self.assertTrue(np.isfinite(self.paint).all())
        a, b = self.paint[:, :2], self.paint[:, 2:4]
        lateral = (a - b)[:, ::-1] * [1, -1]
        lengths = np.linalg.norm(lateral, axis=1, keepdims=True)
        self.assertTrue((lengths > 1).all())
        side = lateral * self.paint[:, 4:5] / (2 * lengths)
        stripes = polygons(np.stack([a - side, a + side, b + side, b - side], axis=1))
        i, j = STRtree(stripes).query(stripes, predicate="intersects")
        np.testing.assert_array_equal(i, j)

    def test_stops(self):
        signals = json.loads((MAP / "junctions.json").read_text())
        lanes = np.fromfile(MAP / "traffic.bin", "<f4").reshape(-1, 4)
        bars = self.paint[self.paint[:, 4] == 0.35]
        self.assertEqual(len(bars), sum(len(j["arms"]) for j in signals))
        self.assertEqual({j["center"][0] > 10000 for j in signals}, {False, True})
        stops = set()
        for junction in signals:
            self.assertEqual({arm["phase"] for arm in junction["arms"]}, {0, 1})
            for arm in junction["arms"]:
                direction = np.array(arm["direction"])
                self.assertAlmostEqual(np.linalg.norm(direction), 1, places=3)
                for index, distance in arm["lanes"]:
                    self.assertNotIn(index, stops)
                    stops.add(index)
                    lane = lanes[index]
                    step = lanes[int(lane[3]), :2] - lane[:2]
                    length = np.linalg.norm(step)
                    self.assertTrue(0 <= distance <= length)
                    self.assertGreater(step @ direction / length, 0.55)
                    gap = lane[:2] + step * (distance / length) - arm["point"]
                    self.assertLess(abs(gap @ direction), 0.003)
                    self.assertLessEqual(np.linalg.norm(gap), arm["width"] / 2 + 0.003)
        self.assertTrue(stops)
