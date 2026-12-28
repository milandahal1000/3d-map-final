"""Check NPC route continuity, clearance and proximity to all walk starts."""

import ast
import json
import unittest

import numpy as np
from shapely import LineString, Point, Polygon, STRtree, box, linestrings
from shapely.affinity import rotate, translate

from scripts.footpaths import FOOT, MAP, MIN_LENGTH, ROOT


class FootpathsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.rows = np.fromfile(MAP / "footpaths.bin", "<f4").reshape(-1, 4)
        cls.paths = linestrings(cls.rows[:, :2], indices=np.cumsum(cls.rows[:, 2] == 0) - 1)
        cls.city = json.loads((MAP / "city.json").read_text())

    def test_distances(self):
        data = self.rows
        self.assertTrue(np.isfinite(data).all())
        self.assertTrue((data[:, 3] >= MIN_LENGTH).all())
        ends = data[:, 2] == data[:, 3]
        np.testing.assert_array_equal(ends, np.roll(data[:, 2] == 0, -1))
        segments = np.diff(data, axis=0)[~ends[:-1]]
        self.assertTrue((segments[:, 3] == 0).all())
        self.assertTrue((segments[:, 2] > 0).all())
        np.testing.assert_allclose(segments[:, 2], np.linalg.norm(segments[:, :2], axis=1), atol=.002)

    def test_coverage(self):
        source = (MAP.parent / "main.gd").read_text().split("const SPAWNS = ", 1)[1]
        stops = ast.literal_eval(source[:source.index("}") + 1])
        for name in ("districts", "bhaktapur_walks", "lalitpur_walks"):
            stops.update({s["id"]: s["spawn"] for s in json.loads((MAP / f"{name}.json").read_text())})
        stops.update({k: v["spawn"] for k, v in self.city["valley"].items()})
        self.assertEqual(len(stops), 54)
        paths = STRtree(self.paths)
        for name, (x, z, _) in stops.items():
            self.assertTrue(paths.query(Point(x, z), predicate="dwithin", distance=45).size, name)

    def test_parked_bike_clearance(self):
        source = (MAP.parent / "markets.gd").read_text().split("const PARKING = ", 1)[1]
        spaces = ast.literal_eval(source[:source.index("\n]") + 2])
        # Model the actual oriented colliders in the XZ plane. Godot turns
        # clockwise around +Y when viewed in these coordinates.
        bike = box(-.4, -.975, .4, .975)
        parked = [translate(rotate(bike, -yaw), x, z) for x, z, yaw in spaces]
        paths = STRtree(self.paths)
        lanes = np.fromfile(MAP / "traffic.bin", "<f4").reshape(-1, 4)
        segments = linestrings(np.stack([lanes[:, :2], lanes[lanes[:, 3].astype(int), :2]], axis=1))
        roads = STRtree(segments)
        for i, footprint in enumerate(parked):
            with self.subTest(spot=i):
                self.assertGreater(footprint.distance(self.paths[paths.nearest(footprint)]), .65)
                for j in roads.query(footprint, predicate="dwithin", distance=1.45):
                    speed = lanes[j, 2]
                    half_width = .4 if speed == 4 else .94 if speed < 8 else 1.2
                    self.assertGreater(footprint.distance(segments[j]), half_width + .2)
                self.assertFalse(any(footprint.intersects(other) for other in parked[:i]))

    def test_plinth_clearance(self):
        # The steps and bell platform extend beyond the Vatsala wall polygon.
        x, y, yaw, *_ = self.city["valley"]["bhaktapur"]["pin"]
        base = box(-4.8, -4.8, 4.8, 4.8).union(box(-4, -10.6, 4, -4.8)).union(box(-5.1, -.68, -4.8, .68))
        temple = translate(rotate(base, -yaw, origin=(0, 0)), x, -y)
        paths = STRtree(self.paths)
        self.assertGreater(temple.distance(self.paths[paths.nearest(temple)]), 1.2)
        source = (MAP.parent / "markets.gd").read_text().split("const ASAN_SHRINES = ", 1)[1]
        for x, z, width, _ in ast.literal_eval(source.splitlines()[0]):
            r = width * .5
            plinth = box(x-r, z-r, x+r, z+r)
            self.assertGreater(plinth.distance(self.paths[paths.nearest(plinth)]), 1.1)

    def test_carriageways(self):
        tree = STRtree(self.paths)
        for name in ("extension", "bhaktapur", "lalitpur", "north"):
            data = json.loads((ROOT / f"data/processed/{name}.json").read_text())
            roads = [r for r in data["roads"] if r["tags"]["highway"] not in FOOT and "tunnel" not in r["tags"]]
            lines = [LineString([(x, -n) for x, n in road["line"]]) for road in roads]
            # Includes 29 cm of sideways passing motion plus a body-width margin.
            gaps = [road["width_m"] / 2 + .57 for road in roads]
            hits, paths = tree.query(lines, predicate="dwithin", distance=gaps)
            self.assertFalse(len(hits), [(roads[i]["id"], j) for i, j in zip(hits[:8], paths[:8])])

    def test_clearance(self):
        obstacles = []
        for name in ("osm", "extension", "bhaktapur", "lalitpur", "north"):
            layer = json.loads((ROOT / f"data/processed/{name}.json").read_text())
            obstacles.extend(Polygon(b["outer"], b["holes"]) for b in layer["buildings"])
            obstacles.extend(
                Polygon(a["outer"], a["holes"])
                for a in layer["areas"]
                if a["tags"].get("natural") == "water" and a["id"] != "way/21565774"
            )
        north = linestrings(self.rows[:, :2] * [1, -1], indices=np.cumsum(self.rows[:, 2] == 0) - 1)
        self.assertFalse(STRtree(obstacles).query(north, predicate="dwithin", distance=.61).size)
        lanes = np.fromfile(MAP / "traffic.bin", "<f4").reshape(-1, 4)
        segments = linestrings(np.stack([lanes[:, :2], lanes[lanes[:, 3].astype(int), :2]], axis=1))
        gaps = np.where(lanes[:, 2] == 4, .98, 1.5)
        self.assertFalse(STRtree(self.paths).query(segments, predicate="dwithin", distance=gaps).size)
