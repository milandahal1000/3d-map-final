"""Coverage, continuity and address lookup for the three-district play area."""

import json
import unittest
import zlib

import numpy as np
from shapely import Point, Polygon, union_all
from shapely.geometry import shape

from scripts import city_data, osm

MAP = osm.ROOT / "godot/map"


class ValleyMapTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.north = json.loads((MAP / "north.json").read_text())
        cls.plan = json.loads((MAP / "valley_map.json").read_text())
        cls.districts = json.loads(osm.OUTPUT.with_name("north_boundary.json").read_text())["features"]
        cls.districts.append(json.loads(osm.OUTPUT.with_name("lalitpur_boundary.json").read_text()))

    def test_districts(self):
        regions = [shape(f["geometry"]) for f in self.districts]
        self.assertTrue(all(shape(f["geometry"]).is_valid for f in self.districts))
        valley = union_all(regions)
        self.assertAlmostEqual(valley.area / 1e6, 928.292, places=3)
        self.assertEqual(valley.geom_type, "Polygon")
        self.assertEqual(len(self.plan["outlines"]), 3)
        for ring, district in zip(self.plan["outlines"], regions):
            self.assertTrue(Polygon([(x, -z) for x, z in ring]).equals(district))
        existing = union_all([city_data.coverage(), city_data.BHAKTAPUR, regions[2]])
        self.assertAlmostEqual(valley.difference(existing).area / 1e6, 471.839, places=3)

    def test_playable_land(self):
        data = json.loads(osm.OUTPUT.with_name("north.json").read_text())
        omitted = set(self.north["omitted_buildings"])
        self.assertEqual(len(omitted), 26)
        self.assertTrue(omitted <= {b["id"] for b in data["buildings"]})
        self.assertEqual(len(data["buildings"]), sum(t[-1] for t in self.north["tiles"]) + len(omitted))
        self.assertGreater(len(data["roads"]), 4900)
        self.assertTrue(all(p["id"] in self.plan["places"] for p in data["places"]))
        left, top, width, height = self.north["grid"]["region"]
        w, h = self.north["mask_size"]
        mask = zlib.decompress((MAP / "north_blocked.bin").read_bytes())
        stride = (w + 7) // 8
        self.assertEqual(len(mask), h * stride)
        for name in ("Sundarijal", "Nagarkot", "Changu Narayan"):
            _, _, x, z = next(p for p in self.plan["places"].values() if p[0] == name)
            i, j = int(w * (x - left) / width), int(h * (z - top) / height)
            self.assertFalse(mask[j * stride + i // 8] & (128 >> (i % 8)), name)
            self.assertTrue(any(shape(f["geometry"]).covers(Point(x, -z)) for f in self.districts))

    def test_grid(self):
        inner = json.loads((MAP / "lalitpur.json").read_text())["grid"]
        grid = self.north["grid"]
        i, j, rim = grid["insert"]
        width = len(inner["east"]) - 2 * rim
        self.assertEqual(grid["east"][i:i + width], inner["east"][rim:-rim])
        self.assertEqual(grid["south"][j:], inner["south"][rim:])
        for axis in ("east", "south"):
            self.assertTrue((np.diff(grid[axis]) > 0).all())
        samples = np.fromfile(MAP / "north_heights.bin", "<f4")
        self.assertEqual(len(samples), len(grid["east"]) * len(grid["south"]) - width * (len(grid["south"]) - j))
        self.assertTrue(np.isfinite(samples).all())

    def test_vector_tiles(self):
        rows = np.fromfile(MAP / "valley_lines.bin", "<f4").reshape(-1, 2)
        self.assertTrue(np.isfinite(rows).all())
        self.assertEqual(len(rows), sum(tile[-1] for tile in self.plan["tiles"]))
        for x, z, right, bottom, kind, start, count in self.plan["tiles"]:
            self.assertIn(kind, range(4))
            self.assertFalse(count % 2)
            local = rows[start:start + count]
            self.assertTrue(((local >= [x, z]) & (local <= [right, bottom])).all())
