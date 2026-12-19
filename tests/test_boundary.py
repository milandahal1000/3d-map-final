"""Check the Phase 3 boundary and the dated Overpass cache interface offline."""

import json
import unittest

from shapely import Point, set_precision
from shapely.geometry import shape

from scripts import boundary, osm


class BoundaryTest(unittest.TestCase):
    def test_city_and_ring(self):
        data = json.loads(boundary.OUTPUT.read_text())
        regions = {f["properties"]["id"]: shape(f["geometry"]) for f in data["features"]}
        ring, city, old, coverage = (regions[k] for k in ("ring", "kmc", "phase3", "coverage"))
        self.assertTrue(set_precision(city.intersection(ring), 0.001).equals(old))
        self.assertTrue(set_precision(city.union(ring), 0.001).equals(coverage))
        self.assertTrue(coverage.buffer(0.001).covers(old))
        self.assertTrue(coverage.covers(osm.BOUNDS))
        self.assertAlmostEqual(old.area / 1e6, 33.983, places=3)
        self.assertAlmostEqual(coverage.area / 1e6, 60.476, places=3)
        self.assertAlmostEqual(ring.length / 1e3, 27.384, places=3)
        # Patan lies inside H16 but outside Kathmandu, Boudha vice versa.
        for lon, lat, inside in [(85.324, 27.674, ring), (85.359, 27.723, city)]:
            point = Point(osm.local({"lon": lon, "lat": lat}))
            self.assertTrue(inside.contains(point))
            self.assertFalse(old.contains(point))
            self.assertTrue(coverage.contains(point))

    def test_untrusted_query(self):
        data = {"query": "rel(id:4583125,4659866);out geom;", "elements": []}
        with self.assertRaisesRegex(ValueError, "date"):
            osm.validate(data, data["query"])
        with self.assertRaisesRegex(ValueError, "both"):
            boundary.build([])

    @unittest.skipUnless(boundary.RAW.exists(), "Historical cache is local only")
    def test_cached_boundary(self):
        rows = osm.read(boundary.RAW, boundary.QUERY)
        self.assertEqual(
            json.loads(json.dumps(boundary.build(rows))), json.loads(boundary.OUTPUT.read_text())
        )
        rows[0]["members"][0]["geometry"].pop()
        with self.assertRaisesRegex(ValueError, "linework"):
            boundary.build(rows)
