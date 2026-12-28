"""Check ground placement and the delivered district mesh, in projected metres."""
import unittest
import zlib

import numpy as np
import shapely as geo

from scripts import building_sites as sites, region, stream_map


class BuildingSites(unittest.TestCase):
    def test_interior_crest_and_courtyard(self):
        grid = (np.arange(5), np.arange(5), np.zeros((5, 5)))
        grid[2][2, 2] = 12.
        lot = geo.box(.1, -3.9, 3.9, -.1)
        courtyard = lot.difference(geo.box(.5, -3.5, 3.5, -.5))
        low, high = sites.terrain_range([lot, courtyard], grid)
        np.testing.assert_allclose(low, [0., 0.])
        np.testing.assert_allclose(high, [12., 0.])

    def test_diagonal_between_vertices(self):
        # Both ends are low. The highest point is on the shared diagonal.
        grid = ([0., 1.], [0., 1.], np.array([[0., 5.], [5., 0.]]))
        shape = geo.Polygon([(.1, -.1), (.9, -.9), (.9, -.8)])
        low, high = sites.terrain_range([shape], tuple(map(np.asarray, grid)))
        np.testing.assert_allclose([low[0], high[0]], [1., 5.])

    def test_split_lot_and_occupied_lot(self):
        street = geo.box(2., -12., 4., 0.)
        walk = geo.box(0., -10., 10., -8.)
        parcels = np.array([geo.box(0., -10., 10., 0.), geo.box(2.1, -5., 3.9, -3.)])
        lots = sites.cut_lots(parcels, geo.STRtree([street, walk]))
        self.assertTrue(lots[0].equals(geo.box(4., -8., 10., 0.)))
        self.assertTrue(lots[1].is_empty)

    def test_delivered_walls(self):
        # Read the same six wall vertices per face used by the collision mesh.
        grid = stream_map.heights()
        lines, clearance = sites.centerlines([])
        for name in ("city", "north", "lalitpur", "modern"):
            data = stream_map.read(name)
            prefix = "" if name == "city" else name + "_"
            tiles = data if name == "modern" else data["tiles"]
            edges = []
            with (stream_map.MAP / (prefix + "blocks.bin")).open("rb") as file:
                for tile in tiles:
                    file.seek(tile[4])
                    values = np.frombuffer(zlib.decompress(file.read(tile[5])), "<f4")
                    n = len(values) // 14
                    norm_y = values[3*n+1:6*n:3]
                    end = np.count_nonzero(norm_y == 0)
                    xyz = values[:3*end].reshape(-1, 6, 3)
                    uv = values[10*n:10*n+2*end].reshape(-1, 6, 2)
                    # V=0 is the bottom of the first habitable floor.
                    rise = xyz[:, 1, 1] - xyz[:, 0, 1]
                    floor = xyz[:, 0, 1] - rise * uv[:, 0, 1] / (uv[:, 1, 1] - uv[:, 0, 1])
                    line = xyz[:, [0, 4]][:, :, [0, 2]] * [1, -1]
                    ground = region.elevation(grid, line[:, 0])
                    self.assertTrue(np.all(xyz[:, 0, 1] < ground), name)
                    self.assertTrue(np.all(floor > ground), name)
                    edges.append(line)
            walls = geo.STRtree(geo.linestrings(np.concatenate(edges)))
            # The cut has a 15 cm tolerance for curve simplification and float32 storage.
            hit, _ = walls.query(lines, predicate="dwithin", distance=clearance - .15)
            self.assertEqual(len(hit), 0, name)
            del walls
