"""Offline geometry and placement checks for the two rebuilt landmarks."""

import json
import unittest

import numpy as np
import trimesh

from scripts import osm

GODOT = osm.ROOT / "godot"


class RebuiltTest(unittest.TestCase):
    def test_meshes(self):
        for name, half_width, bottom, top in [
            ("dharahara_today", 13.5, -0.55, 82.0),
            ("dharahara_memorial", 11.2, -0.50, 17.91),
            ("kasthamandap_today", 10.93, -0.46, 17.20),
        ]:
            with self.subTest(name=name):
                scene = trimesh.load_scene(GODOT / "models" / f"{name}.glb", process=False)
                np.testing.assert_allclose(
                    scene.bounds,
                    [[-half_width, bottom, -half_width], [half_width, top, half_width]],
                    atol=0.01,
                )
                self.assertTrue(all(np.isfinite(m.vertices).all() for m in scene.geometry.values()))
                self.assertLess(len(scene.triangles), 150_000)

    def test_tower_position(self):
        sites = json.loads((GODOT / "map/landmarks.json").read_text())
        origin = osm.local(next(site for site in sites if site["id"] == "dharahara"))
        # Apply the separation of OSM nodes 3498367331 and 11622074774 to the 2015 map.
        remains = osm.local({"lat": 27.7006092, "lon": 85.3118687})
        tower = osm.local({"lat": 27.7005446, "lon": 85.3121691})
        east, north = origin + np.subtract(tower, remains)
        np.testing.assert_allclose([east, -north], [552.30, 378.42], atol=0.02)
