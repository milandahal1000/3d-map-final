"""Two stupa studies in local east, north, up metres. See refs/ for the camera views."""

from itertools import pairwise
from math import cos, pi, sin, tau

import numpy as np
from landmark_models import BAND, DARK, IRON, LIME, STONE, Model, screen, sides
from squares import guardian

GOLD = "eaca67"
BRASS = "ffe388"
BRONZE = "b4893c"
BLUE, WHITE, RED, GREEN, YELLOW = "2b55b1", "fffdf6", "cf243c", "0c9167", "ffcd38"
FLAGS = (BLUE, WHITE, RED, GREEN, YELLOW)
WASH = "dedfdb"


def dome(m, radius, bottom, rise, after, boudha):
    m.turn([(radius * cos(a), bottom + rise * sin(a)) for a in np.linspace(0, 1.57, 33)], WASH, n=108)

    def surface(t, a, offset=0.015):
        r = (radius + offset) * cos(a)
        return r * sin(t), -r * cos(t), bottom + (rise + offset) * sin(a)

    # Saffron is flung in overlapping arcs across the whitewash (Boudha refs 008–010).
    if boudha:
        for i in range(16):
            phase = i * tau / 16
            previous = None
            for spread, shade in [(-0.036, None), (-0.013, "e3d6af"), (0.013, "ebca84"), (0.036, "e3d6af")]:
                arc = np.array(
                    [
                        surface(
                            phase + (0.195 + spread) * sin(t),
                            0.04 + (0.54 + 1.3 * spread + 0.025 * sin(7 * phase)) * cos(t),
                            0.015 if i % 2 else 0.04,  # Offset alternating arcs at the overlaps.
                        )
                        for t in np.linspace(-1.53, 1.53, 41)
                    ]
                )
                if previous is not None:
                    m.add(np.stack([previous[:-1], previous[1:], arc[1:], arc[:-1]], axis=1), shade, "lime")
                previous = arc
        # Short flight up the dome above the north stairs.
        steps = [surface(pi, a) for a in np.linspace(0.67, 1.34, 21)]
        for (_, y, h), (_, v, k) in pairwise(steps):
            m.box(0, (y + v) / 2, h - 0.04, 1.47, y - v + 0.012, k - h + 0.12, BAND, "stone")
            for x in (-0.81, 0.81):
                m.stick((x, y, h + 0.135), (x, v, k + 0.135), 0.148, WASH, "lime")
    if after:
        # Illustrative paths. Reports identify crack directions, not individual outlines.
        rng = np.random.default_rng(2072)
        for angle in (0.42, 1.94, 2.84, 5.12):
            points = [surface(angle + rng.uniform(-0.021, 0.021), a) for a in np.linspace(0.23, 1.01, 18)]
            for a, b in pairwise(points):
                m.stick(a, b, 0.08, "70564a", "lime")
            if not boudha:
                branch = [
                    surface(angle + dt, 0.6 + rng.uniform(-0.022, 0.022))
                    for dt in np.linspace(-0.36, 0.2, 15)
                ]
                for a, b in pairwise(branch):
                    m.stick(a, b, 0.074, "70564a", "lime")


def eyes(m, y, z, size, boudha):
    # Detail proportions from Swayambhunath 002, 011 and Boudha 006. All paint is geometry.
    ink = "171935"

    def band(x, low, high, offset, shade):
        a, b = [np.column_stack((size * x, np.full_like(x, y - offset), z + size * h)) for h in (low, high)]
        m.add(np.stack([a[:-1], a[1:], b[1:], b[:-1]], axis=1), shade, "lime")

    def disc(x, h, r, depth, shade, top=1):
        t = np.linspace(-0.998, 0.998, 17)
        edge = np.sqrt(1 - t * t)
        band(x + r * t, h - r * edge, h + r * np.minimum(edge, top), depth, shade)

    for sign in (-1, 1):
        # Outside corners turn up and the upper eyelid clips each iris.
        t = sign * np.linspace(-0.99, 0.99, 25)
        x = sign * (1.02 + 0.89 * t)
        arch = (1 - t**2) ** 0.72
        line = 0.065 * t + 0.035 * np.sin(5 * t)
        for depth, weight, shade in [(0.04, 0.355, ink), (0.055, 0.286, "b32c32"), (0.069, 0.242, WHITE)]:
            band(x, line - weight * arch, line + weight * arch, depth, shade)
        disc(sign * 1.02, 0.098, 0.302, 0.081, ink, 0.34)
        disc(sign * 1.02, 0.098, 0.24, 0.094, "3294c1" if boudha else "e2ae58", 0.37)
        disc(sign * 1.02, 0.098, 0.155, 0.108, ink, 0.45)
        disc(sign * 1.09, 0.105, 0.038, 0.12, WHITE)
        brow = 0.352 + 0.34 * arch
        band(x, brow - 0.065 * arch, brow + 0.086 * arch, 0.052, ink)
    disc(0, 0.64, 0.15, 0.048, ink)
    disc(0, 0.64, 0.106, 0.06, RED)
    # Spiral १ below the eyes.
    t = np.linspace(0.56, 2.41 * pi, 34)
    r = np.linspace(0.31, 0.02, len(t))
    path = [
        (0, -1.35),
        (0.01, -1.13),
        (0.14, -0.9),
        (0.24, -0.74),
        *zip(r * np.cos(t), -0.56 + r * np.sin(t)),
    ]
    for depth, width, color in [(0.11, 0.152, WHITE), (0.17, 0.088, ink), (0.215, 0.036, RED)]:
        for (x, h), (u, k) in pairwise(path):
            m.stick(
                (size * x, y - depth, z + size * h),
                (size * u, y - depth, z + size * k),
                width * size,
                color,
                "lime",
            )


def harmika(m, base, width, height, boudha):
    top = base + height
    m.box(0, 0, base - 0.9, width, width, height + 0.9, BRONZE, "metal")
    m.box(0, 0, top - 0.22, width + 0.52, width + 0.52, 0.36, GOLD, "metal")
    y = -width / 2

    def hem(x):
        return (
            (width / 2 + 0.3) * x,
            y - 0.39 + 0.061 * cos(x * 24 * pi),
            top - height * (0.198 + 0.048 * cos(x * pi * 1.5) ** 2),
        )

    for _ in sides(m):
        # Gilt cladding, with narrow gaps between plates.
        for i in range(10):
            for j in range(8):
                shade = (GOLD, BRASS, "f8c25f")[(i * 7 + j * 3 + i * j) % 3]
                m.box(
                    (i - 4.5) * width / 10,
                    y,
                    base - 0.5 + j * (height + 0.5) / 8,
                    width / 10 - 0.021,
                    0.045,
                    (height + 0.5) / 8 - 0.025,
                    shade,
                    "metal",
                )
        eyes(m, y, base + height * 0.426, width * (0.204 if boudha else 0.176), boudha)
        for x in (-width * 0.47, width * 0.47):
            m.box(x, y - 0.061, base - 0.5, 0.2, 0.11, height + 0.51, BRASS, "metal")
        for i, shade in enumerate((BLUE, RED, YELLOW)):
            m.box(0, y - 0.28, top - 0.12 * i - 0.1, width + 0.61, 0.06, 0.121, shade)
        for a, b in pairwise(np.linspace(-1, 1, 49)):
            m.add(
                [
                    (width / 2 * a + 0.3 * a, y - 0.27, top - 0.3),
                    hem(a),
                    hem(b),
                    (width / 2 * b + 0.3 * b, y - 0.27, top - 0.3),
                ],
                RED if boudha else GREEN,
            )


def parasol(m, tip, scale):
    z = tip - 5.7 * scale

    def ring(profile, color, kind="metal"):
        m.turn([(r * scale, z + h * scale) for r, h in profile], color, kind)

    ring(
        [
            (0.73, -0.05),
            (1.05, 0.27),
            (0.77, 0.53),
            (0.83, 1.52),
            (1.65, 1.82),
            (1.68, 2.7),
            (1.33, 3.05),
            (0.16, 3.28),
        ],
        GOLD,
    )
    ring([(1.69, 1.91), (1.71, 2.13), (1.71, 2.17)], BRONZE)
    ring([(1.7, 0.82), (1.68, 1.58)], "ffa92d", "timber")
    ring([(1.68, 1.57), (1.69, 1.76)], BLUE, "timber")
    ring([(1.69, 1.76), (1.68, 1.84)], RED, "timber")
    ring(
        [(0.27, 3.01), (0.27, 3.5), (0.43, 3.62), (0.25, 3.97), (0.17, 4.73), (0.27, 4.96), (0.023, 5.7)],
        BRASS,
    )
    for _ in sides(m):
        m.stick(
            (0, -1.19 * scale, z + 3.02 * scale), (0, 0, tip - 0.53 * scale), 0.111 * scale, GOLD, "metal"
        )
    for i in range(32):
        m.angle = i * tau / 32
        m.turn(
            [(0.1, 0), (0.14, 0.17), (0.02, 0.34)], BRASS, "metal", 6, (0, -1.68 * scale, z + 2.22 * scale)
        )
    m.angle = 0


def flags(m, height, boudha):
    rng = np.random.default_rng(2071)
    reach, end, steps = (46.5, 4.5, 68) if boudha else (13.0, 3.6, 35)
    count, spread = (2, 0.062) if boudha else (1, 0.32)
    t = np.linspace(0, 1, steps + 1)
    for group in range(4):
        for j in range(-count, count + 1):
            m.angle = (group + 0.5) * pi / 2 + j * spread
            m.turn(
                [(0.095, 0), (0.095, end), (0.135, end + 0.095), (0.012, end + 0.46)],
                BRONZE,
                "metal",
                8,
                (0, -reach, 0),
            )

            sag = rng.uniform(1, 2.5) if boudha else rng.uniform(0.16, 0.52)
            cord = np.column_stack(
                (
                    np.zeros_like(t),
                    -0.84 - (reach - 0.84) * t,
                    height + (end - height) * t - 4 * t * (1 - t) * sag,
                )
            )
            for i, (a, b) in enumerate(pairwise(cord)):
                edge = [0.032, 0, 0]
                line = [a, b, b + edge, a + edge]
                m.add([line, line[::-1]], IRON)
                drift = np.array(
                    [rng.uniform(-0.26, 0.24), 0.22 if not boudha else -0.05, -rng.uniform(0.38, 0.58)]
                )
                c = b + 0.18 * (a - b)
                panel = [a, c, c + drift, a + drift + [0.074, 0.03, 0.05]]
                m.add([panel, panel[::-1]], FLAGS[(i + j) % 5])
    m.angle = 0


def swayambhu_shrine(m, x, width):
    # Small stepped shrine and gilded lattice door set into the foot of the dome.
    for z, w, h, shade in [
        (-0.22, 1.1, 0.71, STONE),
        (0.49, 1, 2.6, GOLD),
        (0.58, 1.09, 0.13, BRASS),
        (2.86, 1.06, 0.14, BRONZE),
    ]:
        m.box(x, -11.88, z, w * width, 2.1, h, shade, "stone" if shade == STONE else "metal")
    screen(m, x, -13, 0.87, 1.17, 1.61, BRONZE, False)
    for i in range(8):
        for sign in (-1, 1):
            m.stick(
                (x + sign * 0.59, -13.135, 0.88 + 0.18 * i),
                (x - sign * 0.59, -13.135, 1.23 + 0.18 * i),
                0.036,
                IRON,
                "metal",
            )
    for sign in (-1, 1):
        for dx in (0.79, 0.99):
            m.turn(
                [
                    (0.055, 0.84),
                    (0.098, 0.96),
                    (0.069, 1.39),
                    (0.128, 1.74),
                    (0.068, 1.82),
                    (0.1, 1.98),
                    (0.021, 2.13),
                ],
                BRASS,
                "metal",
                8,
                (x + sign * dx, -13.096, 0),
            )
        m.box(x + sign * width * 0.41, -13.01, 0.59, 0.18, 0.24, 2.43, BRASS, "metal")
        m.stick((x, -13.17, 3.12), (x + sign * 0.78, -13.17, 2.57), 0.13, BRONZE, "metal")
    for i in range(5):
        w = width * (1.12 - 0.166 * i)
        h = 3.03 + 0.35 * i
        m.box(x, -11.87, h, w, 2.5 - i * 0.36, 0.094, BRASS, "metal")
        m.box(x, -11.87, h + 0.086, w - 0.28, 2.27 - i * 0.36, 0.271, GOLD, "metal")
    for dx in (-0.32, 0, 0.32):
        m.turn(
            [(0.14, 0), (0.22, 0.11), (0.16, 0.24), (0.18, 0.37), (0.034, 0.92 - abs(dx))],
            BRASS,
            "metal",
            10,
            (x + dx, -11.87, 4.78),
        )


def swayambhunath(after):
    m = Model()
    m.turn([(13.25, -0.55), (13.25, 0.21), (13.16, 0.29), (12.58, 0.29), (12.58, 0.94)], BAND, "stone", 96)
    dome(m, 12.57, 0.92, 8.99, after, False)
    for side in sides(m):
        if side == 1:
            swayambhu_shrine(m, -1.31, 2.32)
            swayambhu_shrine(m, 1.34, 2.58)
        else:
            swayambhu_shrine(m, 0, 2.62)
    for i in range(64):
        if min(i % 16, 16 - i % 16) <= (2 if 12 < i < 20 else 1):
            continue
        m.angle = i * tau / 64
        for h in (0.34, 0.89, 1.51):
            m.box(0, -13, h, 1.29, 0.33, 0.095, IRON, "metal")
        m.box(-0.61, -13, 0.29, 0.068, 0.07, 1.33, BRONZE, "metal")
        m.box(0, -13, 1.63, 1.28, 0.48, 0.065, IRON, "metal")
        for x in (-0.42, -0.14, 0.14, 0.42):
            m.turn(
                [(0.045, 0.96), (0.042, 1.025), (0.125, 1.045), (0.125, 1.4), (0.048, 1.42), (0.048, 1.54)],
                BRONZE,
                "metal",
                8,
                (x, -13, 0),
            )
    m.angle = 0
    harmika(m, 9.75, 5.66, 4.65, False)
    # Thirteen circular gilded rings with deep dark reveals, behind four pentagonal toranas.
    m.turn([(2.78, 14.42), (0.68, 25.3)], "564032", "metal", 64)
    for i in range(13):
        z, r = 14.52 + i * 0.819, 3.05 - i * 0.159
        m.turn([(r - 0.38, z), (r, z + 0.1), (r - 0.073, z + 0.49), (r - 0.52, z + 0.52)], BRASS, "metal", 64)
    for _ in sides(m):
        m.box(0, -2.97, 14.5, 3.86, 0.17, 1.69, GOLD, "metal")
        for sign in (-1, 1):
            m.stick((sign * 1.92, -3.09, 16.16), (0, -3.09, 17.6), 0.17, BRASS, "metal")
            m.box(sign * 1.9, -3.09, 14.49, 0.115, 0.14, 1.72, BRASS, "metal")
        m.add(
            [(-1.93, -3.06, 16.15), (1.93, -3.06, 16.15), (0.06, -3.06, 17.62), (-0.06, -3.06, 17.62)],
            GOLD,
            "metal",
        )
        for x, z in [
            (-2.62, 14.54),
            (2.62, 14.54),
            (-1.19, 14.8),
            (-0.4, 14.8),
            (0.4, 14.8),
            (1.19, 14.8),
            (0, 16.15),
            (0, 17.55),
        ]:
            m.turn(
                [(0.16, 0), (0.27, 0.11), (0.11, 0.36), (0.17, 0.57), (0.023, 0.89)],
                BRASS,
                "metal",
                10,
                (x, -3.11, z),
            )
        for x in np.linspace(-3, 3, 32):
            m.box(x, -3.126, 14.26, 0.097, 0.12, 0.32, BRONZE, "metal")
    parasol(m, 30.78, 1)
    flags(m, 25.53, False)
    m.export("swayambhunath_after" if after else "swayambhunath", 30.78)


def prayer_wheels(m):
    # 147 five-wheel chambers, with three bays open for the northern entrance.
    m.turn([(48.92, -0.53), (48.92, 0.1), (0.01, 0.1)], "bf9980", "brick", 150)
    for i in range(150):
        if abs(75 - i) < 2:
            continue
        m.angle = i * tau / 150
        m.box(0, -48.5, 0.08, 2.05, 0.69, 0.58, LIME, "lime")
        m.box(0, -48.5, 1.36, 2.05, 0.69, 0.44, WASH, "lime")
        m.box(0, -48.5, 1.79, 2.05, 0.78, 0.087, BAND, "lime")
        m.box(0, -48.26, 0.61, 2.04, 0.18, 0.8, DARK)
        m.box(-0.96, -48.5, 0.63, 0.2, 0.69, 0.76, LIME, "lime")
        m.box(0, -48.83, 1.28, 1.8, 0.08, 0.18, RED)
        m.box(0, -48.85, 1.39, 1.8, 0.06, 0.046, YELLOW)
        if i == 73:
            m.box(0.96, -48.5, 0.63, 0.2, 0.69, 0.76, LIME, "lime")
        for x in (-0.71, -0.365, -0.02, 0.325, 0.67):
            m.turn(
                [(0.079, 0.65), (0.148, 0.74), (0.148, 1.17), (0.08, 1.31)],
                "bb9258",
                "metal",
                6,
                (x, -48.62, 0),
            )
            m.turn([(0.155, 0.835), (0.155, 0.895)], GOLD, "metal", 6, (x, -48.62, 0))
    m.angle = 0


def mandala(m):
    # Three crossed rectangular terraces. The lowest measures 82.36 × 82.03 m.
    for layer, (radius, core, arm) in enumerate([(41.015, 33.0, 20), (33.45, 28, 16), (27.5, 23.4, 12.6)]):
        z = 0.1 + 2.1 * layer
        m.box(0, 0, z, core * 2, core * 2, 2.1, WASH, "lime")
        m.box(0, 0, z + 2.1, core * 2 - 0.42, core * 2 - 0.42, 0.035, "c9b5a2", "stone")
        for side in sides(m):
            r = radius + (0.165 if layer == 0 and side % 2 else 0)
            m.box(0, -(core + r) / 2, z, arm * 2, r - core, 2.1, WASH, "lime")
            m.box(0, -(core + r) / 2 + 0.21, z + 2.1, arm * 2 - 0.42, r - core, 0.035, "c9b5a2", "stone")
            for sign in (-1, 1):
                m.box(sign * (core + arm) / 2, -core, z + 1.82, core - arm, 0.22, 0.14, BAND, "lime")
                m.box(sign * arm, -(core + r) / 2, z + 1.82, 0.22, r - core, 0.14, BAND, "lime")
            m.box(0, -r, z + 1.82, arm * 2, 0.22, 0.14, BAND, "lime")
            if side == 2:
                for j in range(10):
                    m.box(0, -r - 3.04 + j * 0.32, z, 4.1, 0.325, 0.21 * (j + 1), LIME, "stone")
                for sign in (-1, 1):
                    m.stick(
                        (sign * 2.13, -r - 3.17, z + 0.29), (sign * 2.13, -r, z + 2.35), 0.28, WHITE, "stone"
                    )
                    if layer == 1:
                        m.box(sign * 2.94, -r - 2.76, z, 1.35, 1.35, 1.01, LIME, "stone")
                        guardian(m, sign * 2.94, -r - 2.76, z + 1.01, True)
    # Six small chaityas stand on the terraces, four on the north and two on the south.
    for y, z in [(37, 2.2), (30, 4.3), (-37, 2.2)]:
        for sign in (-1, 1):
            x = sign * 11.4
            for i in range(3):
                m.box(x, y, z + i * 0.29, 2.9 - i * 0.26, 2.9 - i * 0.26, 0.29, LIME, "lime")
            m.turn(
                [
                    (1.02, 0.87),
                    (1.16, 1.28),
                    (1.05, 1.67),
                    (0.83, 1.9),
                    (0.53, 2.06),
                    (0.53, 2.49),
                    (0.67, 2.58),
                    (0.08, 3.92),
                ],
                WASH,
                "lime",
                20,
                (x, y, z),
            )
            m.turn([(0.14, 3.8), (0.27, 3.93), (0.21, 4.17), (0.03, 4.6)], GOLD, "metal", 12, (x, y, z))
    m.turn(
        [
            (19.7, 6.4),
            (19.7, 6.8),
            (19.02, 7),
            (18.61, 7.06),
            (18.61, 8.04),
            (18.81, 8.09),
            (18.81, 8.26),
            (18.19, 8.32),
        ],
        LIME,
        n=108,
    )
    for i in range(108):
        m.angle = i * tau / 108
        m.box(0, -18.6, 7.14, 0.48, 0.05, 0.69, DARK)
        m.box(0, -18.64, 7.81, 0.66, 0.13, 0.09, BAND, "lime")
        m.turn(
            [(0.12, 7.16), (0.14, 7.26), (0.076, 7.42), (0.113, 7.53), (0.02, 7.68)],
            STONE,
            "stone",
            6,
            (0, -18.57, 0),
        )
    m.angle = 0


def boudha(after):
    m = Model()
    prayer_wheels(m)
    mandala(m)
    dome(m, 18.29, 8.31, 12.45, after, True)
    harmika(m, 20.52, 8.06, 5.64, True)
    for i in range(13):
        # EERI figure 7-12 identifies steps 9–11. The precise displacement is unknown.
        shift = {8: 0.16, 9: 0.31, 10: 0.19}.get(i, 0) if after else 0
        width = 8.11 - i * 0.48
        z = 26.26 + i * 0.745
        m.box(shift, -shift, z, width, width, 0.747, GOLD, "metal")
        m.box(shift, -shift, z - 0.004, width + 0.041, width + 0.041, 0.061, BRONZE, "metal")
        for side in sides(m):
            offset = 1 if side in (0, 3) else -1
            y = -width / 2 - shift * (1 if side in (0, 1) else -1)
            for x in np.linspace(-width / 2 + 0.25, width / 2 - 0.25, round(width / 0.58)):
                m.box(x + shift * offset, y, z + 0.065, 0.024, 0.034, 0.674, BRONZE, "metal")
    parasol(m, 43.45, 1.32)
    flags(m, 36.55, True)
    m.export("boudha_after" if after else "boudha", 43.45)


if __name__ == "__main__":
    for after in (False, True):
        swayambhunath(after)
        boudha(after)
