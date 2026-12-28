"""Offline checks for the dated district, expanded terrain and district assets."""

import json
import unittest
import zlib

import numpy as np
from shapely import LineString, Point, Polygon, STRtree
from shapely.geometry import shape

from scripts import city_data, osm

MAP = osm.ROOT / "godot/map"
DATA = osm.OUTPUT.parent


class LalitpurTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.border = json.loads((DATA / "lalitpur_boundary.json").read_text())
        cls.district = shape(cls.border["geometry"])
        cls.data = json.loads((DATA / "lalitpur.json").read_text())
        cls.baked = json.loads((MAP / "lalitpur.json").read_text())
        cls.walks = json.loads((MAP / "lalitpur_walks.json").read_text())

    def test_coverage(self):
        self.assertEqual(self.border["properties"], {"id": "relation/4583253", "version": 13, "date": osm.DATE})
        self.assertTrue(self.district.is_valid)
        self.assertAlmostEqual(self.district.area / 1e6, 394.433, places=3)
        extra = self.district.difference(city_data.coverage())
        self.assertAlmostEqual(extra.area / 1e6, 385.577, places=3)
        index = json.loads((MAP / "lalitpur_places.json").read_text())
        self.assertEqual(Polygon([(x, -z) for x, z in index["outline"]]), self.district)
        self.assertEqual(len(index["places"]), 444)
        for name, _, x, z in index["places"].values():
            self.assertTrue(self.district.covers(Point(x, -z)), name)
        self.assertGreater(index["places"]["node/2313807716"][3], 33000)
        self.assertEqual(len(self.data["buildings"]), 13766)
        omitted = set(self.baked["omitted_buildings"])
        self.assertEqual(len(omitted), 8)
        self.assertTrue(omitted <= {b["id"] for b in self.data["buildings"]})
        self.assertEqual(sum(t[7] for t in self.baked["tiles"]) + len(omitted), len(self.data["buildings"]))
        self.assertEqual(len(self.data["roads"]), 1539)
        self.assertEqual(len(self.data["rivers"]), 74)
        original = json.loads((DATA / "extension.json").read_text())
        old = {b["id"] for b in original["buildings"]}
        self.assertFalse(old.intersection(b["id"] for b in self.data["buildings"]))
        endpoints = {tuple(p) for r in original["roads"] for p in (r["line"][0], r["line"][-1])}
        joins = endpoints.intersection(tuple(p) for r in self.data["roads"] for p in r["line"])
        self.assertGreater(len(joins), 20, "roads meet on the old boundary")

    def test_heights(self):
        grid = self.baked["grid"]
        east, south = np.asarray(grid["east"]), np.asarray(grid["south"])
        y = np.fromfile(MAP / "lalitpur_heights.bin", "<f4").reshape(len(south), len(east))
        self.assertTrue(np.isfinite(y).all())
        self.assertTrue((np.diff(south) > 0).all() and (np.diff(east) > 0).all())
        x, z, w, h = grid["region"]
        self.assertGreater(y[np.ix_((south >= z) & (south <= z + h), (east >= x) & (east <= x + w))].max(), 1400)
        old = json.loads((MAP / "city.json").read_text())["grid"]
        i = old["start"]
        xs = np.searchsorted(east, old["east"][i:-i])
        zs = np.searchsorted(south, old["south"][i:-i])
        np.testing.assert_allclose(y[np.ix_(zs, xs)], np.asarray(old["y"])[i:-i, i:-i], atol=.0001)

    def test_walks(self):
        w, h = self.baked["mask_size"]
        raw = zlib.decompress((MAP / "lalitpur_blocked.bin").read_bytes())
        blocked = np.unpackbits(np.frombuffer(raw, "u1")).reshape(h, -1)
        west, top, width, height = self.baked["grid"]["region"]
        roads = STRtree([LineString(r["line"]) for r in self.data["roads"]])
        places = {r["id"] for r in self.data["places"]}
        streets = self.baked["streets"]
        side = streets["step"] + streets["pad"] * 2
        masks = (MAP / "lalitpur_streets.bin").read_bytes()
        self.assertEqual(len(self.walks), 12)
        for stop in self.walks:
            x, z, _ = stop["spawn"]
            self.assertIn(stop["osm_id"], places)
            self.assertTrue(stop["name_en"] and stop["name_ne"] and stop["description_ne"])
            self.assertFalse(blocked[int((z - top) / height * h), int((x - west) / width * w)], stop["id"])
            p = Point(x, -z)
            self.assertTrue(self.district.contains(p))
            self.assertLess(p.distance(roads.geometries[roads.nearest(p)]), .02)
            i, j = int(x // streets["step"]), int(z // streets["step"])
            offset, length = streets["tiles"][f"{i},{j}"]
            pixels = np.frombuffer(zlib.decompress(masks[offset:offset + length]), "u1").reshape(side, side)
            u = int(x - i * streets["step"] + streets["pad"])
            v = int(z - j * streets["step"] + streets["pad"])
            self.assertGreater(pixels[v, u], 180, stop["id"])

    def test_vegetation(self):
        west, top, width, depth = self.baked["grid"]["region"]
        mask = zlib.decompress((MAP / "lalitpur_trees.bin").read_bytes())
        stride = (width + 63) // 64
        rows = (depth + 7) // 8
        self.assertEqual(len(mask), stride * rows)
        trees = np.unpackbits(np.frombuffer(mask, "u1")).reshape(rows, stride * 8)
        self.assertTrue(trees[-400:].any(), "southern hill planting")
        for stop in self.walks:
            x, z, _ = stop["spawn"]
            self.assertFalse(trees[int((z - top) / 8), int((x - west) / 8)], stop["id"])
