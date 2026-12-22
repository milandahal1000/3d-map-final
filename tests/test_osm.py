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

    def test_old_core(self):
        pond = Polygon(self.features["way/21565774"]["outer"])
        temple = Polygon(self.features["way/112448570"]["outer"])
        bridge = LineString(self.features["way/169116990"]["line"])
        self.assertTrue(pond.contains(temple) and pond.covers(bridge))
        self.assertTrue(bridge.touches(temple) and bridge.intersects(pond.boundary))
        self.assertTrue(osm.BOUNDS.contains(pond))
        for node in ("node/724167289", "node/31019262", "node/1803523644"):
            self.assertTrue(osm.BOUNDS.contains(Point(self.features[node]["point"])))
        self.assertEqual(self.features["way/28523872"]["tags"]["leisure"], "park")
        self.assertEqual(self.features["way/70954208"]["tags"]["name"], "Sundhara")
        for field in ("way/81148059", "way/184884797"):
            self.assertEqual(self.features[field]["tags"]["surface"], "grass")

    def test_market_house_fallback_respects_structure(self):
        house = self.features["way/203433672"]
        self.assertEqual(house["class"], "newari_traditional")
        concrete = house["tags"] | {"building:structure": "concrete"}
        self.assertEqual(osm.building_class(concrete, Polygon(house["outer"])), "rcc_modern")

    def test_height_priority(self):
        def classify(key, **tags):
            building = {"id": key, "tags": {"building": "office"} | tags}
            osm.classify(building, osm.box(0, 0, 10, 15))
            return building

        tagged = classify("way/1", height="32 m", **{"building:levels": "10"})
        self.assertEqual((tagged["height_m"], tagged["height_source"]), (32, "height_tag"))
        floors = classify("way/2", height="unknown", **{"building:levels": "2"})
        self.assertEqual((floors["height_m"], floors["height_source"]), (6, "levels_tag"))
        kiosk = classify("way/3", building="roof")
        self.assertEqual(
            (kiosk["levels"], kiosk["height_m"], kiosk["height_source"]), (1, 2.5, "profile_estimate")
        )
        self.assertEqual(classify("way/4", building="roof", height="6")["height_m"], 6)
        self.assertEqual(classify("way/5", building="temple")["height_m"], 12)
        for i in range(100):
            key = f"way/{i}"
            fallback = classify(key)
            self.assertEqual(fallback["height_source"], "fallback")
            self.assertIn(fallback["levels"], range(3, 8))
            self.assertEqual(fallback["height_m"], classify(key + "#1")["height_m"])
            brick = classify(key, building="yes")
            self.assertIn(brick["levels"], range(3, 6))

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
