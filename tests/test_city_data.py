"""Offline checks for the April 2015 districts and the historical queries."""

import gzip
import json
import unittest
from collections import Counter
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

from shapely import LineString, Point, Polygon, box, prepare, union_all

from scripts import city_data, fetch_data, osm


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

    def test_valley_archive(self):
        with gzip.open(fetch_data.ARCHIVE) as stream:
            data = json.load(stream)
        self.assertEqual(data["date"], osm.DATE)
        self.assertEqual(data["bbox_wgs84"], list(fetch_data.BBOX))
        self.assertEqual(data["missing_tiles_wgs84"], [])
        for layer, size in (("roads", 13522), ("buildings", 134161)):
            self.assertEqual(len(data[layer]), size)
            self.assertEqual(len({row["id"] for row in data[layer]}), size)
        self.assertTrue(all(b["height_m"] > 0 and b["levels"] > 0 for b in data["buildings"]))
        ids = {b["id"] for b in data["buildings"]}
        for path in (osm.OUTPUT, city_data.OUTPUT, osm.OUTPUT.with_name("bhaktapur.json")):
            self.assertFalse({b["id"] for b in json.loads(path.read_text())["buildings"]} - ids)
        tower = next(b for b in data["buildings"] if b["id"] == "way/196249779")
        self.assertEqual((tower["height_m"], tower["height_source"]), (61.8, "height_tag"))

    def test_valley_cache_and_missing_area(self):
        tile, missing = fetch_data.TILES[:2]
        points = [{"lon": x, "lat": y} for x, y in box(85.29, 27.70, 85.2901, 27.7001).exterior.coords]
        building = {
            "type": "way",
            "id": 100,
            "timestamp": osm.DATE,
            "nodes": [1, 2, 3, 4, 1],
            "geometry": points,
            "tags": {"building": "yes", "building:levels": "2"},
        }
        road = building | {"id": 101, "nodes": [1, 2], "geometry": points[:2], "tags": {"highway": "service"}}
        with (
            TemporaryDirectory() as folder,
            patch.object(city_data, "RAW", Path(folder)),
            patch.object(fetch_data, "TILES", (tile, missing)),
            patch.object(osm.requests, "get", side_effect=AssertionError("offline network request")),
        ):
            osm.save(
                city_data.tile_path(*tile), {"query": city_data.query(*tile), "elements": [building, road]}
            )
            data, gaps = fetch_data.download(offline=True)
            result = fetch_data.project(data, gaps)
            self.assertEqual(result["missing_tiles_wgs84"], [missing])
            self.assertEqual(result["roads"][0]["id"], "way/101")
            self.assertEqual(result["buildings"][0]["levels"], 2)
            osm.save(city_data.tile_path(*missing), {"query": city_data.query(*missing), "elements": [road]})
            complete, gaps = fetch_data.download(offline=True)
            self.assertEqual(gaps, [])
            self.assertEqual(len(complete["way"]), 2)
            osm.save(city_data.tile_path(*missing), {"query": "wrong date", "elements": [road]})
            with self.assertRaisesRegex(ValueError, "Invalid historical cache"):
                fetch_data.download(offline=True)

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
            {
                "height_tag": 62,
                "levels_tag": 10293,
                "fallback": 54457,
                "building_part": 17,
                "profile_estimate": 367,
            },
        )
        self.assertEqual({r["levels"] for r in blocks if r["height_source"] == "fallback"}, set(range(3, 8)))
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

    def test_traffic_direction_after_clipping(self):
        tags = {"highway": "secondary", "oneway": "-1", "motor_vehicle": "no", "motorcycle": "yes"}
        way = {"nodes": [1, 2], "tags": tags | {"note": "ignored"}}
        data = {"node": {}, "way": {7: way}, "relation": {}}
        with patch.object(osm, "vertices", return_value=[(12, 2), (-2, 2)]):
            (road,) = city_data.project(data, box(0, 0, 10, 5), include_core=True)["roads"]
        self.assertEqual(road["line"], [(10, 2), (0, 2)])
        self.assertEqual(road["tags"], tags)
