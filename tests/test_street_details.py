"""Check delivered street furniture in Godot coordinates, including tile edges."""
from pathlib import Path
import json
import struct
import unittest
import zlib

import numpy as np
import shapely as geo

MAP = Path(__file__).resolve().parents[1] / "godot/map"


class StreetDetails(unittest.TestCase):
    def records(self, name):
        raw = (MAP / f"stream_{name}.bin").read_bytes()
        magic, index = struct.unpack_from("<4sI", raw)
        self.assertEqual(magic, b"KTM1")
        data = []
        for x, y, offset, length, size in struct.iter_unpack("<5i", raw[index:]):
            blob = zlib.decompress(raw[offset:offset+length])
            self.assertEqual(len(blob), size)
            rows = np.frombuffer(blob, "<f4").reshape(-1, 7 if name == "utilities" else 6)
            self.assertTrue(np.all(np.floor(rows[:, :2].astype(float) / 80) == (x, y)))
            data.append(rows)
        return np.vstack(data)

    def test_wires_connect_poles(self):
        rows = self.records("utilities")
        poles = set(map(tuple, rows[:, :3]))
        self.assertEqual(len(rows), len(poles))
        self.assertTrue(set(map(tuple, rows[:, 3:6])) <= poles)
        self.assertEqual(set(rows[:, 6]), {-1, 0, 1})
        spans = np.linalg.norm(rows[:, :2] - rows[:, 3:5], axis=1)
        self.assertTrue(np.all((spans == 0) | ((spans >= 11.99) & (spans < 37.01))))
        self.assertGreater(np.count_nonzero(spans), 1000)
        for stop in [(-840, 637), (2758, 1749), (12761, 4315)]:
            nearby = rows[np.linalg.norm(rows[:, :2]-stop, axis=1) < 90]
            self.assertTrue(np.any(nearby[:, 6]))

    def test_clearance(self):
        poles = geo.points(self.records("utilities")[:, :2].astype(float))
        paths = np.fromfile(MAP / "footpaths.bin", "<f4").reshape(-1, 4)
        lanes = np.fromfile(MAP / "traffic.bin", "<f4").reshape(-1, 4)
        steps = np.stack((paths[:-1, :2], paths[1:, :2]), axis=1)
        walks = steps[paths[:-1, 2] < paths[:-1, 3]]
        drives = np.stack((lanes[:, :2], lanes[lanes[:, 3].astype(int), :2]), axis=1)
        for segments, radius in [(walks, .73), (drives, 1.64)]:
            tree = geo.STRtree(geo.linestrings(segments))
            self.assertFalse(tree.query(poles, predicate="dwithin", distance=radius).size)

    def test_destination_approaches(self):
        # A direct walk into Dattatreya Square previously grazed a pole.
        approaches = []
        for filename in ("districts.json", "bhaktapur_walks.json", "lalitpur_walks.json"):
            for row in json.loads((MAP / filename).read_text()):
                route = geo.LineString([row["spawn"][:2], row["target"][:2]])
                approaches.append(geo.LineString([route.coords[0], route.interpolate(20.)]))
        routes = geo.STRtree(approaches)
        for kind in ("utilities", "verges", "fronts"):
            centers = geo.points(self.records(kind)[:, :2].astype(float))
            self.assertFalse(routes.query(centers, predicate="dwithin", distance=1.20).size, kind)

    def test_verges(self):
        rows = self.records("verges").astype(float)
        self.assertEqual(set(rows[:, 3]), {0, 1, 2})
        self.assertTrue(np.all((rows[:, 4] >= .8) & (rows[:, 4] <= 1)))
        # Check the long axis, including the bin at the end of each bench.
        yaw = rows[:, 2]
        span = 1.18 * np.column_stack((np.cos(yaw), -np.sin(yaw)))
        axes = geo.linestrings(np.stack((rows[:, :2]-span, rows[:, :2]+span), axis=1))
        paths = np.fromfile(MAP / "footpaths.bin", "<f4").reshape(-1, 4)
        steps = np.stack((paths[:-1, :2], paths[1:, :2]), axis=1)
        walks = geo.STRtree(geo.linestrings(steps[paths[:-1, 2] < paths[:-1, 3]]))
        self.assertFalse(walks.query(axes, predicate="dwithin", distance=1.11).size)

    def test_shop_displays(self):
        rows = self.records("fronts").astype(float)
        self.assertEqual(set(map(tuple, rows[:, 4:])), {(a, b) for a in range(3) for b in range(3)})
        self.assertTrue(np.all((rows[:, 3] > .96) & (rows[:, 3] <= 1.281)))
        # Test full case width at the street-facing edge in Godot coordinates.
        yaw = rows[:, 2]
        across = np.column_stack((np.cos(yaw), -np.sin(yaw)))
        outward = np.column_stack((np.sin(yaw), np.cos(yaw)))
        extent = across * rows[:, 3, None] * 1.7
        start = rows[:, :2] + outward * .04
        end = rows[:, :2] + outward * .66
        shops = geo.polygons(np.stack((start-extent, start+extent, end+extent, end-extent), axis=1))
        paths = np.fromfile(MAP / "footpaths.bin", "<f4").reshape(-1, 4)
        steps = np.stack((paths[:-1, :2], paths[1:, :2]), axis=1)
        pavement = geo.STRtree(geo.linestrings(steps[paths[:-1, 2] < paths[:-1, 3]]))
        self.assertFalse(pavement.query(shops, predicate="dwithin", distance=.68).size)
