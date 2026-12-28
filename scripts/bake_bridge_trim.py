"""Generate one metre-scale trim sheet. Alpha stores diffuse sky visibility."""

from pathlib import Path

import numpy as np
from PIL import Image


def bake():
    y, x = np.mgrid[:32, :256]
    depth = (y + .5) / 32
    rng = np.random.default_rng(2071)
    grain = rng.normal(0, 7., depth.shape)
    # Integrate cosine-weighted hemispherical light blocked by the next riser.
    # The wall spans the width of the flight, so only the Y/Z angle matters.
    theta = np.linspace(0., np.pi * .5, 128, endpoint=False) + np.pi / 512
    visible = np.tan(theta) * ((1. - depth) * .31)[..., None] > .18
    sky = .5 + .5 * (visible @ np.cos(theta)) / np.cos(theta).sum()
    bands = []

    def strip(color, exposure):
        rgba = np.empty((*depth.shape, 4))
        rgba[..., :3] = color + grain[..., None]
        rgba[..., 3] = exposure * 255
        bands.append(np.clip(rgba, 0, 255).astype(np.uint8))

    # Tread with anti-slip inlay and a yellow edge, riser, landing, coping.
    tread = np.full((*depth.shape, 3), 228.)
    tread[y < 4] = (253., 202., 87.)
    tread[(y == 5) | (y == 8)] = 98.
    strip(tread, sky)
    strip(np.full_like(tread, 202.), .51 + depth * .30)
    seams = ((x % 32 == 0) | (y % 16 == 0))[..., None]
    strip(np.where(seams, 136., 228.), .98)
    strip(np.where(((y == 4) | (y == 26))[..., None], 118., 236.), .70 + depth * .27)
    Image.fromarray(np.vstack(bands)).save(Path(__file__).resolve().parents[1] / 'godot/map/bridge_trim.png')


if __name__ == '__main__':
    bake()
