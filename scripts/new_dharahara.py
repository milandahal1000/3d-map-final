"""Rebuilt Dharahara and the old tower under its protective canopy, in metres."""

from math import cos, pi, sin, tau

import numpy as np
from landmark_models import (
    BAND,
    DARK,
    GOLD,
    IRON,
    LIME,
    STONE,
    Model,
    arch,
    dharahara_base,
)

WHITE = "fffdf7"


def memorial():
    m = dharahara_base(True)
    # The August 2026 photograph shows a glazed cone with radial steel ribs.
    # Approximate the cover to clear the highest part of the estimated broken rim.
    n = 24
    m.turn([(11.2, -0.46), (11.2, 0.61), (10.6, 0.61), (10.6, 0.5)], BAND, "stone", n)
    m.turn([(10.91, 0.61), (0.08, 17.78)], "adccdf", "glass", n)
    for i in range(n):
        m.angle = i * tau / n
        m.stick((10.91, 0, 0.61), (0.08, 0, 17.78), 0.15, BAND, "metal")
    m.angle = 0
    for z in (0.7, 3.2, 6, 8.8, 11.6, 14.4, 16.45):
        r = 10.91 - (z - 0.61) * 10.83 / 17.17
        m.turn([(r + 0.09, z), (r, z + 0.14)], BAND, "metal", n)
    m.turn([(0.36, 17.42), (0.38, 17.6), (0.01, 17.91)], GOLD, "metal", n)
    m.export("dharahara_memorial", 17.91)


def shaft(m):
    # Footing and entrance are estimates. The 82 m operator figure includes the pinnacle.
    m.turn([(13.5, -0.55), (13.5, 0.39), (0.01, 0.39)], STONE, "stone", 80)
    for i in range(8):
        r = 13.2 - i * 0.37
        z = 0.39 + 0.16 * i
        m.turn([(r, z), (r, z + 0.16), (r - 0.42 if i < 7 else 0.01, z + 0.16)], BAND, "stone", 80)
    m.turn([(9.23, 1.67), (9.23, 2.07), (8.44, 2.07), (8.44, 2.47), (8.02, 2.47)], BAND, n=80)
    m.turn([(8.02, 2.47), (5.46, 60.4)], WHITE, n=96)
    for z in np.linspace(11.4, 59.8, 8):
        r = 8.02 - (z - 2.47) * 2.56 / 57.93
        m.turn([(r - 0.04, z - 0.24), (r + 0.23, z), (r + 0.23, z + 0.21), (r - 0.06, z + 0.26)], LIME, n=80)
        m.turn([(r + 0.23, z), (r + 0.32, z + 0.04), (r + 0.32, z + 0.11), (r + 0.23, z + 0.15)], BAND, n=80)
    # Rounded openings along the stairs, seated against the tapered wall.
    for i in range(19):
        z = 8.8 + i * 2.72
        m.angle = pi + i * 2.22
        r = 8.02 - (z - 2.47) * 2.56 / 57.93
        for outer, inner, tint in [(0.51, 0.39, BAND), (0.39, 0.35, LIME), (0.35, 0.005, DARK)]:
            t = np.linspace(0, tau, 25)
            a, b = [
                np.column_stack((w * np.cos(t), -r - 0.07 + 0.044 * w * np.sin(t), z + w * np.sin(t)))
                for w in (outer, inner)
            ]
            m.add(np.stack([a[:-1], a[1:], b[1:], b[:-1]], axis=1), tint, "lime")
    m.angle = -pi / 2
    m.box(0, -8.1, 1.68, 4.2, 0.93, 5.6, BAND, "lime")
    arch(m, -8.65, 1.68, 1.45, 3.44, WHITE)
    m.box(0, -8.52, 7.25, 4.67, 1.36, 0.32, WHITE, "lime")
    m.angle = 0


def gallery(m):
    # Projecting public deck, glass rail and arched openings beneath the dome.
    m.turn(
        [
            (5.45, 60.1),
            (5.99, 60.34),
            (6.09, 60.64),
            (7.94, 61),
            (7.94, 61.73),
            (5.43, 61.73),
            (5.43, 66.37),
            (5.85, 66.55),
            (5.85, 66.89),
            (5.23, 66.98),
            (5.23, 68.62),
            (5.42, 68.78),
            (5.42, 69.04),
            (5.19, 69.25),
        ],
        WHITE,
        n=96,
    )
    m.turn([(7.71, 61.73), (7.71, 63.61)], "92c3db", "glass", 48)
    m.turn([(7.66, 63.58), (7.76, 63.58), (7.76, 63.68), (7.66, 63.68)], IRON, "metal", 48)
    for i in range(48):
        m.angle = tau * i / 48
        m.box(0, -7.71, 61.73, 0.059, 0.072, 1.9, IRON, "metal")
        if i % 4 == 0:
            arch(m, -5.48, 61.73, 0.78, 2.72, BAND)
            m.box(0, -5.55, 61.74, 0.065, 0.06, 2.78, LIME, "lime")
            m.box(0, -5.55, 64.42, 1.59, 0.06, 0.08, LIME, "lime")
    m.angle = 0
    m.turn([(5.19 * cos(t), 69.25 + 4.81 * sin(t)) for t in np.linspace(0, 1.48, 14)], WHITE, n=96)
    m.turn(
        [(1, 73.9), (0.93, 74.35), (0.62, 74.62), (0.44, 75.49), (0.2, 76.11), (0.08, 81.84), (0.012, 82)],
        GOLD,
        "metal",
        32,
    )
    for i in range(14):
        z = 74.35 + i * 0.53
        r = 0.89 * 0.78**i + 0.16
        m.turn([(r * 0.64, z - 0.16), (r, z), (r * 0.64, z + 0.16)], GOLD, "metal", 24)


if __name__ == "__main__":
    tower = Model()
    shaft(tower)
    gallery(tower)
    tower.export("dharahara_today", 82)
    memorial()
