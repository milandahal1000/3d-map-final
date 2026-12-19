"""Bake branch sprays, spring blossoms, a distant canopy and bark into one original RGBA atlas."""

import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter

OUTPUT = Path(__file__).resolve().parents[1] / "godot/map/foliage.png"


def tint(color, value):
    return tuple(min(255, round(x * value)) for x in color)


def spray(rng, flowers):
    card = Image.new("RGBA", (512, 512))
    draw = ImageDraw.Draw(card)

    def leaf(x, y, angle, light):
        length = rng.uniform(23, 48)
        dx, dy = math.sin(angle) * length, -math.cos(angle) * length
        width = rng.uniform(0.09, 0.27)
        color = tint(rng.choice([(97, 127, 51), (114, 137, 54), (75, 108, 53), (143, 154, 64)]), light)
        tip = x + dx, y + dy
        for side in (-1, 1):
            u, v = -dy * width * side, dx * width * side
            a = x + dx * 0.27 + u, y + dy * 0.27 + v
            b = x + dx * 0.61 + u * 0.82, y + dy * 0.61 + v * 0.82
            draw.polygon([(x, y), a, b, tip], tint(color, 1 + side * 0.13))
        draw.line([(x, y), tip], tint(color, 1.27))

    def twig(x, y, angle, length, depth):
        dx, dy = math.sin(angle) * length, -math.cos(angle) * length
        draw.line([(x, y), (x + dx, y + dy)], (85, 70, 43), width=depth * 3 + 1)
        light = rng.uniform(0.63, 1.14) * (1.15 - y / 1000)
        for i in range(9):
            f = (i + 1) / 10
            u, v = x + dx * f, y + dy * f
            a = angle + (-1) ** i * rng.uniform(0.57, 1.39) * (1.15 - f * 0.48)
            if depth:
                twig(u, v, a, length * rng.uniform(0.33, 0.49) * (1.2 - f * 0.48), depth - 1)
            else:
                leaf(u, v, a, light * rng.uniform(0.72, 1.27))
        if not depth and flowers and rng.random() < 0.77:
            for i in range(46):
                u, v = x + dx + rng.gauss(0, 13), y + dy + rng.gauss(0, 11)
                color = tint((163, 125, 208), rng.uniform(0.66, 1.3) * (1 - (v - y - dy) / 115))
                draw.ellipse((u, v, u + 10, v + 7), color)
                draw.ellipse((u + 2, v + 2, u + 6, v + 5), tint(color, 0.69))

    twig(256, 474, 0.0, 350, 2)
    return card


def canopy(rng, branch):
    card = Image.new("RGBA", (512, 512))
    for i in range(100):
        a = rng.random() * math.tau
        radius = 154 * rng.random() ** 0.48
        x, y = round(256 + radius * math.sin(a)), round(256 + radius * math.cos(a))
        size = rng.randrange(112, 169)
        patch = branch.resize((size, size), Image.Resampling.LANCZOS).rotate(rng.randrange(360))
        patch = patch.point(
            [min(255, int(c * (1.24 - y * 0.0017))) for c in range(256)] * 3 + list(range(256))
        )
        card.alpha_composite(patch, (x - size // 2, y - size // 2))
    return card


def bark():
    rng = np.random.default_rng(2071)

    def noise(height, width):
        layer = gaussian_filter(rng.normal(size=(512, 512)), (height, width), mode="wrap")
        return layer / layer.std()

    grooves = noise(34, 3.7) + 0.54 * noise(13, 1.1) + 0.29 * noise(5, 0.45)
    light = 0.95 + 0.12 * noise(21, 17) + 0.1 * noise(0.6, 0.4)
    light -= 0.42 * np.clip(0.42 - grooves, 0, 1) + 0.28 * np.gradient(grooves, axis=1)
    return Image.fromarray(np.clip(light[:, :, None] * [104, 87, 68], 0, 255).astype("uint8"))


if __name__ == "__main__":
    rng = random.Random(2071)
    atlas = Image.new("RGBA", (1024, 1024))
    branch = spray(rng, False)
    for i, tile in enumerate([branch, spray(rng, True), canopy(rng, branch), bark()]):
        if i < 3:
            assert 0.15 < np.mean(np.asarray(tile)[:, :, 3] > 100) < 0.8
        atlas.paste(tile, (i % 2 * 512, i // 2 * 512))
    atlas.save(OUTPUT)
