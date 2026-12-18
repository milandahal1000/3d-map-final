"""Rani Pokhari and Sundhara. Local east, north, up in metres, based on refs/."""

from itertools import pairwise
from math import cos, pi, sin, tau

import numpy as np
from landmark_models import (
    BAND,
    BRICK,
    DARK,
    DOOR,
    GOLD,
    IRON,
    LIME,
    STONE,
    TRIM,
    Model,
    sides,
)
from palace import crack


def causeway(m):
    # West approach along OSM way 169116990. The pointed arches span open water.
    west, east, span = -85.0, -6.9, 21
    pitch = (east - west) / span
    m.box((east + west) / 2, 0, -0.13, east - west, 3.2, 0.28, LIME, "stone")
    for y in (-1.44, 1.44):
        for z in (0.32, 0.56, 0.8, 1.04):
            m.box((east + west) / 2, y, z, east - west, 0.08, 0.08, LIME, "lime")
        for i in range(span * 4 + 1):
            m.box(west + i * pitch / 4, y, 0.15, 0.12, 0.12, 1.09, LIME, "lime")
            if i % 4 == 0:
                m.box(west + i * pitch / 4, y, 1.23, 0.16, 0.16, 0.08, BAND, "lime")
    for i in range(span + 1):
        x = west + i * pitch
        m.box(x, 0, -3.5, pitch - 2.1, 3.06, 3.38, LIME, "stone")
        m.box(x, 0, -3.5, pitch - 1.95, 3.22, 1.04, "857462", "brick")
        if i == span:
            break
        arc = [
            (x + pitch / 2 + 1.05 * sin(t), -1.57 + 1.28 * cos(t) - 0.36 * abs(sin(t)))
            for t in np.linspace(-pi / 2, pi / 2, 17)
        ]
        for (a, h), (b, k) in pairwise(arc):
            for y in (-1.53, 1.53):
                face = [(a, y, h), (b, y, k), (b, y, -0.13), (a, y, -0.13)]
                m.add(face if y < 0 else face[::-1], LIME, "stone")
            m.add([(a, -1.53, h), (a, 1.53, h), (b, 1.53, k), (b, -1.53, k)], BAND, "stone")


def island(m):
    for i in range(5):
        width = 16.1 - 0.6 * i
        m.box(0, 0, -3.35 + i * 0.58, width, width, 0.58, LIME, "stone")
    m.box(0, 0, -0.45, 13.0, 13.0, 1.38, LIME, "lime")
    m.box(0, 0, 0.93, 13.3, 13.3, 0.16, LIME, "stone")
    for i in range(5):
        m.box(-7.895 + i * 0.31, 0, -0.45, 0.31, 2.7, 0.59 + 0.19 * (i + 1), LIME, "stone")
    for i, w in enumerate([9.6, 9.2, 8.8]):
        m.box(0, 0, 1.09 + i * 0.18, w, w, 0.18, TRIM if i == 1 else LIME, "stone")
    for side in sides(m):
        # Corner chhatris and red projecting timberwork.
        for z, w, h in [
            (1.09, 1.48, 1.86),
            (1.96, 1.58, 0.08),
            (2.86, 1.69, 0.15),
            (3, 1.43, 0.25),
            (3.23, 1.6, 0.09),
        ]:
            m.box(5.78, -5.78, z, w, w, h, LIME, "lime")
        m.turn(
            [
                (0.65, 3.32),
                (0.47, 3.41),
                (0.57, 3.57),
                (0.52, 3.8),
                (0.16, 4.1),
                (0.2, 4.18),
                (0.11, 4.29),
                (0.02, 4.6),
            ],
            LIME,
            "lime",
            24,
            (5.78, -5.78, 0),
        )
        for x in [-4.88, -1.38, 1.38, 4.88]:
            m.box(x, -6.55, 0.12, 0.2, 0.28, 0.85, TRIM)
            m.box(x, -7.32, 0.41, 0.21, 1.6, 0.23, TRIM)
        for x in [-2.8, -1.32, 1.32, 2.8]:
            m.box(x, -6.25, 1.09, 0.28, 0.34, 1.06, LIME, "lime")
            m.turn([(0.15, 2.15), (0.18, 2.23), (0.07, 2.47), (0.01, 2.51)], TRIM, "stone", 8, (x, -6.25, 0))
        rails = [(-5.1, -1.32), (1.32, 5.1)] if side == 3 else [(-5.1, 5.1)]
        for a, b in rails:
            for z in (1.17, 1.33, 1.86, 2.01):
                m.box((a + b) / 2, -6.25, z, b - a, 0.14, 0.08, LIME, "lime")
            for left, right in pairwise(np.linspace(a, b, round((b - a) / 0.48) + 1)):
                for z, end in [(1.38, 1.89), (1.89, 1.38)]:
                    m.stick((left, -6.25, z), (right, -6.25, end), 0.06, LIME, "lime")


def sanctuary(m, after):
    # The April 29 photograph shows breaches at the southwest corner under the intact balcony.
    for side in sides(m):
        gap = after and side in (0, 3)
        for sign in (-1, 1):
            if gap and sign == (-1 if side == 0 else 1):
                for j, width in enumerate([0.32, 0.14, 0.25, 0.08, 0.17, 0.32, 0.48, 0.67, 0.86, 1.19, 1.45]):
                    m.box(
                        sign * (2.21 - width / 2),
                        -2.03,
                        1.63 + j * 0.29,
                        width,
                        0.39,
                        0.29,
                        TRIM if j % 2 else BRICK,
                        "brick",
                    )
                continue
            m.box(sign * 1.45, -2.03, 1.63, 1.5, 0.36, 3.18, LIME, "lime")
            m.box(sign * 1.45, -2.21, 3.21, 1.5, 0.09, 0.08, BAND, "lime")
            if gap:
                crack(m, sign * 1.58, -2.22, 1.65, 0.84)
        m.box(0, -2.03, 3.76, 1.4, 0.36, 1.05, LIME, "lime")
        m.box(0, -1.92, 1.63, 1.39, 0.1, 2.13, DARK)
        for x in [-0.66, -0.56, 0.56, 0.66]:
            m.box(x, -2.21, 1.63, 0.076, 0.14, 2.12, DOOR)
        m.box(0, -2.21, 3.7, 1.65, 0.25, 0.11, DOOR)
        for x in [-3.65, -1.22, 1.22]:
            m.box(x, -3.65, 1.63, 0.29, 0.29, 3.18, LIME, "lime")
            m.box(x, -3.65, 4.67, 0.36, 0.36, 0.14, BAND, "lime")
    if after:
        rng = np.random.default_rng(2071)
        for i in range(145):
            m.angle = rng.uniform(3.48, 4.34)
            r = rng.uniform(1.83, 4.52)
            m.box(
                r,
                0,
                1.63 + rng.random() * max(0, 0.86 - abs(r - 3) * 0.58),
                rng.uniform(0.15, 0.51),
                0.2,
                0.18,
                rng.choice([BRICK, BAND, TRIM, LIME, STONE]),
                "stone",
            )
        m.angle = 0
        for off in (0, 0.17, 0.33):
            m.stick((-2.5 + off, -2.2, 2.93), (-3.58 + off, -2.88, 1.79), 0.15, LIME, "lime")


def rani_pokhari(after):
    m = Model()
    causeway(m)
    island(m)
    sanctuary(m, after)
    for z, w, h in [
        (4.81, 8.5, 0.14),
        (4.95, 4.54, 2.9),
        (7.39, 4.68, 0.11),
        (7.51, 4.8, 0.25),
        (7.74, 4.99, 0.15),
        (7.89, 5.45, 0.07),
        (7.96, 4.63, 0.22),
    ]:
        m.box(0, 0, z, w, w, h, LIME, "lime")
    for _ in sides(m):
        for z in (4.95, 5.69):
            m.box(0, -3.83, z, 7.88, 0.23, 0.12, LIME, "lime")
        for x in [-3.83, -1.28, 1.28]:
            m.box(x, -3.83, 4.95, 0.24, 0.24, 0.81, LIME, "lime")
        for x in np.linspace(-3.45, 3.45, 18):
            ring = [(x + 0.19 * sin(t), -3.83, 5.37 + 0.34 * cos(t)) for t in np.linspace(0, tau, 11)]
            for a, b in pairwise(ring):
                m.stick(a, b, 0.065, LIME, "lime")
        m.box(0, -2.29, 5.7, 1.15, 0.05, 1.15, DARK)
        for t in np.linspace(-0.58, 0.58, 8):
            m.box(t, -2.33, 5.69, 0.048, 0.065, 1.18, LIME, "lime")
            m.box(0, -2.33, 6.27 + t, 1.18, 0.065, 0.048, LIME, "lime")
        for k in (0.64, 0.74):
            for sign in (-1, 1):
                m.box(k * sign, -2.31, 6.27 - k, 0.1, 0.24, 2 * k, BAND if k < 0.7 else LIME, "lime")
                m.box(0, -2.31, 6.27 + k * sign, 2 * k + 0.1, 0.24, 0.1, LIME, "lime")
        for x in np.linspace(-2.34, 2.34, 31):
            m.box(x, -2.43, 7.62, 0.11, 0.08, 0.1, BAND, "lime")
        m.turn(
            [(0.3, 8.18), (0.21, 8.29), (0.1, 8.34), (0.18, 8.5), (0.13, 8.63), (0.02, 8.79)],
            LIME,
            "lime",
            16,
            (1.94, -1.94, 0),
        )
    dome = [(1.96, 8.18), (1.99, 8.35), (1.87, 8.46)]
    dome.extend((1.91 * cos(t), 8.91 + 1.65 * sin(t)) for t in np.linspace(-0.24, 1.22, 24))
    dome.extend([(0.72, 10.5), (0.57, 10.59), (0.1, 10.59)])
    m.turn(dome, LIME, "lime", 64)
    m.turn(
        [
            (0.48, 10.59),
            (0.32, 10.72),
            (0.26, 11.07),
            (0.14, 11.11),
            (0.21, 11.26),
            (0.08, 11.33),
            (0.17, 11.43),
            (0.11, 11.62),
            (0.06, 11.64),
            (0.09, 11.75),
            (0.015, 12),
        ],
        GOLD,
        "metal",
        32,
    )
    m.export("rani_pokhari_after" if after else "rani_pokhari", 12)


# Sundhara's scalloped floor, stepped terraces and straight street edge in plan.
# Points run clockwise from the north axis to the northeast corner.
BASIN = [
    (0, 6.15),
    (1.18, 5.99),
    (1.5, 5.63),
    (1.71, 5.09),
    (2.2, 5.08),
    (2.59, 4.91),
    (2.78, 4.65),
    (3.7, 4.65),
    (3.7, 4.03),
    (4.0, 4.0),
]
LEDGE = [
    (0, 8.17),
    (1.18, 8.17),
    (2.2, 8.15),
    (2.2, 7.3),
    (3.67, 7.3),
    (3.67, 6.45),
    (4.79, 6.45),
    (5.04, 6.2),
    (5.2, 5.84),
    (5.2, 5.2),
]
CURVE = [
    (0, 10.57),
    (1.18, 10.57),
    (2.35, 10.53),
    (3.72, 10.29),
    (4.54, 9.89),
    (5.18, 9.38),
    (5.6, 8.73),
    (6.39, 8.42),
    (7.1, 7.99),
    (7.58, 7.58),
]
RIM = [
    (0, 12.6),
    (1.18, 12.6),
    (2.86, 12.6),
    (4.28, 12.6),
    (5.96, 12.6),
    (7.62, 12.6),
    (8.28, 12.6),
    (9.5, 12.6),
    (10.87, 12.6),
    (12.6, 12.6),
]


def terraces(m):
    def course(points, depth, scale=1.0):
        arc = [(x * scale, y * scale, depth) for x, y in points]
        return arc + [(y, x, z) for x, y, z in arc[-2::-1]]

    for quadrant in range(4):
        m.angle = -quadrant * pi / 2
        last = course(RIM, 0.045, 14 / 12.6)
        for tier, (outline, z, bottom) in enumerate(
            [(RIM, 0.045, -1.07), (CURVE, -1.07, -1.94), (LEDGE, -1.94, -2.82), (BASIN, -2.82, -4.52)]
        ):
            layers = [(z, 1, "a8a599"), (z - 0.11, 1, "797364"), (z - 0.14, 1.012, "877f67")]
            if tier == 3:
                layers.extend(
                    [
                        (-3.24, 1.012, STONE),
                        (-3.31, 1, "ad9d81"),
                        (-3.43, 1, "9b896a"),
                        (-3.49, 1.017, BAND),
                        (-4.19, 1.017, "887665"),
                    ]
                )
            layers.append((bottom, layers[-1][1], "6f744c" if tier == 3 else "99917d"))
            for height, scale, color in layers:
                ring = course(outline, height, scale)
                for i in range(len(ring) - 1):
                    # Leave an open flight down to the inner ledge on the south side.
                    at_stairs = (quadrant, i) in [(1, len(ring) - 2), (2, 0)]
                    if tier < 3 and at_stairs and not (tier == 0 and height == z):
                        continue
                    m.add([last[i], ring[i], ring[i + 1], last[i + 1]], color, "stone")
                last = ring
    m.angle = 0
    for x in (-1.21, 1.21):
        m.box(x, -11.61, -2.92, 0.12, 2.05, 2.94, "99917d", "stone")
        m.box(x, -9.39, -2.92, 0.12, 2.4, 1.84, "99917d", "stone")
        m.box(x, -7.67, -2.92, 0.12, 1.08, 0.99, "99917d", "stone")
    for i in range(18):
        m.box(
            0,
            -12.52 + i * 0.31,
            -2.93,
            2.36,
            0.312,
            2.97 - (i + 1) * 2.86 / 18,
            "988976" if i % 2 else STONE,
            "stone",
        )
    for side in sides(m):
        if side == 0:
            continue
        m.box(0, -12.82, 0.04, 26.05, 0.4, 0.82, "928a75", "brick")
        m.box(0, -12.82, 0.84, 26.08, 0.48, 0.16, "89857d", "stone")
    # The lower stone paving is surrounded by a shallow dark, damp margin.
    m.box(0, 0, -4.62, 14, 14, 0.17, "748450", "lime")
    rng = np.random.default_rng(2071)
    for x in range(-9, 10):
        for y in range(-9, 10):
            if x * x + y * y < 83 + rng.uniform(-5, 5):
                m.box(
                    x * 0.5,
                    y * 0.5,
                    -4.47,
                    0.49,
                    0.49,
                    rng.uniform(0.045, 0.071),
                    rng.choice(["a9a28f", "b0ab98", "bebaac", "a49f92", "c5bfad"]),
                    "stone",
                )


def chaitya(m, x, y, tall):
    shade = "7c7669"
    for z, width, height in [
        (-2.82, 1.1, 0.12),
        (-2.7, 0.93, 0.91),
        (-2.32, 1.01, 0.06),
        (-1.81, 1.11, 0.1),
        (-1.71, 0.92, 0.13),
        (-1.58, 1.02, 0.09),
    ]:
        m.box(x, y, z, width, width, height, shade, "stone")
    m.box(x, y - 0.477, -2.66, 0.44, 0.05, 0.56, DARK, "stone")
    for t in np.linspace(0, pi, 9):
        m.box(x + 0.222 * cos(t), y - 0.49, -2.12 + 0.22 * sin(t), 0.095, 0.11, 0.13, "958974", "stone")
    m.turn(
        [(0.17, 0), (0.15, 0.1), (0.07, 0.32), (0.1, 0.43), (0.04, 0.54)],
        "928a75",
        "stone",
        12,
        (x, y - 0.52, -2.67),
    )
    m.turn(
        [
            (0.33, 0),
            (0.35, 0.08),
            (0.4, 0.22),
            (0.38, 0.39),
            (0.2, 0.55),
            (0.31, 0.61),
            (0.12, 0.79 if tall else 0.67),
            (0.08, 0.88 if tall else 0.74),
            (0.01, 1.15 if tall else 0.8),
        ],
        shade,
        "stone",
        24,
        (x, y, -1.49),
    )
    for t in np.arange(16) * tau / 16:
        m.stick(
            (x + 0.37 * cos(t), y + 0.37 * sin(t), -1.38),
            (x + 0.354 * cos(t), y + 0.354 * sin(t), -1.04),
            0.06,
            "897e72",
            "stone",
        )


def spout(m, x, y, z, scale):
    # Gilt makara head, projecting snout and flared nostrils. No assumed April flow rate.
    bronze = "bc8b41"

    def p(u, v, w):
        return (x + u * scale, y + v * scale, z + w * scale)

    m.box(*p(0, 0, -0.32), 0.72 * scale, 0.28 * scale, 0.68 * scale, bronze, "metal")
    last = []
    for v, r, h in [
        (0, 0.31, 0),
        (-0.2, 0.29, 0.02),
        (-0.28, 0.33, 0.03),
        (-0.37, 0.25, 0.02),
        (-0.61, 0.23, 0),
        (-0.82, 0.17, -0.02),
        (-1, 0.19, -0.08),
        (-1.15, 0.12, -0.12),
        (-1.16, 0.07, -0.12),
        (-1.03, 0.065, -0.11),
    ]:
        ring = [p(r * cos(t), v, h + r * sin(t)) for t in np.linspace(0, tau, 21)]
        if last:
            for i in range(20):
                m.add([last[i + 1], ring[i + 1], ring[i], last[i]], bronze if v > -0.3 else "9b8249", "metal")
        last = ring
    for sign in [-1, 1]:
        m.turn([(0.06, -0.1), (0.115, 0.02), (0.05, 0.12)], GOLD, "metal", 12, p(0.212 * sign, -0.56, 0.07))
        m.stick(p(sign * 0.12, -0.77, 0.11), p(sign * 0.26, -0.46, 0.33), 0.081 * scale, GOLD, "metal")
        m.stick(p(sign * 0.26, -0.46, 0.33), p(sign * 0.13, -0.17, 0.38), 0.07 * scale, GOLD, "metal")
    m.turn([(0.1, 0), (0.14, 0.1), (0.084, 0.2), (0.04, 0.27)], GOLD, "metal", 12, p(0, -0.68, 0.17))


def sundhara():
    m = Model()
    terraces(m)
    chaitya(m, 0, 6.82, True)
    spout(m, 0, 6.21, -3.22, 1.0)
    for sign in (-1, 1):
        chaitya(m, sign * 3.33, 5.28, False)
        spout(m, sign * 3.26, 4.72, -3.58, 0.64)
        # The positions of the outer pair are estimates from the surviving views.
        m.angle = sign * pi / 2
        chaitya(m, -sign * 3.33, 5.28, False)
        spout(m, -sign * 3.26, 4.72, -3.58, 0.64)
        for x in [-0.39, 0.39]:
            m.stick((x, 4.69, -4.41), (x, 6.28, -2.66), 0.065, TRIM)
        for t in np.linspace(0.12, 0.91, 7):
            y = 4.69 + t * 1.59
            z = -4.41 + t * 1.75
            m.stick((-0.39, y, z), (0.39, y, z), 0.057, TRIM)
        m.angle = 0
    m.turn(
        [
            (0.25, 0),
            (0.21, 0.27),
            (0.12, 0.42),
            (0.15, 0.5),
            (0.075, 0.6),
            (0.082, 1.01),
            (0.13, 1.08),
            (0.06, 1.15),
            (0.04, 2.35),
            (0.105, 2.42),
            (0.02, 2.52),
        ],
        IRON,
        "metal",
        16,
        (1.12, 6.65, -2.82),
    )
    m.export("sundhara", 1.0)


if __name__ == "__main__":
    sundhara()
    for damaged in (False, True):
        rani_pokhari(damaged)
