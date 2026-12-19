"""Check the mapped layers above plinths at the heritage sites and Pashupatinath."""

import json
import unittest
from itertools import pairwise

from shapely import Polygon

from scripts import building_parts, osm


class BuildingPartsTest(unittest.TestCase):
    def test_baked_parts(self):
        city = json.loads((osm.ROOT / "godot/map/city.json").read_text())
        buildings = city["district_details"] + [b for p in city["valley"].values() for b in p["buildings"]]
        roofs = [b for b in city["district_details"] if "roof_shape" in b]
        self.assertEqual(sum(b["roof_shape"] == "pyramidal" for b in roofs), 21)
        self.assertEqual(sum(b["roof_shape"] == "dome" for b in roofs), 2)
        for b in roofs:
            polygon = Polygon(b["outer"], b["holes"])
            self.assertTrue(polygon.equals(polygon.convex_hull))
            self.assertTrue(5 <= b["height_m"] <= 12)
        rows = {b["id"]: b for b in buildings if "parts" in b}
        self.assertEqual(rows.keys(), building_parts.PARTS.keys())
        self.assertEqual(sum(len(b["parts"]) for b in rows.values()), 92)
        self.assertEqual(rows["way/263452419"]["height_m"], 22.5)
        self.assertEqual(rows["way/85470341"]["height_m"], 30)
        self.assertEqual(rows["way/120443315"]["height_m"], 19)
        for key, b in rows.items():
            outline = Polygon(b["outer"]).buffer(0.3)
            height = b["base_m"]
            for part in b["parts"]:
                ring = part["outer"]
                shape = Polygon(ring)
                self.assertTrue(shape.is_valid and shape.exterior.is_ccw and outline.covers(shape), key)
                self.assertTrue(all(a != d for a, d in pairwise(ring)), key)
                indices = part["faces"]
                self.assertEqual(len(indices) % 3, 0)
                area = sum(
                    Polygon([ring[j] for j in indices[i : i + 3]]).area for i in range(0, len(indices), 3)
                )
                self.assertAlmostEqual(area, shape.area, places=5, msg=key)
                profile = part["profile"]
                self.assertLessEqual(profile[0][0], height, key)
                self.assertTrue(all(a[0] <= d[0] and a != d for a, d in pairwise(profile)), key)
                self.assertTrue(all(0 < scale <= 1 for _, scale in profile), key)
                self.assertRegex(part["color"], r"^#?[a-fA-F0-9]{6}$")
                height = max(height, profile[-1][0])
            self.assertEqual(height, b["height_m"], key)
