"""Rebuilt Kasthamandap, based on the committee elevation and 2022–24 photographs."""

import numpy as np
from landmark_models import (
    DARK,
    DOOR,
    GOLD,
    STONE,
    TRIM,
    WOOD,
    Model,
    post,
    roof,
    screen,
    sides,
)
from squares import guardian

BRICK = "d4966b"
SAL = "814936"


def porch(m):
    # Twin raised galleries leave the middle three bays open on each side.
    for sign in (-1, 1):
        x = 6.15 * sign
        m.box(x, -7.15, 2.06, 5.84, 3.78, 0.22, WOOD)
        m.box(x, -9.06, 2.13, 5.92, 0.17, 0.13, SAL)
        m.box(x, -9.19, 2.83, 5.96, 0.15, 0.11, SAL)
        for i, u in enumerate(np.linspace(-2.88, 2.88, 49)):
            size = 0.17 if i % 8 == 0 else 0.053
            m.stick((x + u, -9.06, 2.24), (x + u, -9.19, 2.86), size, WOOD if i % 8 else TRIM)
        for u in (-7.7, -5.5, -3.3):
            m.stick((u * sign, -8.8, 1.87), (u * sign, -9.08, 2.12), 0.14, SAL)


def plinth(m):
    m.box(0, 0, -0.46, 18.7, 18.73, 1.28, BRICK, "brick")
    m.box(0, 0, 0.82, 18.74, 18.76, 0.08, STONE, "stone")
    for side in sides(m):
        for i in range(5):
            m.box(0, -10.45 + i * 0.27, -0.24, 2.6, 0.28, 0.42 + i * 0.18, STONE, "stone")
        if side == 1:
            for x in (-1.65, 1.65):
                m.box(x, -9.82, -0.45, 0.78, 0.99, 1.35, STONE, "stone")
                guardian(m, x, -9.82, 0.9)
        for sign in (-1, 1):
            x = sign * 6.16
            for z in (0.14, 1.24):
                m.box(x, -10.4, z, 8.5, 0.1, 0.08, SAL)
            for offset in np.linspace(-4.15, 4.15, 36):
                m.box(x + offset, -10.4, -0.05, 0.078, 0.083, 1.48, "a56c48")


def pavilion(m):
    for x in (-2.24, 2.24):
        for y in (-2.24, 2.24):
            m.box(x, y, 0.9, 0.37, 0.37, 3.67, WOOD)
            m.box(x * 2, y * 2, 0.9, 1.5, 0.75, 3.67, BRICK, "brick")
            m.box(x * 2.17, y * 2 - 0.38 * np.sign(y), 0.9, 0.75, 1.5, 3.67, BRICK, "brick")
    m.box(0, 0, 4.5, 17.75, 17.75, 0.13, DOOR)
    m.box(0, 0, 4.63, 11.5, 11.5, 5.62, BRICK, "brick")
    m.box(0, 0, 7.98, 13.84, 13.84, 0.21, WOOD)
    for side in sides(m):
        for x in (-8.8, -7.7, -5.5, -3.3, -1.1, 1.1, 3.3, 5.5, 7.7):
            post(m, x, -8.8, 0.9, 3.64, SAL)
        porch(m)
        m.box(0, -8.8, 4.36, 17.83, 0.32, 0.17, WOOD)
        # The reconstruction committee reported an extra beam on the eastern porch.
        if side == 1:
            m.box(0, -8.75, 4.17, 17.92, 0.37, 0.19, SAL)
        for x in (-2.44, 0, 2.44):
            screen(m, x, -5.79, 7.22, 0.86, 0.53)
        for x in (-5.68, -3.87, 3.87, 5.68):
            m.box(x, -5.77, 7.08, 0.13, 0.12, 3.17, WOOD)
        for z in (7.12, 7.88, 9.79):
            m.box(0, -5.81, z, 11.69, 0.16, 0.09, WOOD)
        screen(m, 0, -5.78, 8.25, 6.58, 1.62, grille=False)
        for x in np.linspace(-6.71, 6.71, 7, endpoint=False):
            post(m, x, -6.71, 8.19, 2.18, DOOR)
        for x in np.linspace(-6.82, 6.82, 92):
            m.box(x, -6.87, 8.19, 0.046, 0.06, 0.59, SAL)
        for z in (7.97, 8.73):
            m.box(0, -6.87, z, 13.9, 0.16, 0.1, TRIM)
        for x in np.linspace(-6.7, 6.7, 34):
            m.box(x, -6.23, 7.87, 0.1, 1.38, 0.11, SAL)


def upper_lattice(m):
    # Splayed attic screens seen from below the short upper eaves.
    for _ in sides(m):
        a, b = np.array([-2.8, -2.8, 13.15]), np.array([-3.91, -3.91, 14.49])
        flip = np.array([-1, 1, 1])
        m.add([a, a * flip, b * flip, b], DARK)
        for i, t in enumerate(np.linspace(-1, 1, 49)):
            slope = np.array([t, 1, 1])
            m.stick(a * slope, b * slope, 0.12 if i % 8 == 0 else 0.037, SAL)
        for t in np.linspace(0.03, 1, 10):
            edge = a + (b - a) * t
            m.stick(edge, edge * flip, 0.042, WOOD)


def build():
    m = Model()
    plinth(m)
    pavilion(m)
    roof(m, 4.59, 21.52, 11.38, 2.56, 17.6, "d99064")
    roof(m, 10.17, 16.5, 5.57, 3.02, 13.42, "ca8059")
    upper_lattice(m)
    roof(m, 14.42, 9.42, 0.95, 1.63, 5.63, "c17954")
    m.turn([(0.59, 16.04), (0.56, 16.26), (0.24, 16.73)], STONE, "stone", 16)
    m.turn([(0.25, 16.71), (0.28, 16.82), (0.13, 16.9), (0.16, 17.02), (0.03, 17.15)], DOOR, "metal", 16)
    m.turn([(0.07, 17.11), (0.01, 17.2)], GOLD, "metal", 12)
    m.export("kasthamandap_today", 17.2)


if __name__ == "__main__":
    build()
