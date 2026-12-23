"""The playable lane graph stays on permitted roads and has no broken links."""

import unittest

import numpy as np

from scripts import traffic


class TrafficTest(unittest.TestCase):
    def street(self, **tags):
        road = {"tags": {"highway": "primary"} | tags, "width_m": 10, "line": [(0, 0), (100, 0)]}
        return list(traffic.lanes([road]))

    def test_left_hand_lanes_and_one_way_streets(self):
        east, west = self.street()
        self.assertGreater(east[3].imag, 0)
        self.assertLess(west[3].imag, 0)
        self.assertEqual(self.street(oneway="yes"), [east])
        self.assertEqual(self.street(oneway="-1"), [west])
        self.assertEqual(self.street(junction="roundabout"), [east])
        self.assertEqual(self.street(junction="roundabout", oneway="no"), [east, west])

    def test_access(self):
        for highway in ("pedestrian", "steps", "footway", "cycleway", "path", "construction"):
            self.assertFalse(self.street(highway=highway))
        for key in ("access", "vehicle", "motor_vehicle", "motorcycle", "motorcar"):
            self.assertFalse(self.street(**{key: "no"}))
        self.assertFalse(self.street(access="private"))
        self.assertFalse(self.street(tunnel="yes"))

    def test_turn_clearance(self):
        road = {
            "tags": {"highway": "residential", "oneway": "yes"},
            "width_m": 4,
            "line": [(0, 0), (50, 0), (50, 50), (0, 50), (0, 0)],
        }
        # The inner corner clears both centrelines by 0.7 m, but blocks the rounded join.
        wall = {"outer": [(0.7, 0.7), (4, 0.7), (4, 4), (0.7, 4)], "holes": []}
        self.assertTrue(traffic.network([road], []).size)
        self.assertFalse(traffic.network([road], [wall]).size)

    def test_baked_lanes(self):
        rows = np.fromfile(traffic.ROOT / "godot/map/traffic.bin", "<f4").reshape(-1, 4)
        self.assertTrue(np.isfinite(rows).all())
        target = rows[:, 3].astype(int)
        np.testing.assert_array_equal(target, rows[:, 3])
        self.assertTrue(((0 <= target) & (target < len(rows))).all())
        self.assertTrue((np.linalg.norm(rows[target, :2] - rows[:, :2], axis=1) > 0).all())
        self.assertTrue((rows[target[rows[:, 2] > 4], 2] > 4).all(), "car entered a bike lane")
        for region in (rows[:, 0] > 10000, rows[:, 0] < 10000):
            self.assertTrue((rows[region, 2] > 4).any())
            self.assertTrue((rows[region, 2] == 4).any())
