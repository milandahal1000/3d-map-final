"""Offline map caches are little-endian. Validate offsets and shared tile edges."""
from pathlib import Path
import math
import struct
import unittest
import zlib

MAP = Path(__file__).resolve().parents[1] / "godot/map"


def directory(file):
    magic, start = struct.unpack("<4sI", file.read(8))
    if magic != b"KTM1":
        raise ValueError("Unrecognised header")
    file.seek(start)
    return {(x, y): (offset, size, raw)
            for x, y, offset, size, raw in struct.iter_unpack("<5i", file.read())}


class OfflineTiles(unittest.TestCase):
    def test_pavement_strips(self):
        # Each subdivision on a walkable segment belongs to exactly one strip.
        paths = memoryview((MAP / 'footpaths.bin').read_bytes())
        expected = set()
        for i, (x, z, start, length) in enumerate(struct.iter_unpack('<4f', paths)):
            if start < length:
                a, b = struct.unpack_from('<2f', paths, (i + 1) * 16)
                steps = max(1, math.ceil(math.hypot(a - x, b - z) / 1.8))
                expected.update((i, j, steps) for j in range(0, steps, 16))
        with (MAP / 'stream_pavement.bin').open('rb') as file:
            for tile, (offset, size, _) in directory(file).items():
                file.seek(offset)
                for strip in struct.iter_unpack('<3i', zlib.decompress(file.read(size))):
                    expected.remove(strip)
                    i, first, steps = strip
                    x, z, _, _, a, b = struct.unpack_from('<6f', paths, i * 16)
                    t = (first + min(first + 16, steps)) / (2 * steps)
                    self.assertEqual(tile, (math.floor((x + (a-x)*t) / 100),
                                            math.floor((z + (b-z)*t) / 100)))
        self.assertEqual(len(expected), 0)

    def test_tile_bounds(self):
        for path in MAP.glob("stream_*.bin"):
            if path.name == "stream_stops.bin":
                continue
            with self.subTest(path.name), path.open("rb") as file:
                index = directory(file)
                self.assertTrue(index)
                cursor = 8
                for start, length, raw in index.values():
                    self.assertEqual(start, cursor)
                    self.assertGreater(raw, 0)
                    cursor += length
                self.assertEqual(file.tell(), cursor + len(index) * 20)

    def test_ground_edges(self):
        with (MAP / "stream_cover.bin").open("rb") as file:
            keys = directory(file)

            def read(key):
                pos, size, raw = keys[key]
                file.seek(pos)
                result = zlib.decompress(file.read(size))
                self.assertEqual(len(result), raw)
                return result

            for layer, (width, height) in enumerate(struct.iter_unpack("<ff", read((-1, -1)))):
                self.assertEqual(len(read((-1, layer))), 528 * 528 * 4)
                self.assertIn(((int(width)-1)//512, layer*32 + (int(height)-1)//512), keys)
                a = read((1, layer*32 + 1))
                b = read((2, layer*32 + 1))
                c = read((1, layer*32 + 2))
                stride = 528 * 4
                self.assertEqual(a[512 * stride:], c[:16 * stride])
                for i in range(0, len(a), stride):
                    self.assertEqual(a[i+512*4:i+stride], b[i:i+16*4])
