"""Check the baked map, including the north-to-negative-Z conversion."""

import ast
import json
import unittest
import zlib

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
        west, north, w, h = self.grid["region"]
        for values, a, d, start_at, end_at in [
            (x, left, width, west, west + w),
            (z, top, depth, north, north + h),
        ]:
            self.assertEqual((values[0], values[-1]), (start_at, end_at))
            inside = (values[:-1] >= a) & (values[:-1] < a + d)
            np.testing.assert_array_equal(np.diff(values), np.where(inside, step, 2 * step))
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

    def test_district_meshes(self):
        offset = count = 0
        with (MAP / "blocks.bin").open("rb") as stream:
            for x1, z1, x2, z2, at, length, raw, buildings in self.city["tiles"]:
                self.assertEqual(offset, at)
                values = np.frombuffer(zlib.decompress(stream.read(length)), dtype="<f4")
                self.assertEqual(values.nbytes, raw)
                self.assertEqual(values.size % (14 * 3), 0)
                self.assertTrue(np.isfinite(values).all())
                n = values.size // 14
                xyz = values[: 3 * n].reshape(-1, 3)
                normals = values[3 * n : 6 * n].reshape(-1, 3)
                np.testing.assert_allclose(np.linalg.norm(normals, axis=1), 1, atol=1e-5)
                np.testing.assert_allclose(xyz.min(axis=0)[[0, 2]], [x1, z1], atol=0.001)
                np.testing.assert_allclose(xyz.max(axis=0)[[0, 2]], [x2, z2], atol=0.001)
                self.assertGreaterEqual((normals[:, 1] == 1).sum(), 3 * buildings)
                count += buildings
                offset += length
            self.assertFalse(stream.read(1))
        self.assertEqual(count, 44911)

    def test_district_walks(self):
        data = json.loads((OUTPUT.parent / "extension.json").read_text())
        roads = STRtree([LineString(r["line"]) for r in data["roads"]])
        buildings = STRtree([Polygon(r["outer"], r["holes"]) for r in data["buildings"]])
        ids = {r["id"] for records in data.values() for r in records}
        w, h = self.city["mask_size"]
        with Image.open(MAP / "regional_cover.png") as cover:
            self.assertEqual(cover.size, (w, h))
        left, top, width, depth = self.grid["region"]
        mask = np.unpackbits(
            np.frombuffer(zlib.decompress((MAP / "blocked.bin").read_bytes()), "u1")
        ).reshape(h, -1)

        def blocked(x, z):
            return mask[int((z - top) * h / depth), int((x - left) * w / width)]

        self.assertTrue(blocked(left + 5, top + 5))
        self.assertTrue(blocked(1854, -735) and blocked(1767, -1038))
        self.assertFalse(blocked(0, 0))
        stops = json.loads((MAP / "districts.json").read_text())
        self.assertEqual(len({s["id"] for s in stops}), 8)
        for site in stops:
            name = site["id"]
            self.assertIn(site["osm_id"], ids)
            self.assertTrue(
                all(site[k] for k in ["name_en", "name_ne", "description_en", "description_ne", "sources"])
            )
            x, z, _ = site["spawn"]
            tx, tz = site["target"]
            self.assertFalse(blocked(x, z), name)
            self.assertTrue(roads.query(Point(x, -z), predicate="dwithin", distance=0.01).size, name)
            self.assertFalse(buildings.query(Point(x, -z), predicate="dwithin", distance=1).size, name)
            self.assertFalse(
                buildings.query(LineString([(x, -z), (tx, -tz)]), predicate="intersects").size, name
            )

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
