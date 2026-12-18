"""Check the baked map, including the north-to-negative-Z conversion."""

import ast
import json
import unittest

import numpy as np
from PIL import Image
from shapely import LineString, Point, Polygon, STRtree

from scripts.osm import OUTPUT, ROOT, X0, Y0

MAP = ROOT / "godot/map"


def godot_table(script, name):
    # Placement tables contain only string keys and flat literal arrays.
    source = (MAP.parent / script).read_text().split(f"const {name} = ", 1)[1]
    return ast.literal_eval(source[: source.index("}") + 1])


class TerrainTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.city = json.loads((MAP / "city.json").read_text())
        cls.osm = json.loads(OUTPUT.read_text())
        cls.grid = cls.city["grid"]
        cls.x, cls.z, cls.y = (np.asarray(cls.grid[k]) for k in ("east", "south", "y"))
        cls.shapes = {b["id"]: Polygon(b["outer"], b["holes"]) for b in cls.city["buildings"]}

    def test_projected_floor(self):
        meta = json.loads((OUTPUT.parent / "terrain_meta.json").read_text())
        self.assertEqual(meta["crs"], "EPSG:32645")
        np.testing.assert_allclose(meta["origin_utm"], [X0, Y0], rtol=0, atol=0.001)
        self.assertEqual(self.y.shape, (len(self.z), len(self.x)))
        self.assertTrue(np.isfinite(self.y).all())
        self.assertTrue((np.diff(self.x) > 0).all() and (np.diff(self.z) > 0).all())
        start = self.grid["start"]
        x, z = self.x[start:-start], self.z[start:-start]
        left, top, width, depth = self.grid["bounds"]
        step = self.grid["step"]
        np.testing.assert_array_equal(x, np.arange(left, left + width + 1, step))
        np.testing.assert_array_equal(z, np.arange(top, top + depth + 1, step))
        self.assertEqual(self.y[self.z == 0, self.x == 0].item(), 0)
        self.assertAlmostEqual(self.grid["origin_height_m"], 1302.22, places=1)

        # Independently locate the runtime floor in the north-first UInt16 DEM.
        size = meta["size"]
        raw = np.fromfile(OUTPUT.parent / "terrain.raw", dtype="<u2").reshape(size, size)
        west, north = meta["northwest_sample_utm"]
        cols = np.rint((X0 + x - west) / meta["step_m"]).astype(int)
        rows = np.rint((north - Y0 + z) / meta["step_m"]).astype(int)
        quantum = (meta["maxH"] - meta["minH"]) / 65535
        heights = raw[np.ix_(rows, cols)] * quantum + meta["minH"]
        floor = self.y[start:-start, start:-start] + self.grid["origin_height_m"]
        np.testing.assert_allclose(floor, heights, rtol=0, atol=quantum / 2 + 0.001)

    def test_roofs_and_courtyards(self):
        source = {b["id"]: b for b in self.osm["buildings"]}
        self.assertEqual(source.keys(), self.shapes.keys())
        for b in self.city["buildings"]:
            key = b["id"]
            self.assertEqual(b["class"], source[key]["class"])
            self.assertEqual(b["height_m"], source[key]["height_m"])
            vertices = np.vstack([ring[:-1] for ring in [b["outer"], *b["holes"]]])
            faces = np.asarray(b["roof_faces"]).reshape(-1, 3)
            self.assertTrue((faces >= 0).all() and (faces < len(vertices)).all(), key)
            origin, second, third = vertices[faces].transpose(1, 0, 2)
            u, v = second - origin, third - origin
            areas = (u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0]) / 2
            self.assertTrue((areas > 0).all(), key)
            self.assertAlmostEqual(areas.sum(), self.shapes[key].area, places=6, msg=key)

    def test_cover_orientation(self):
        left, top, width, depth = self.grid["bounds"]
        with Image.open(MAP / "cover.png") as cover:
            self.assertEqual(cover.size, (2 * width, 2 * depth))
            for x, z, rgb in [(870, -420, (0, 0, 255)), (840, 341, (0, 255, 0)), (-51, -12, (255, 0, 0))]:
                self.assertEqual(cover.getpixel((2 * (x - left), 2 * (z - top))), rgb)
        self.assertTrue(Polygon(self.city["water"]["way/21565774"]).contains(Point(870, 420)))

    def test_terrain_cuts_and_playable_extent(self):
        pins = godot_table("city.gd", "PINS")
        self.assertEqual({c["site"] for c in self.grid["cuts"]}, {"sundhara", "rani_pokhari"})
        for cut in self.grid["cuts"]:
            points = np.array(cut["rim"])
            rim = Polygon(points[:4], [points[4:]])
            self.assertTrue(rim.is_valid)
            faces = points[np.array(cut["faces"]).reshape(-1, 3)]
            self.assertAlmostEqual(sum(Polygon(f).area for f in faces), rim.area, places=5)
            self.assertTrue(all(Polygon(f).exterior.is_ccw for f in faces))
            (x1, z1), (x2, z2) = points[[0, 2]]
            patch = self.y[np.ix_((self.z >= z1) & (self.z <= z2), (self.x >= x1) & (self.x <= x2))]
            self.assertEqual(np.ptp(patch), 0)
            x, n, *_ = pins[cut["site"]]
            opening = Polygon(points[4:])
            self.assertTrue(opening.contains(Point(x, -n)))
            if cut["site"] == "sundhara":
                self.assertAlmostEqual(opening.area, 26 * 26)
            else:
                self.assertEqual(
                    opening, Polygon([(u, -v) for u, v in self.city["water"]["way/21565774"][:-1]])
                )
        left, top, w, h = self.grid["bounds"]
        for building in self.shapes.values():
            x1, n1, x2, n2 = building.bounds
            self.assertTrue(left <= x1 <= x2 <= left + w and top <= -n2 <= -n1 <= top + h)
        self.assertEqual(
            set(self.city["water"]),
            {a["id"] for a in self.osm["areas"] if a["tags"].get("natural") == "water"},
        )
        self.assertEqual(
            self.city["bridge"], next(r["line"] for r in self.osm["roads"] if r["id"] == "way/169116990")
        )

    def test_landmark_views_and_walk(self):
        footprints = STRtree(list(self.shapes.values()))
        ids = list(self.shapes)
        canopies = STRtree([Point(x, n).buffer(0.38 * h) for x, n, h in self.city["trees"]])
        spawns = godot_table("main.gd", "SPAWNS")
        pins = godot_table("city.gd", "PINS")
        walks = {site["id"]: site for site in json.loads((MAP / "walks.json").read_text())}
        self.assertEqual(walks.keys(), {"asan", "indra_chowk", "thamel", "ratna_park", "tundikhel"})
        self.assertEqual(spawns.keys(), pins.keys() | walks.keys())
        self.assertEqual(len(pins), 14)
        ids_on_map = {it["id"] for layer in self.osm.values() for it in layer}
        west, south, east, north = self.grid["extent"]
        for name, stop in walks.items():
            x, z, _ = spawns[name]
            self.assertTrue(west + 10 < x < east - 10 and south + 10 < -z < north - 10)
            self.assertIn(stop["osm_id"], ids_on_map)
            self.assertTrue(
                stop["name_en"] and stop["name_ne"] and stop["description_ne"] and stop["description_en"]
            )
            self.assertFalse(footprints.query(Point(x, -z), predicate="dwithin", distance=1).size, name)
            u, v = stop["target"]
            ray = LineString([(x, -z), (u, -v)])
            self.assertFalse(canopies.query(ray, predicate="intersects").size, name)
            self.assertFalse(footprints.query(ray, predicate="intersects").size, name)
        facades = {"hanuman_dhoka": (54, 65), "gaddi_baithak": (25, 6)}
        for name in pins:
            x, z, _ = spawns[name]
            target = facades.get(name, pins[name][:2])
            ray = LineString([(x, -z), target])
            self.assertFalse(footprints.query(Point(x, -z), predicate="dwithin", distance=1).size, name)
            self.assertFalse(canopies.query(ray, predicate="intersects").size, name)
            hits = {ids[i] for i in footprints.query(ray, predicate="intersects")}
            visible = {
                "dharahara": {"way/196249779", "way/257438046"},
                "basantapur_tower": {"relation/2678582"},
                "kal_bhairav": set(),
                "sundhara": set(),
            }.get(name, {pins[name][4]})
            self.assertEqual(hits, visible, name)

        route = LineString([(x, -z) for x, z, _ in (spawns["kasthamandap"], spawns["maju_dega"])])
        street = next(r for r in self.osm["roads"] if r["id"] == "way/218439407")
        self.assertTrue(LineString(street["line"]).buffer(street["width_m"] / 2).covers(route))
        # A pedestrian can follow the square to Indra Chowk and stay left through the narrow turn to Asan.
        for section in [
            LineString(street["line"][12:37]),
            LineString(street["line"][36:43]).offset_curve(0.75),
        ]:
            self.assertFalse(footprints.query(section, predicate="dwithin", distance=0.32).size)
        self.assertGreater(route.distance(footprints.geometries[footprints.nearest(route)]), 1.5)
        patch = self.y[np.ix_((self.z >= -20) & (self.z <= -10), (self.x >= -60) & (self.x <= -30))]
        self.assertTrue((patch == 0).all())
