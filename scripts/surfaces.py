"""Generate repeatable surface relief and a sparse water index from the baked district map."""

import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

MAP = Path(__file__).resolve().parents[1] / "godot/map"


def relief():
    rng = np.random.default_rng(2071)
    y, x = np.mgrid[0:1024, 0:1024]

    def noise(size):
        tile = rng.standard_normal((size, size))
        return map_coordinates(tile, (y * size / 1024, x * size / 1024), mode="grid-wrap")

    # A 4 m repeat. A slightly uneven course edge, pitting, grain and worn shoulders.
    cloud = noise(7) * 0.45 + noise(21) * 0.31 + noise(60) * 0.24
    chips = noise(180)
    grain = rng.standard_normal(x.shape)
    u = x + 1.1 * cloud + 0.65 * chips
    v = y + noise(16) * 0.74 + noise(140) * 0.65
    row = np.floor(v / 64).astype(int) % 16
    u += row * 64 + rng.uniform(-18, 18, 16)[row]
    tile = rng.standard_normal((16, 8))[row, np.floor(u / 128).astype(int) % 8]
    edge = np.minimum(64 - abs(u % 128 - 64), 32 - abs(v % 64 - 32))
    face = np.clip((edge - 0.4 - 1.5 * np.maximum(chips - 0.8, 0)) / 5, 0, 1)
    height = 3.8 * face + 0.41 * chips + 0.33 * grain + cloud
    height = gaussian_filter(height, 0.86, mode="wrap")
    dy, dx = [(np.roll(height, 1, i) - np.roll(height, -1, i)) * 0.5 for i in (0, 1)]
    tone = 0.45 + 0.37 * face + 0.056 * tile + 0.063 * cloud + 0.033 * chips + 0.034 * grain
    grit = 0.5 + 0.24 * cloud + 0.08 * chips + 0.12 * grain
    # Linear data: two slopes, stone brightness and a joint-free soil/grass channel.
    pixels = np.stack((0.5 + dx * 0.35, 0.5 + dy * 0.35, tone, grit), axis=2)
    Image.fromarray((pixels.clip(0, 1) * 255).round().astype("uint8")).save(MAP / "relief.png")


def water_index():
    # Retain the same water class and flow direction as the shader. Skip empty 16×16 cells.
    city = json.loads((MAP / "city.json").read_text())
    left, top, width, depth = city["grid"]["region"]
    w, h = city["mask_size"]
    # Extend the same pixel grid east for the separate Bhaktapur ponds.
    cols = int(np.ceil(city["grid"]["surface"][2] * w / width / 16))
    pixels = np.zeros(((h + 15) // 16 * 16, cols * 16, 2), dtype="uint8")
    with Image.open(MAP / "regional_cover.png") as cover:
        pixels[:h, :w, 0] = cover.getchannel("B")
        pixels[:h, :w, 1] = cover.getchannel("G")
    x, z, span, depth_m = city["grid"]["bhaktapur"]
    u, v = round((x - left) * w / width), round((z - top) * h / depth)
    size = round(span * w / width), round(depth_m * h / depth)
    with Image.open(MAP / "bhaktapur_cover.png") as cover:
        patch = np.asarray(cover.resize(size, Image.Resampling.NEAREST))
        pixels[v:v + size[1], u:u + size[0]] = patch[:, :, [2, 1]]
    cells = pixels.reshape(pixels.shape[0] // 16, 16, pixels.shape[1] // 16, 16, 2).swapaxes(1, 2)
    blue = cells[:, :, :, :, 0]
    rows, cols = np.nonzero(blue.max(axis=(2, 3)) >= 148)
    with (MAP / "water.bin").open("wb") as output:
        for y, x in zip(rows, cols):
            v, u = np.unravel_index(blue[y, x].argmax(), (16, 16))
            output.write(np.array([x, y, u, v], dtype="<u2").tobytes())
            output.write(cells[y, x].tobytes())


if __name__ == "__main__":
    relief()
    water_index()
