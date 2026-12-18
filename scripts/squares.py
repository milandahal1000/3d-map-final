"""Stone temples of Patan and Bhaktapur. Local east, north, up before map rotation."""

from itertools import pairwise
from math import cos, pi, sin, tau

import numpy as np
from landmark_models import DARK, GOLD, IRON, TRIM, WOOD, Model, sides

ASH = "9d9386"
EDGE = "b6aa95"
SHADE = "786f63"
BRASS = "a8814e"


def courses(m, x, y, z, layers):
    for width, height, color in layers:
        m.box(x, y, z, width, width, height, color, "stone")
        z += height


def post(m, x, y, z, h, r=0.14):
    # Octagonal shafts, stepped bases, flared capitals.
    m.turn(
        [
            (r * 1.36, 0),
            (r * 1.36, 0.07),
            (r, 0.13),
            (r, 0.18),
            (r * 1.1, 0.18),
            (r * 1.1, 0.22),
            (r, 0.24),
            (r, h - 0.23),
            (r * 1.18, h - 0.2),
            (r * 1.18, h - 0.15),
            (r * 1.53, h - 0.07),
            (r * 1.53, h),
        ],
        ASH,
        "stone",
        8,
        (x, y, z),
    )
    m.box(x, y, z + h - 0.05, r * 3.25, r * 3.25, 0.08, EDGE, "stone")


def arcade(m, x, y, z, span):
    """Scalloped lintel underside between two posts, open below."""
    a = span / 2
    shape = [
        (-a, 0),
        (-a * 0.62, 0.02),
        (-a * 0.55, 0.08),
        (-a * 0.46, 0.09),
        (-a * 0.32, 0.18),
        (0, 0.22),
        (a * 0.32, 0.18),
        (a * 0.46, 0.09),
        (a * 0.55, 0.08),
        (a * 0.62, 0.02),
        (a, 0),
    ]
    for (u, b), (v, c) in pairwise(shape):
        left, right = x + u, x + v
        p, q = (left, y - 0.164, z + b), (right, y - 0.164, z + c)
        back_p, back_q = (left, y + 0.164, z + b), (right, y + 0.164, z + c)
        m.add(
            [
                [p, q, (right, y - 0.164, z + 0.38), (left, y - 0.164, z + 0.38)],
                [back_q, back_p, (left, y + 0.164, z + 0.38), (right, y + 0.164, z + 0.38)],
                [p, back_p, back_q, q],
            ],
            ASH,
            "stone",
        )


def gallery(m, bays, pitch, z, height, after=False):
    r = bays * pitch / 2
    h = height - 0.73
    for _ in sides(m):
        for i in range(bays):
            x = i * pitch - r
            post(m, x, -r, z, h)
            arcade(m, x + pitch / 2, -r, z + h, pitch)
            if after and i in (0, bays - 1):
                # Ranjitkar, fig. 7: crossed timber props just behind the columns.
                for sign in [-1, 1]:
                    m.stick(
                        (x + pitch / 2 + sign * 0.49, -r + 0.25 + sign * 0.08, z),
                        (x + pitch / 2 - sign * 0.42, -r + 0.25 + sign * 0.08, z + h + 0.18),
                        0.14,
                        TRIM,
                    )
        for x in np.linspace(-r, r, 6 * bays, endpoint=False):
            m.box(x, -r - 0.2, z + h + 0.39, 0.115, 0.13, 0.11, EDGE, "stone")
    width = r * 2
    courses(
        m,
        0,
        0,
        z + h + 0.35,
        [
            (width + 0.42, 0.14, SHADE),
            (width + 0.58, 0.05, EDGE),
            (width + 0.74, 0.09, ASH),
            (width + 0.91, 0.052, SHADE),
            (width + 0.73, 0.048, EDGE),
        ],
    )


def doorway(m, x, y, z, closed):
    m.box(x, y, z, 0.89, 0.06, 1.45, SHADE if closed else DARK, "stone")
    for dx in (-0.5, 0.5):
        m.box(x + dx, y - 0.06, z, 0.13, 0.12, 1.5, EDGE, "stone")
        m.box(x + dx, y - 0.08, z + 1.31, 0.19, 0.17, 0.1, ASH, "stone")
    arch = [(x + 0.48 * cos(t), y - 0.085, z + 1.45 + 0.42 * sin(t)) for t in np.linspace(0, pi, 13)]
    for a, b in pairwise(arch):
        m.stick(a, b, 0.121, EDGE, "stone")
        m.add(
            [(a[0], y - 0.035, z + 1.32), a, b, (b[0], y - 0.035, z + 1.32)],
            SHADE if closed else DARK,
            "stone",
        )


def gajura(m, x, y, z, h):
    # A ring of lotus petals around the foot of the gilded vessel.
    m.turn(
        [
            (h * r, h * u)
            for r, u in [
                (0.27, 0),
                (0.2, 0.12),
                (0.3, 0.21),
                (0.33, 0.41),
                (0.29, 0.53),
                (0.16, 0.64),
                (0.22, 0.66),
                (0.11, 0.76),
                (0.15, 0.8),
                (0.055, 0.86),
                (0.08, 0.93),
                (0.01, 1),
            ]
        ],
        GOLD,
        "metal",
        16,
        (x, y, z),
    )
    for t in np.arange(10) * tau / 10:
        m.turn(
            [(0.035 * h, 0.06 * h), (0.114 * h, 0.2 * h), (0.025 * h, 0.32 * h)],
            BRASS,
            "metal",
            6,
            (x + 0.29 * h * cos(t), y + 0.29 * h * sin(t), z),
        )


def shikhara(m, z, top, r, width, finish):
    # Seven projections on each face taper together towards the cornice.
    profile = [
        (-0.78, -0.78),
        (-0.59, -0.78),
        (-0.59, -0.86),
        (-0.42, -0.86),
        (-0.42, -0.94),
        (-0.26, -0.94),
        (-0.26, -1),
        (0.26, -1),
        (0.26, -0.94),
        (0.42, -0.94),
        (0.42, -0.86),
        (0.59, -0.86),
        (0.59, -0.78),
        (0.78, -0.78),
    ]
    for _ in sides(m):
        last = []
        for u in np.linspace(0, 1, 15):
            scale = r * (1 - 0.44 * u**2.4)
            ring = [(scale * x, scale * y, z + (top - z) * u) for x, y in profile]
            if last:
                for i in range(len(ring) - 1):
                    m.add([last[i], last[i + 1], ring[i + 1], ring[i]], ASH if i % 2 == 0 else EDGE, "stone")
            last = ring
    courses(m, 0, 0, top - 0.08, [(width, 0.12, SHADE), (width + 0.13, 0.1, EDGE), (width + 0.21, 0.07, ASH)])
    neck = finish - top
    m.turn(
        [
            (width * a, top + neck * b)
            for a, b in [
                (0.5, 0.04),
                (0.48, 0.2),
                (0.42, 0.34),
                (0.3, 0.37),
                (0.39, 0.4),
                (0.37, 0.43),
                (0.22, 0.49),
            ]
        ],
        ASH,
        "stone",
        24,
    )
    gajura(m, 0, 0, top + 0.48 * neck, 0.52 * neck)
    m.stick((-0.42, 0, top + 0.27 * neck), (-0.42, 0, finish - 0.08), 0.03, BRASS, "metal")
    for dx in (-0.15, 0.15):
        m.stick((-0.42, 0, finish - 0.39), (-0.42 + dx, 0, finish - 0.3), 0.026, BRASS, "metal")
        m.stick((-0.42 + dx, 0, finish - 0.3), (-0.42 + dx, 0, finish - 0.18), 0.026, BRASS, "metal")


def guardian(m, x, y, z, elephant=False):
    """Simplified silhouettes of stair guardians, facing towards the visitor."""
    courses(m, x, y, z, [(0.77, 0.09, ASH), (0.71, 0.08, EDGE)])
    for sign in (-1, 1):
        for dy in (-0.21, 0.21):
            m.turn([(0.12, 0.15), (0.08, 0.4), (0.12, 0.63)], ASH, "stone", 8, (x + sign * 0.15, y + dy, z))
        m.turn(
            [(0.04, 0.74), (0.11, 0.95), (0.08, 1.05), (0.01, 1.11)],
            EDGE,
            "stone",
            8,
            (x + sign * 0.22, y - 0.2, z),
        )
        m.turn(
            [(0.028, 0.93), (0.044, 0.99), (0.01, 1.02)], SHADE, "stone", 8, (x + sign * 0.105, y - 0.48, z)
        )
    m.turn(
        [(0.16, 0.38), (0.31, 0.55), (0.33, 0.71), (0.19, 0.85), (0.02, 0.89)], ASH, "stone", 12, (x, y, z)
    )
    m.turn(
        [(0.18, 0.56), (0.25, 0.79), (0.28, 0.94), (0.21, 1.08), (0.06, 1.15), (0.01, 1.17)],
        ASH,
        "stone",
        12,
        (x, y - 0.24, z),
    )
    if elephant:
        m.stick((x, y - 0.45, z + 0.94), (x, y - 0.53, z + 0.31), 0.14, ASH, "stone")
        m.stick((x, y - 0.53, z + 0.32), (x + 0.16, y - 0.53, z + 0.39), 0.12, ASH, "stone")
        for sign in (-1, 1):
            m.stick(
                (x + sign * 0.12, y - 0.43, z + 0.82),
                (x + sign * 0.16, y - 0.59, z + 0.59),
                0.046,
                EDGE,
                "stone",
            )
    else:
        m.turn(
            [(0.07, 0.77), (0.14, 0.8), (0.14, 0.91), (0.08, 0.96), (0.01, 0.96)],
            EDGE,
            "stone",
            10,
            (x, y - 0.48, z),
        )
        m.turn([(0.075, 1.13), (0.09, 1.18), (0.02, 1.26)], EDGE, "stone", 8, (x, y - 0.24, z))


def garuda(m):
    m.angle = -pi / 2
    y = 13.68
    courses(m, 0, y, -0.48, [(1.4, 0.72, ASH), (0.6, 6.34, EDGE), (0.74, 0.16, ASH), (0.94, 0.15, EDGE)])
    m.turn(
        [(0.39, 6.89), (0.66, 7.09), (0.71, 7.32), (0.58, 7.5), (0.3, 7.51)], SHADE, "stone", 20, (0, y, 0)
    )
    m.turn(
        [
            (0.27, 7.5),
            (0.46, 7.66),
            (0.31, 8.1),
            (0.38, 8.5),
            (0.15, 8.74),
            (0.22, 8.8),
            (0.25, 9.05),
            (0.12, 9.24),
            (0.02, 9.3),
        ],
        BRASS,
        "metal",
        16,
        (0, y, 0),
    )
    for sign in (-1, 1):
        m.stick((sign * 0.31, y, 8.52), (sign * 0.36, y - 0.29, 8.14), 0.17, BRASS, "metal")
        m.stick((sign * 0.36, y - 0.29, 8.14), (0, y - 0.44, 8.48), 0.16, GOLD, "metal")
        for i in range(7):
            m.stick(
                (sign * (0.12 + i * 0.04), y + 0.19, 8.56),
                (sign * (0.36 + i * 0.114), y + 0.28, 7.5 + i * 0.049),
                0.126,
                GOLD,
                "metal",
            )
    m.angle = 0


def terrace(m, bays, pitch, z, height):
    # The corner domes and pyramidal axial roofs each span one bay.
    inner = bays * pitch / 2
    outer = inner + pitch
    h = height - 0.73
    for _ in sides(m):
        for x in (-outer, -inner, -pitch / 2, pitch / 2, inner):
            post(m, x, -outer, z, h, 0.12)
        for x in (0, -outer + pitch / 2, outer - pitch / 2):
            arcade(m, x, -outer, z + h, pitch)
        for offset in (0, 0.53):
            m.box(0, -outer, z + offset, 2 * outer, 0.14, 0.1, ASH, "stone")
        for x in (-inner, inner):
            m.box(x, -outer + pitch / 2, z + h + 0.19, 0.25, pitch, 0.26, SHADE, "stone")
            m.box(x, -outer + pitch / 2, z + h + 0.46, 0.38, pitch, 0.1, EDGE, "stone")
        for x in np.linspace(-outer + 0.1, outer - 0.1, round(outer * 11)):
            for sign in (-1, 1):
                m.stick(
                    (x - 0.075 * sign, -outer, z + 0.1),
                    (x + 0.075 * sign, -outer, z + 0.54),
                    0.043,
                    ASH,
                    "stone",
                )
        for x in np.linspace(-outer, outer, bays + 3)[:-1]:
            m.box(x, -outer, z, 0.12, 0.18, 0.64, EDGE, "stone")
        if bays == 5:
            m.box(0, -outer, z + 1.17, outer * 2, 0.06, 0.047, IRON, "metal")
            for x in np.linspace(-outer, outer, 8)[:-1]:
                m.box(x, -outer, z + 0.62, 0.042, 0.04, 0.55, IRON, "metal")
        y = -outer + pitch / 2
        for x in (0, -y):
            courses(
                m,
                x,
                y,
                z + h + 0.36,
                [(1.78, 0.11, SHADE), (1.89, 0.1, ASH), (1.99, 0.06, EDGE), (2.1, 0.065, SHADE)],
            )
            if x:
                m.turn(
                    [(0.83, 0), (0.75, 0.1), (0.64, 0.13), (0.59, 0.33), (0.46, 0.47), (0.24, 0.56)],
                    ASH,
                    "stone",
                    16,
                    (x, y, z + h + 0.69),
                )
            else:
                courses(
                    m,
                    x,
                    y,
                    z + h + 0.69,
                    [
                        (1.36, 0.09, ASH),
                        (1.16, 0.08, EDGE),
                        (0.97, 0.11, ASH),
                        (0.81, 0.1, EDGE),
                        (0.76, 0.09, SHADE),
                        (0.58, 0.1, ASH),
                    ],
                )
            gajura(m, x, y, z + h + 1.24, 0.73)


def patan(after):
    m = Model()
    # S. R. Tiwari, pp. 2–6: 15.75 m paving, seven/five/three bays and 8+8+4+1 gajuras.
    courses(
        m,
        0,
        0,
        -0.48,
        [
            (15.75, 0.56, ASH),
            (14.12, 0.66, ASH),
            (14.28, 0.11, EDGE),
            (11.56, 0.48, SHADE),
            (11.79, 0.1, EDGE),
            (10.14, 0.35, ASH),
            (10.31, 0.1, EDGE),
        ],
    )
    for side in sides(m):
        for x in np.arange(-5.64, 5.7, 0.21):
            if side in (1, 2) and abs(x) < 0.78:
                continue
            for sign in (-1, 1):
                m.stick((x - sign * 0.11, -5.795, 0.9), (x + sign * 0.11, -5.795, 1.31), 0.046, EDGE, "stone")
        if side in (1, 2):
            for start, end, low, high, n in [
                (7.86, 7.14, 0.08, 0.85, 4),
                (7.14, 5.895, 0.85, 1.43, 3),
                (5.895, 5.155, 1.43, 1.88, 3),
            ]:
                d = (start - end) / n
                for i in range(n):
                    m.box(
                        0,
                        -start + (i + 0.5) * d,
                        low,
                        1.38,
                        d,
                        (high - low) * (i + 1) / n,
                        ASH if i % 2 else EDGE,
                        "stone",
                    )
        if side == 1:
            for sign in (-1, 1):
                for y, z in [(-7.36, 0.85), (-5.63, 1.43)]:
                    courses(m, sign * 1.15, y, 0, [(0.95, z - 0.12, ASH), (1.02, 0.12, EDGE)])
                    guardian(m, sign * 1.15, y, z)
    pitch = 1.37
    z = 1.88
    for bays, height in [(7, 3.09), (5, 2.87), (3, 2.62)]:
        r = (bays - 2) * pitch / 2
        if bays == 7:
            m.box(0, 0, z, r * 2, r * 2, height - 0.24, ASH, "stone")
        elif bays == 5:
            for w, d in [(2 * r, pitch), (pitch, 2 * r), (3.38, 3.38)]:
                m.box(0, 0, z, w, d, height - 0.23, ASH, "stone")
        else:
            m.turn([(1.15, z), (1.15, z + height - 0.23)], ASH, "stone", 8)
        for side in sides(m):
            if bays == 7:
                for i in range(-2, 3):
                    doorway(m, i * pitch, -r - 0.01, z + 0.08, i != 0 or side not in (1, 2))
            else:
                doorway(m, 0, -(r if bays == 5 else 1.15) - 0.01, z + 0.08, side != 1)
        gallery(m, bays, pitch, z, height, after)
        if bays != 7:
            terrace(m, bays, pitch, z, height)
        z += height
    shikhara(m, z, 15.75, 1.83, 2.08, 19.67)
    for _ in sides(m):
        for x in (-0.47, 0.47):
            post(m, x, -2.09, z, 1.17, 0.098)
        arcade(m, 0, -2.09, z + 1.17, 0.94)
        courses(m, 0, -1.94, z + 1.54, [(1.44, 0.14, ASH), (1.53, 0.09, EDGE)])
        m.turn([(0.68, 0), (0.5, 0.09), (0.38, 0.31), (0.17, 0.48)], ASH, "stone", 12, (0, -1.94, z + 1.77))
        gajura(m, 0, -1.94, z + 2.24, 0.58)
        guardian(m, 1.53, -1.6, z)
    garuda(m)
    m.export("patan_after" if after else "patan", 19.67)


def bell(m, x, y, z, h):
    segments = 8 if h < 0.2 else 24
    m.turn(
        [
            (a * h, b * h)
            for a, b in [
                (0.015, -0.1),
                (0.07, -0.04),
                (0.06, 0.16),
                (0.32, 0.18),
                (0.44, 0),
                (0.48, 0),
                (0.48, 0.04),
                (0.4, 0.13),
                (0.32, 0.52),
                (0.3, 0.57),
                (0.32, 0.61),
                (0.17, 0.69),
                (0.1, 0.75),
                (0.08, 0.92),
                (0.03, 1),
            ]
        ],
        "826849",
        "metal",
        segments,
        (x, y, z),
    )
    for u, r in [(0.07, 0.45), (0.52, 0.32)]:
        m.turn(
            [(r * h, h * u), ((r + 0.02) * h, (u + 0.02) * h), (r * h, (u + 0.04) * h)],
            BRASS,
            "metal",
            segments,
            (x, y, z),
        )


def taleju_bell(m):
    # The larger bell north of the temple is distinct from the one on the plinth.
    m.box(0, 7.7, -0.48, 8, 5.8, 2.74, ASH, "stone")
    m.box(0, 7.7, 2.26, 8.08, 5.86, 0.12, EDGE, "stone")
    y = 6.35
    for i in (-1, 1):
        m.box(i * 2.07, y, 2.38, 0.77, 0.8, 3.43, EDGE, "stone")
        m.box(i * 2.07, y, 5.68, 1.02, 1.04, 0.22, WOOD)
        m.stick((i * 0.16, y, 4.99), (i * 0.67, y, 5.83), 0.065, BRASS, "metal")
        m.stick((i * 2.07, y, 5.54), (i * 2.81, y, 6.13), 0.17, WOOD)
    bell(m, 0, y, 3.69, 1.74)
    m.box(0, y, 5.83, 5.6, 1.1, 0.29, WOOD)
    for dx in np.linspace(-2.68, 2.68, 18):
        m.box(dx, y, 5.99, 0.1, 2.44, 0.12, TRIM)
    m.box(0, y, 6.05, 5.96, 2.53, 0.14, "ab3a2a")
    for i in range(8):
        m.box(0, y, 6.19 + i * 0.052, 6.04 - 0.32 * i, 2.59 - 0.31 * i, 0.06, "8b6144", "tile")
    m.stick((0, y, 6.57), (0, y, 7.2), 0.055, IRON, "metal")


def vatsala_base(m, after):
    # Korn's 2.25 m plinth plus 0.6 m platform. Widths from Basukala's BKT0100 plan.
    # Leave a 1.36 m slot in the west edge of each course for the steps.
    z = -0.48
    for width, height, color in [
        (9.46, 1.28, ASH),
        (9.6, 0.11, EDGE),
        (7.44, 0.11, SHADE),
        (7.35, 0.48, ASH),
        (7.6, 0.11, EDGE),
        (6.1, 0.51, ASH),
        (6.24, 0.13, EDGE),
        (5, 0.47, ASH),
        (5.14, 0.13, EDGE),
    ]:
        r = width / 2
        m.box((r - 2) / 2, 0, z, r + 2, width, height, color, "stone")
        for sign in (-1, 1):
            m.box(-(r + 2) / 2, sign * (r + 0.68) / 2, z, r - 2, r - 0.68, height, color, "stone")
        z += height
    m.angle = -pi / 2
    for i in range(14):
        m.box(
            0,
            -5.1 + (i + 0.5) * 3.1 / 14,
            -0.1,
            1.36,
            3.1 / 14,
            0.1 + (i + 1) * z / 14,
            EDGE if i % 2 else ASH,
            "stone",
        )
    for sign in (-1, 1):
        for i, (y, z) in enumerate([(-4.48, 0.91), (-3.43, 1.61)]):
            courses(m, sign * 1.14, y, -0.1, [(0.95, z + 0.01, ASH), (1.03, 0.09, EDGE)])
            guardian(m, sign * 1.14, y, z, elephant=i == 0)
    if not after:
        for x in (1.74, 3.05):
            m.box(x, -3.98, 0.91, 0.32, 0.32, 1.93, EDGE, "stone")
            m.box(x, -3.98, 2.78, 0.46, 0.44, 0.12, ASH, "stone")
            m.turn([(0.18, 0), (0.15, 0.14), (0.05, 0.33)], SHADE, "stone", 12, (x, -3.98, 2.89))
        bell(m, 2.395, -3.98, 1.91, 0.92)
        m.box(2.395, -3.98, 2.82, 1.85, 0.4, 0.43, ASH, "stone")
        m.box(2.395, -3.98, 3.23, 2.03, 0.44, 0.09, EDGE, "stone")
        m.turn(
            [(0.36, 0), (0.25, 0.19), (0.14, 0.47), (0.01, 0.68)], SHADE, "stone", 12, (2.395, -3.98, 3.32)
        )
    m.angle = 0


def vatsala_porticos(m, z):
    for _ in sides(m):
        # The projected guardians and the reliefs are simplified to their silhouettes.
        guardian(m, 0, -1.43, z + 3.59)
        m.turn(
            [(0.26, 0), (0.23, 0.16), (0.12, 0.47), (0.21, 0.63), (0.11, 0.78), (0.02, 0.93)],
            EDGE,
            "stone",
            12,
            (0, -1.94, z + 0.36),
        )
        for t in np.linspace(0, pi, 11):
            m.box(0.245 * cos(t), -1.18, z + 4.99 + 0.29 * sin(t), 0.09, 0.37, 0.13, EDGE, "stone")
        # Four open porticos and four round corner pavilions.
        for x in (-0.52, 0.52):
            post(m, x, -2.14, z + 0.34, 1.13, 0.078)
        arcade(m, 0, -2.14, z + 1.47, 1.04)
        courses(m, 0, -1.92, z, [(1.31, 0.17, ASH), (1.56, 0.11, EDGE), (1.42, 0.1, ASH)])
        courses(
            m,
            0,
            -1.92,
            z + 1.81,
            [
                (1.43, 0.1, SHADE),
                (1.62, 0.07, EDGE),
                (1.35, 0.14, ASH),
                (1.09, 0.17, ASH),
                (1.16, 0.07, EDGE),
                (0.93, 0.13, SHADE),
                (0.73, 0.14, EDGE),
                (0.82, 0.08, SHADE),
                (0.52, 0.14, ASH),
            ],
        )
        gajura(m, 0, -1.92, z + 2.85, 0.52)
        x, y = 1.79, -1.79
        for i in range(8):
            t = i * pi / 4
            post(m, x + 0.36 * cos(t), y + 0.36 * sin(t), z + 0.13, 0.87, 0.065)
        m.turn(
            [
                (0.57, 0),
                (0.53, 0.14),
                (0.04, 0.14),
                (0.04, 0.94),
                (0.48, 0.94),
                (0.57, 1.03),
                (0.58, 1.16),
                (0.51, 1.2),
                (0.53, 1.28),
                (0.38, 1.33),
                (0.46, 1.43),
                (0.36, 1.56),
                (0.41, 1.62),
                (0.19, 1.98),
                (0.23, 2.05),
                (0.12, 2.2),
                (0.01, 2.42),
            ],
            ASH,
            "stone",
            16,
            (x, y, z),
        )
        m.turn([(0.33, 0), (0.36, 0.13), (0.19, 0.61), (0.08, 0.78)], SHADE, "stone", 12, (x, y, z + 1.89))


def bhaktapur(after):
    m = Model()
    taleju_bell(m)
    vatsala_base(m, after)
    if after:
        # The 2 May photograph shows the small bell gone, loose masonry below the steps.
        rng = np.random.default_rng(2072)
        for i in range(540):
            r = rng.random() ** 0.5
            t = rng.uniform(0, tau)
            x, y = r * cos(t), r * sin(t)
            if i < 180:
                x, y, z = 2.1 * x, 2.1 * y, 2.85
            else:
                x, y, z = -6.8 + 1.64 * x, -1.38 + 3.52 * y, 0
            m.angle = rng.uniform(0, pi)
            c, s = cos(m.angle), sin(m.angle)
            m.box(
                x * c + y * s,
                y * c - x * s,
                z - 0.04 + rng.uniform(0, 0.96) * (1 - r),
                rng.uniform(0.28, 0.83),
                rng.uniform(0.2, 0.44),
                rng.uniform(0.12, 0.35),
                rng.choice([ASH, EDGE, SHADE, "c9b699"]),
                "stone",
            )
        m.export("bhaktapur_after", 7.2)
        return
    m.box(0, 0, 2.85, 3.02, 3.02, 2.54, ASH, "stone")
    gallery(m, 3, 1.52, 2.85, 2.86)
    for side in sides(m):
        doorway(m, 0, -1.53, 2.91, side != 3)
        if side == 3:
            for x in np.linspace(-0.39, 0.39, 11):
                m.box(x, -1.58, 2.94, 0.035, 0.06, 1.41, WOOD)
        for x in np.linspace(-2.54, 2.54, 22):
            m.stick((x, -2.65, 5.61), (x, -2.65, 5.42), 0.018, BRASS, "metal")
            bell(m, x, -2.65, 5.31, 0.12)
        for x in np.linspace(-2.32, 2.32, 30):
            m.box(x, -2.39, 5.91, 0.061, 0.14, 0.22, EDGE, "stone")
            m.box(x, -2.51, 2.51, 0.088, 0.095, 0.11, EDGE, "stone")
    courses(m, 0, 0, 5.71, [(5.15, 0.14, ASH), (4.98, 0.06, EDGE), (4.78, 0.22, SHADE), (4.98, 0.1, EDGE)])
    shikhara(m, 6.23, 11.84, 1.84, 1.92, 15.7)
    vatsala_porticos(m, 6.23)
    m.export("bhaktapur", 15.7)


if __name__ == "__main__":
    for damaged in (False, True):
        patan(damaged)
        bhaktapur(damaged)
