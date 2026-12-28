"""Check the baked map, including the north-to-negative-Z conversion."""

import ast
import json
import unittest
import zlib

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import label
from shapely import LineString, Point, Polygon, STRtree, box, union_all

from scripts import city_data, fetch_data, osm, valley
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
        cls.east = json.loads(OUTPUT.with_name("bhaktapur.json").read_text())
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
        west, north, w, h = self.grid["surface"]
        self.assertEqual((x[0], z[0], x[-1], z[-1]), (west, north, west + w, north + h))
        for values, a, d in [(x, left, width), (z, top, depth)]:
            inside = values[(values >= a) & (values <= a + d)]
            np.testing.assert_array_equal(inside, np.arange(a, a + d + 1, step))
            self.assertTrue(set(np.diff(values)) <= {step, 2 * step, 10 * step})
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

    def test_valley_extent_and_relief(self):
        bounds = box(*fetch_data.BBOX)
        self.assertTrue(union_all([box(*tile) for tile in fetch_data.TILES]).covers(bounds))
        for lon, lat in bounds.exterior.coords:
            x, north = osm.local({"lon": lon, "lat": lat})
            self.assertTrue(self.x[0] <= x <= self.x[-1] and self.z[0] <= -north <= self.z[-1])
        # Metres above Durbar Square on the Swayambhunath summit platform.
        self.assertAlmostEqual(self.y[self.z == -1240, self.x == -1580].item(), 95.079, places=2)
        self.assertGreater(self.y.max() + self.grid["origin_height_m"], 2600)

    def test_district_meshes(self):
        offset = count = 0
        palette = set()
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
                roof = normals[:, 1] == 1
                self.assertGreaterEqual(roof.sum(), 3 * buildings)
                seeds = values[6 * n + 3 : 10 * n : 4]
                self.assertTrue(((seeds > 0) & (seeds < 1)).all())
                self.assertFalse(np.ptp(seeds.reshape(-1, 3), axis=1).any())
                roof_seeds = np.unique(seeds[roof])
                np.testing.assert_array_equal(roof_seeds, np.unique(seeds[~roof]))
                palette.update(roof_seeds)
                kinds = values[12 * n :: 2]
                self.assertTrue(np.isin(kinds[roof], [-5, -4]).all())
                self.assertTrue(np.isin(kinds[~roof], [1, 2]).all())
                # Even diagonals between a courtyard and outer ring must keep their metre scale.
                uv = values[10 * n : 12 * n].reshape(-1, 2)
                lengths = []
                for points in (xyz, uv):
                    triangles = points[roof].reshape(-1, 3, points.shape[1])
                    lengths.append(np.linalg.norm(np.roll(triangles, 1, axis=1) - triangles, axis=2))
                np.testing.assert_allclose(*lengths, atol=0.001)
                count += buildings
                offset += length
            self.assertFalse(stream.read(1))
        self.assertEqual(len(palette), 254)
        records = json.loads(city_data.OUTPUT.read_text())["buildings"] + self.east["buildings"]
        detailed = {r["id"] for p in self.city["valley"].values() for r in p["buildings"]}
        extra = {r["id"] for r in self.city["district_details"]}
        temples = {b["id"] for b in self.east["buildings"] if b["class"] == "temple_pagoda"}
        self.assertEqual(len(extra - temples), 28)
        self.assertTrue(temples <= detailed | extra)
        self.assertTrue(extra <= {r["id"] for r in records} and extra.isdisjoint(detailed))
        detailed.update(extra)
        streamed = [r for r in records if r["id"] not in detailed]
        outlines = {Polygon(r["outer"], r["holes"]).normalize() for r in streamed}
        self.assertEqual(len(streamed) - len(outlines), 32)
        omitted = set(self.city["omitted_buildings"])
        self.assertEqual(len(omitted), 107)
        self.assertTrue(omitted <= {b["id"] for b in streamed})
        self.assertEqual(count + len(omitted), len(outlines))

    def test_rooftop_tanks(self):
        detailed = self.city["buildings"] + self.city["district_details"]
        for site in self.city["valley"].values():
            detailed.extend(site["buildings"])
        sites = [b for b in detailed if "tank" in b]
        self.assertTrue(sites)
        for b in sites:
            self.assertEqual(b["class"], "rcc_modern")
            self.assertNotIn("parts", b)
            self.assertNotIn("roof_shape", b)
            x, z = b["tank"]
            self.assertTrue(Polygon(b["outer"], b["holes"]).covers(Point(x, -z).buffer(0.8)), b["id"])

        outer = np.fromfile(MAP / "tanks.bin", "<f4").reshape(-1, 3)
        self.assertGreater(len(outer), 0)
        self.assertTrue(np.isfinite(outer).all())
        records = json.loads(city_data.OUTPUT.read_text())["buildings"] + self.east["buildings"]
        roofs = STRtree([Polygon(b["outer"], b["holes"]) for b in records if b["class"] == "rcc_modern"])
        for x, _, z in outer:
            self.assertTrue(roofs.query(Point(x, -z).buffer(0.8), predicate="covered_by").size)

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
        # The estimated 28 m Bagmati channel used to spill onto the west bank here.
        for x, z in [(4189, -658), (4186, -660), (4178, -631)]:
            self.assertFalse(blocked(x, z))
        self.assertTrue(blocked(4202, -656))
        stops = json.loads((MAP / "districts.json").read_text())
        self.assertEqual(len({s["id"] for s in stops}), 13)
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

    def test_bhaktapur(self):
        left, top, width, depth = self.grid["bhaktapur"]
        self.assertEqual(box(left, -top - depth, left + width, -top), city_data.BHAKTAPUR)
        self.assertEqual(len(self.east["roads"]), 572)
        self.assertEqual(len(self.east["buildings"]), 2771)
        records = {r["id"] for layer in self.east.values() for r in layer}
        roads = STRtree([LineString(r["line"]) for r in self.east["roads"]])
        mask = Image.frombytes("1", (width, depth), zlib.decompress((MAP / "bhaktapur_blocked.bin").read_bytes()))
        with Image.open(MAP / "bhaktapur_cover.png") as cover:
            expected = cover.getchannel("B").point(lambda b: 255 if b >= 125 else 0, mode="1")
        passage = ImageDraw.Draw(expected)
        for road in self.east["roads"]:
            if road["tags"].get("bridge", "no") != "no":
                path = [(round(x - left), round(-n - top)) for x, n in road["line"]]
                passage.line(path, 0, round(road["width_m"]), joint="curve")
        np.testing.assert_array_equal(np.asarray(mask), np.asarray(expected))
        self.assertTrue(mask.getpixel((11178 - left, 3682 - top)))
        draw = ImageDraw.Draw(mask)
        for b in self.east["buildings"]:
            draw.polygon([(x - left, -n - top) for x, n in b["outer"]], 1)
        regions, _ = label(~np.asarray(mask))
        x, z, _ = self.city["valley"]["bhaktapur"]["spawn"]
        square = regions[z - top, x - left]
        self.assertNotEqual(square, 0)
        stops = json.loads((MAP / "bhaktapur_walks.json").read_text())
        self.assertEqual(len({s["id"] for s in stops}), 6)
        for stop in stops:
            x, z, _ = stop["spawn"]
            self.assertIn(stop["osm_id"], records)
            self.assertTrue(roads.query(Point(x, -z), predicate="dwithin", distance=.01).size)
            self.assertEqual(regions[int(z - top), int(x - left)], square, stop["id"])

    def test_city_connections(self):
        # Check for disconnected districts at the resolution of the walking mask.
        w, h = self.city["mask_size"]
        left, top, width, depth = self.grid["region"]

        def pixel(x, z):
            return int((x - left) * w / width), int((z - top) * h / depth)

        mask = Image.frombytes("1", (w, h), zlib.decompress((MAP / "blocked.bin").read_bytes()))
        draw = ImageDraw.Draw(mask)
        for layer in (self.osm, json.loads(city_data.OUTPUT.read_text())):
            for b in layer["buildings"]:
                draw.polygon([pixel(x, -n) for x, n in b["outer"]], 1)
        regions, _ = label(~np.asarray(mask))

        def component(spawn):
            x, z = pixel(*spawn[:2])
            return regions[z, x]

        core = component(godot_table("main.gd", "SPAWNS")["kasthamandap"])
        self.assertNotEqual(core, 0)
        for stop in json.loads((MAP / "districts.json").read_text()):
            self.assertEqual(component(stop["spawn"]), core, stop["id"])
        for name in ("patan", "swayambhunath", "boudha"):
            self.assertEqual(component(self.city["valley"][name]["spawn"]), core, name)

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

    def test_grass_and_shore_stones(self):
        west, north, w, h = self.grid["surface"]
        bits = zlib.decompress((MAP / "grass.bin").read_bytes())
        self.assertEqual(len(bits), h * ((w + 7) // 8))
        grass = Image.frombytes("1", (w, h), bits)
        # Ratna Park lawn and path share a byte. Tundikhel is grassy, the pond and river are clear.
        for x, z, lawn in [
            (855, -285, True),
            (859, -285, False),
            (840, 341, True),
            (870, -420, False),
            (4202, -656, False),
        ]:
            self.assertEqual(bool(grass.getpixel((x - west, z - north))), lawn, (x, z))

        x, z = np.frombuffer((MAP / "stones.bin").read_bytes(), dtype="<f4").reshape(-1, 2).T
        self.assertGreater(len(x), 0)
        left, top, width, depth = self.grid["region"]
        with Image.open(MAP / "regional_cover.png") as cover:
            blue = np.asarray(cover.getchannel("B"))
        u = ((x - left) * blue.shape[1] / width).astype(int)
        v = ((z - top) * blue.shape[0] / depth).astype(int)
        self.assertTrue(((0 < u) & (u < blue.shape[1] - 1) & (0 < v) & (v < blue.shape[0] - 1)).all())
        # Every cluster is on a dry cell touching a permanent channel or pond.
        self.assertTrue((blue[v, u] < 198).all())
        adjacent = np.maximum.reduce([blue[v, u - 1], blue[v, u + 1], blue[v - 1, u], blue[v + 1, u]])
        self.assertTrue((adjacent >= 198).all())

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
            {
                a["id"]
                for data in [self.osm, *json.loads(valley.OUTPUT.read_text()).values()]
                for a in data["areas"]
                if a["tags"].get("natural") == "water"
            },
        )
        self.assertEqual(
            self.city["bridge"], next(r["line"] for r in self.osm["roads"] if r["id"] == "way/169116990")
        )

    @unittest.skipUnless(
        all(city_data.tile_path(*s[0]).exists() for s in valley.SITES.values()),
        "Historical cache is local only",
    )
    def test_valley_snapshot(self):
        source = json.loads(valley.OUTPUT.read_text())
        for key in valley.SITES:
            self.assertTrue(json.loads(json.dumps(valley.build(key))) == source[key], key)

    def test_valley_sites(self):
        sites = {s["id"]: s for s in json.loads((MAP / "landmarks.json").read_text())}
        patches = self.city["valley"]
        self.assertEqual(list(patches), list(valley.SITES))
        patan = {r["id"] for r in patches["patan"]["buildings"]}
        self.assertTrue({"way/120443289", "way/120443315", "way/326482604"} <= patan)
        self.assertTrue({"way/328994791", "way/329823827"}.isdisjoint(patan))
        ids = {r["id"] for r in json.loads(city_data.OUTPUT.read_text())["buildings"]}
        for name, patch in patches.items():
            x, n, _, h, source = patch["pin"]
            site = sites[name]
            self.assertEqual((site["height_m"], site["osm_id"]), (h, source))
            np.testing.assert_allclose(osm.local(site), [x, n], atol=0.01)
            left, top, w, d = patch["bounds"]
            for values, start, length in [(self.x, left, w), (self.z, top, d)]:
                np.testing.assert_array_equal(
                    values[(values >= start) & (values <= start + length)],
                    np.arange(start, start + length + 1, 10),
                )
            u, z, _ = patch["spawn"]
            sight = LineString([(u, -z), (x, n)])
            records = patch["buildings"]
            outlines = {r["id"]: Polygon(r["outer"], r["holes"]) for r in records}
            self.assertTrue(outlines[source].contains(Point(x, n)))
            self.assertEqual({k for k, p in outlines.items() if p.intersects(sight)}, {source})
            self.assertTrue(all(p.distance(Point(u, -z)) > 1 for p in outlines.values()))
            if name != "bhaktapur":
                self.assertTrue(set(outlines) <= ids)
            else:
                self.assertTrue(set(outlines).isdisjoint(ids))
            for row in records:
                coords = np.vstack([ring[:-1] for ring in [row["outer"], *row["holes"]]])
                triangles = coords[np.asarray(row["roof_faces"]).reshape(-1, 3)]
                self.assertAlmostEqual(
                    sum(Polygon(t).area for t in triangles), outlines[row["id"]].area, places=4
                )
            floor = self.y[np.ix_(abs(self.z + n) < 18, abs(self.x - x) < 18)]
            self.assertEqual(np.ptp(floor), 0)
        east = {b["id"] for b in self.east["buildings"]}
        self.assertTrue({b["id"] for b in patches["bhaktapur"]["buildings"]} <= east)
        self.assertEqual(len(ids | east) + len(self.shapes), 72183)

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
