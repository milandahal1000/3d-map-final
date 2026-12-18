"""Local checks for the 1 April 2015 map. No network calls."""

import json
import unittest

from shapely import LineString, Point, Polygon

from scripts import osm


class MapTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.data = json.loads(osm.OUTPUT.read_text())
        cls.features = {f["id"]: f for layer in cls.data.values() for f in layer}

    def test_snapshot(self):
        element = {"type": "way", "id": 42, "timestamp": osm.DATE}
        source = {"query": osm.QUERY, "elements": [element]}
        osm.validate(source)
        for change in (
            {"remark": "timeout"},
            {"query": "no date"},
            {"elements": [element, element]},
            {"elements": [element | {"timestamp": "2015-04-01T00:00:01Z"}]},
        ):
            with self.assertRaises(ValueError):
                osm.validate(source | change)

    @unittest.skipUnless(osm.RAW.exists(), "Historical cache is local only")
    def test_cached_rebuild(self):
        rebuilt = osm.project(osm.read())
        self.assertEqual(json.loads(json.dumps(rebuilt)), self.data)

    def test_position_and_scale(self):
        self.assertEqual(osm.local({"lon": 85.3066, "lat": 27.7039}), (0, 0))
        tower = self.features["way/196249779"]
        self.assertLess(Polygon(tower["outer"]).centroid.distance(Point(522.77, -370.86)), 0.05)
        self.assertEqual((tower["height_m"], tower["height_source"]), (61.8, "height_tag"))
        self.assertEqual(self.features["way/183562980"]["height_m"], 21.5)
        self.assertEqual(len(self.features["relation/2678582"]["holes"]), 9)
        self.assertEqual(len(self.features["relation/2688997"]["holes"]), 1)
        self.assertNotIn("way/111984923", self.features)
        self.assertEqual(self.features["way/218439407"]["width_m"], 4)

    def test_geometry(self):
        self.assertEqual(len(self.features), sum(map(len, self.data.values())))
        for f in self.data["buildings"] + self.data["areas"]:
            shape = Polygon(f["outer"], f["holes"])
            self.assertTrue(shape.is_valid and shape.exterior.is_ccw, f["id"])
            self.assertFalse(any(ring.is_ccw for ring in shape.interiors))
            if "height_m" in f:
                self.assertGreaterEqual(shape.area, 6)
                self.assertGreater(f["height_m"], 0)
                self.assertTrue(set(f["party_wall_edges"]).isdisjoint(f["street_facing_edges"]))
        for road in self.data["roads"]:
            self.assertGreater(road["width_m"], 0)
            self.assertTrue(osm.BOUNDS.buffer(0.001).covers(LineString(road["line"])))

    def test_neighbour_snap_and_frontage(self):
        records = [{"id": f"way/{i}", "tags": {"building": "yes"}} for i in (1, 2)]
        shapes = [osm.box(0, 0, 5, 8), osm.box(5.2, 0, 10, 8)]
        osm.prepare_buildings(records, shapes, [{"line": [[-5, -2], [15, -2]], "width_m": 2}])
        self.assertTrue(shapes[0].touches(shapes[1]))
        for building in records:
            self.assertEqual(len(building["party_wall_edges"]), 1)
            self.assertEqual(len(building["street_facing_edges"]), 1)
