"""Offline checks for the April 2015 districts and the historical queries."""

import json
import unittest
from collections import Counter
from unittest.mock import patch

from shapely import LineString, Point, Polygon, box, prepare, union_all

from scripts import city_data, osm


class CityDataTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.data = json.loads(city_data.OUTPUT.read_text())
        cls.coverage = city_data.coverage()
        cls.bounds = cls.coverage.buffer(0.001)
        prepare(cls.bounds)

    def test_queries_cover_districts(self):
        # The queries are rectangles in longitude and latitude, before projection.
        outline = Polygon(
            [
                osm.PROJECT.transform(x + osm.X0, y + osm.Y0, direction="INVERSE")
                for x, y in self.coverage.exterior.coords
            ]
        )
        self.assertTrue(union_all([box(*t) for t in city_data.TILES]).covers(outline))
        for tile in city_data.TILES:
            self.assertIn(f'[date:"{osm.DATE}"]', city_data.query(*tile))

    def test_tile_overlap(self):
        way = {"type": "way", "id": 42, "version": 1}
        with patch.object(osm, "read", return_value=[way]):
            self.assertEqual(city_data.read()["way"], {42: way})
        with (
            patch.object(osm, "read", side_effect=[[way], [way | {"version": 2}]]),
            self.assertRaisesRegex(ValueError, "way/42"),
        ):
            city_data.read()

    @unittest.skipUnless(
        all(city_data.tile_path(*t).exists() for t in city_data.TILES), "Historical cache is local only"
    )
    def test_cached_rebuild(self):
        rebuilt = city_data.project(city_data.read(), self.coverage)
        self.assertEqual(rebuilt.keys(), self.data.keys())
        for layer, rows in rebuilt.items():
            self.assertTrue(json.loads(json.dumps(rows)) == self.data[layer], layer)

    def test_layers(self):
        counts = {"buildings": 65196, "roads": 6733, "rivers": 35, "areas": 2577, "places": 205}
        self.assertEqual({k: len(rows) for k, rows in self.data.items()}, counts)
        for layer, rows in self.data.items():
            self.assertEqual(len({r["id"] for r in rows}), counts[layer], layer)
        for place in self.data["places"]:
            self.assertTrue(place["tags"]["name"] and self.coverage.covers(Point(place["point"])))

    def test_footprints_and_areas(self):
        core = {r["id"] for r in json.loads(osm.OUTPUT.read_text())["buildings"]}
        blocks = self.data["buildings"]
        self.assertTrue(core.isdisjoint(r["id"].split("#")[0] for r in blocks))
        self.assertEqual(sum(len(r["holes"]) for r in blocks), 98)
        self.assertEqual(
            Counter(r["height_source"] for r in blocks),
            {"height_tag": 62, "levels_tag": 10293, "fallback": 54824, "building_part": 17},
        )
        for row in blocks + self.data["areas"]:
            shape = Polygon(row["outer"], row["holes"])
            self.assertTrue(shape.is_valid and shape.exterior.is_ccw, row["id"])
            self.assertFalse(any(h.is_ccw for h in shape.interiors), row["id"])
            if "height_m" in row:
                self.assertTrue(shape.area >= 6 and row["height_m"] > 0 and row["levels"] > 0, row["id"])
                shape = shape.representative_point()
            self.assertTrue(self.bounds.covers(shape), row["id"])

    def test_streets_and_waterways(self):
        for row in self.data["roads"] + self.data["rivers"]:
            line = LineString(row["line"])
            self.assertTrue(line.is_valid and self.bounds.covers(line), row["id"])
            self.assertGreater(row["width_m"], 0)
        rivers = {r["id"]: r for r in self.data["rivers"]}
        self.assertEqual(rivers["way/5209603#1"]["width_m"], 28)
        self.assertEqual(rivers["way/185751199"]["line"][-1], rivers["way/185751198"]["line"][0])
        self.assertEqual(rivers["way/270282094"]["tags"]["tunnel"], "culvert")
        self.assertEqual(rivers["way/201527126"]["tags"]["covered"], "yes")
