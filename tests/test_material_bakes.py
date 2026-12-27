"""Check the shader data without requiring CUDA or a full game import."""

from pathlib import Path
import unittest

import numpy as np
from PIL import Image

MAP = Path(__file__).resolve().parents[1] / "godot/map"


class MaterialBakes(unittest.TestCase):
    def packed_texture(self, name, size):
        path = MAP / (name + ".png")
        with Image.open(path) as image:
            self.assertEqual(image.size, size)
            self.assertEqual(image.mode, "RGBA")
            data = np.asarray(image, dtype=np.float32)
        settings = path.with_suffix(".png.import").read_text()
        self.assertIn("process/fix_alpha_border=false", settings)
        self.assertIn("compress/mode=0", settings)
        self.assertTrue((data.std(axis=(0, 1)) > 3).all())
        return data

    def test_street_surfaces(self):
        for name in ("asphalt", "masonry"):
            with self.subTest(name=name):
                data = self.packed_texture(name, (1024, 1024))
                # A repeating height field cannot have a net slope on either axis.
                np.testing.assert_allclose(data[:, :, :2].mean((0, 1), dtype=np.float64), 127.5, atol=.1)
                for axis in (0, 1):
                    edge = np.abs(data.take(0, axis=axis) - data.take(-1, axis=axis))
                    typical = np.abs(np.diff(data, axis=axis))
                    # The top edge of the brick tile intentionally falls on a mortar joint.
                    self.assertLess(edge.mean(), typical.mean() * 2)

    def test_sky_directions(self):
        sky = self.packed_texture("valley_sky", (2048, 512))
        self.assertTrue((sky[:, :, 1:] <= sky[:, :, :1]).all())
        self.assertTrue((sky[-1] == 0).all())
        self.assertGreater(np.abs(sky[:, :, 1] - sky[:, :, 3]).mean(), 5.)
        north = np.abs(sky[:, 0] - sky[:, -1]).mean()
        self.assertLess(north, np.abs(np.diff(sky, axis=1)).mean() * 2.)
