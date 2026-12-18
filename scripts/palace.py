"""Basantapur and palace studies from the April 2015 map and refs/ photo sets.

Dimensions are estimates in local metres. Aftershocks are included. The precise
placement of lost fabric, repairs and bracing is illustrative.
"""

from math import cos, pi, sin

import numpy as np
from landmark_models import (
    BAND,
    BRICK,
    DOOR,
    GOLD,
    LIME,
    STONE,
    TRIM,
    WOOD,
    Model,
    debris,
    pinnacle,
    roof,
    screen,
    sides,
)


def tower(after):
    m = Model()
    # The lower storeys sit in the south palace wall. Four roofs above the main window.
    m.box(0, 0, -0.4, 14.2, 14.6, 9.5, BRICK, "brick")
    for z in (0.23, 2.4, 3.1, 5.7, 8.35):
        m.box(0, 0, z, 14.39, 14.8, 0.19, WOOD)
    for _ in sides(m):
        for x in [-4.6, 0.0, 4.6]:
            screen(m, x, -7.35, 0.7, 1.55, 1.15, DOOR)
        for x in [-5.1, 5.1]:
            screen(m, x, -7.35, 3.8, 1.5, 1.22)
        m.box(0, -7.62, 3.61, 5.94, 0.74, 3.14, DOOR)
        for x in [-2, 0, 2]:
            screen(m, x, -8.0, 4.22, 1.62, 1.92, WOOD)
        for x in np.linspace(-6.7, 6.7, 15):
            m.stick((x, -7.32, 5.96), (x * 1.12, -8.67, 8.28), 0.215, WOOD)
    tiers = [
        (8.4, 17.9, 11.9, 2.27),
        (13.9, 15.53, 10.5, 1.85),
        (18.4, 14.55, 9.12, 1.76),
        (22.95, 12.9, 1.7, 2.16),
    ]
    for i, (z, width, top, rise) in enumerate(tiers):
        if after and i == 2:
            debris(m, 5.1, 15.8, 330, True)
            for x in [-4.4, 3.3]:
                m.stick((x, -3.5, 15.66), (x + 0.6, -3.2, 17.1), 0.24, WOOD)
            break
        support = tiers[i - 1][2] if i else 14.2
        if i:
            tz, _, _, tr = tiers[i - 1]
            base = tz + tr
            m.box(0, 0, base, support, support, z - base + 0.05, BRICK, "brick")
            for _ in sides(m):
                for x in np.linspace(-support * 0.42, support * 0.42, 7):
                    screen(m, x, -support / 2 - 0.03, base + 0.42, support * 0.107, z - base - 0.84, DOOR)
                m.box(0, -support / 2, base + 0.25, support + 0.52, 0.54, 0.14, WOOD)
        roof(m, z, width, top, rise, support, "94644b", False)
    if not after:
        pinnacle(m, 25.11, 0.89, GOLD)
    m.export("basantapur_tower_after" if after else "basantapur_tower", None if after else 26.0)


def crack(m, x, y, z, scale):
    # Zigzag in front of the masonry, with no inference of structural failure.
    p = (x, y, z)
    for dx, dz in [(-0.12, 0.46), (0.24, 0.24), (-0.15, 0.52), (0.28, 0.39), (-0.17, 0.46)]:
        q = (p[0] + dx * scale, y, p[2] + dz * scale)
        m.stick(p, q, 0.045 * scale, DOOR)
        p = q


def kumari(after):
    m = Model()
    # The inner court is roughly 6.5 x 7 m, offset slightly north within the block.
    for i in sides(m):
        w, d, inside = (21.22, 26.35, 3.10 if i == 0 else 3.84) if i % 2 == 0 else (26.35, 21.22, 3.26)
        depth = d / 2 - inside
        y = -d / 2
        facade = w if i % 2 == 0 else 6.96
        offset = 0 if i % 2 == 0 else 0.37 * (-1 if i == 3 else 1)
        m.box(offset, y + depth / 2, -0.43, facade, depth, 8.15, BRICK, "brick")
        for z in (0.0, 2.43, 4.87, 7.37):
            m.box(0, y, z, w + 0.18, 0.26, 0.21, DOOR if z else STONE)
        # Eaves sweep up to the ridge and down into the courtyard.
        r = w / 2 + 1.17
        back = 3.04 if i % 2 == 0 else 3.25
        a = np.array([[-r, y - 1.17, 7.67], [r, y - 1.17, 7.67]])
        b = np.array([[-r + 5.62, y + 4.45, 9.4], [r - 5.62, y + 4.45, 9.4]])
        c = np.array([[offset - back, -inside + 0.22, 7.93], [offset + back, -inside + 0.22, 7.93]])
        for l, h in [(a, b), (b, c)]:
            m.add([l[0], l[1], h[1], h[0]], "995f47", "tile")
            m.add(np.array([l[1], l[0], h[0], h[1]]) - [0, 0, 0.02], WOOD)
        m.box(0, y - 1.14, 7.44, 2 * r, 0.16, 0.23, WOOD)
        for x in np.arange(-w / 2 + 0.35, w / 2, 0.88):
            m.stick((x, y, 6.54), (x, y - 1.02, 7.55), 0.148, DOOR)
        for x in np.linspace(-w * 0.414, w * 0.414, 7 if i % 2 == 0 else 9):
            if i != 2 or abs(x) > 0.8:
                screen(m, x, y - 0.04, 0.39, 1.18, 1.65, DOOR, False)
            for z in [2.94, 5.44]:
                width = 1.62 if z < 4 else 1.89
                screen(m, x, y - 0.04, z, width, 1.34, DOOR)
                if z < 4:
                    for side in (-1, 1):
                        m.stick((x + side * 0.73, y - 0.23, z + 1.44), (x, y - 0.23, z + 1.91), 0.17, DOOR)
        if i == 2:  # Northern entrance facing the square
            screen(m, 0, y - 0.17, 0.36, 1.89, 2.14, TRIM, False)
            for side in (-1, 1):
                m.stick((side * 0.92, y - 0.39, 2.56), (0, y - 0.41, 3.28), 0.21, TRIM)
                m.box(side * 1.92, y - 0.75, -0.29, 1.0, 1.16, 0.83, STONE, "stone")
                m.turn(
                    [(0.36, 0.54), (0.37, 1.13), (0.22, 1.58), (0.34, 1.89), (0.24, 2.12), (0.025, 2.21)],
                    LIME,
                    offset=(side * 1.92, y - 0.75, 0),
                )
                m.turn([(0.34, 1.72), (0.4, 1.74), (0.35, 1.78)], "bc3d2d", offset=(side * 1.92, y - 0.75, 0))
            for j in range(3):
                m.box(0, y - 1.08 + j * 0.36, -0.12, 2.51, 0.36, 0.24 + j * 0.12, STONE, "stone")
            for x in [-1.42, 0, 1.42]:
                screen(m, x, y - 0.36, 5.44, 1.16, 1.37, TRIM)
            m.stick((0, y - 0.58, 6.96), (0, y - 1.34, 8.4), 0.16, GOLD, "metal")
            if after:
                crack(m, 4.53, y - 0.029, 2.72, 0.95)
                crack(m, -7.36, y - 0.029, 5.11, 1.04)
        m.angle += pi
        for x in [-1.94, 0, 1.94]:
            for z in (2.91, 5.34):
                screen(m, x, inside - 0.05, z, 1.24, 1.51)
    m.export("kumari_ghar_after" if after else "kumari_ghar", 9.4)


def column(m, x, y):
    m.box(x, y, 3.34, 1.01, 1.01, 0.91, BAND, "lime")
    profile = [
        (0.52, 4.2),
        (0.53, 4.32),
        (0.39, 4.41),
        (0.43, 4.51),
        (0.376, 4.63),
        (0.327, 12.01),
        (0.38, 12.03),
        (0.39, 12.12),
        (0.37, 12.23),
        (0.49, 12.39),
        (0.49, 12.51),
    ]
    m.turn(profile, LIME, n=16, offset=(x, y, 0))
    m.box(x, y, 12.49, 1.11, 1.11, 0.19, LIME, "lime")
    for sign in [-1, 1]:
        m.stick((x + sign * 0.26, y - 0.28, 12.1), (x + sign * 0.44, y - 0.39, 12.47), 0.106, BAND, "lime")


def hall_window(m, x, y, z, r, h):
    glass = "39484d"
    m.box(x, y, z, 2 * r, 0.09, h, glass)
    for t in np.arange(12) * pi / 12:
        a, b = t, t + pi / 12
        x1, z1 = x + r * cos(a), z + h + r * sin(a)
        x2, z2 = x + r * cos(b), z + h + r * sin(b)
        m.add(
            [
                (x1, y - 0.048, z + h - 0.1),
                (x1, y - 0.048, z1),
                (x2, y - 0.048, z2),
                (x2, y - 0.048, z + h - 0.1),
            ],
            glass,
        )
        m.stick((x1, y - 0.13, z1), (x2, y - 0.13, z2), 0.19, LIME, "lime")
        if t > 0 and t < pi:
            m.stick((x, y - 0.1, z + h), (x1, y - 0.1, z1), 0.043, "768389")
    for sign in [-1, 1]:
        m.box(x + sign * r, y - 0.09, z, 0.19, 0.22, h, LIME, "lime")
    for p in [-0.66, -0.33, 0, 0.33, 0.66]:
        m.box(x + p * r, y - 0.09, z, 0.044, 0.061, h, "7c888c")
    for p in np.linspace(z, z + h, 7):
        m.box(x, y - 0.09, p, 2 * r, 0.092, 0.056, "718081")


def gaddi(after):
    m = Model()
    # South-facing main hall, the west portico over the square and the north annex.
    m.box(0, -10.34, -0.45, 45.62, 15.17, 3.91, BAND, "lime")
    m.box(1.14, -9.25, 3.46, 38.68, 12.86, 10.41, LIME, "lime")
    m.box(-17.95, 7.71, -0.4, 6.86, 20.55, 11.78, LIME, "lime")
    for side in [-1, 1]:
        mid = side * 19.42
        if side == -1:
            for y in [-16.73, -3.56]:
                m.box(mid, y, 3.45, 6.51, 1.21, 10.65, LIME, "lime")
            m.box(mid, -10.14, 13.67, 6.51, 14.39, 0.43, LIME, "lime")
            m.box(-19.19, -10.14, 3.45, 0.58, 12.19, 10.25, LIME, "lime")
        else:
            m.box(mid, -10.14, 3.45, 6.51, 14.39, 10.65, LIME, "lime")
        for d in [-2.81, 2.81]:
            m.box(mid + d, -17.49, 3.41, 0.76, 0.77, 9.37, LIME, "lime")
            column(m, mid + d * 0.69, -17.62)
        hall_window(m, mid, -17.39, 4.07, 1.04, 3.79)
        m.box(mid, -17.39, 9.91, 1.86, 0.13, 2.41, "37474a")
        for z in [3.5, 9.42, 12.63, 13.31]:
            m.box(mid, -10.22, z, 6.81, 15.61, 0.22, BAND, "lime")
        for sign in [-1, 1]:
            m.stick((mid + sign * 3.53, -17.95, 13.71), (mid, -17.95, 14.881), 0.25, LIME, "lime")
        m.box(mid, -10, 14.03, 5.67, 14.44, 0.32, LIME, "lime")
        if after:
            crack(m, mid + side * 1.52, -17.4, 6.68, 2.3)
    # Seven high windows, separated by six pairs of columns (Sonda et al., §3.2).
    for i in range(-3, 4):
        x = 4.6 * i
        hall_window(m, x, -15.74, 4.0, 1.36, 6.41)
        m.box(x, -17.97, 0.56, 1.42, 0.21, 2.39, "475151")
        for sign in [-1, 1]:
            m.box(x + sign * 0.74, -18.04, 0.47, 0.16, 0.24, 2.61, LIME, "lime")
        if i < 3:
            for d in [1.77, 2.83]:
                column(m, x + d, -17.41)
        if not after or abs(i) >= 2:
            m.box(x, -16.83, 12.67, 4.6, 2.57, 1.02, LIME, "lime")
            for z in (12.83, 13.37, 13.73):
                m.box(x, -18.1, z, 4.6, 0.39, 0.13, BAND, "lime")
            for j in range(-4, 5):
                m.box(x + j * 0.51, -18.05, 13.21, 0.22, 0.37, 0.23, LIME, "lime")
                m.box(x + j * 0.51, -17.94, 13.76, 0.155, 0.23, 0.71, LIME, "lime")
            m.box(x, -17.95, 14.4, 4.6, 0.35, 0.15, LIME, "lime")
        if after and abs(i) < 2:
            for j in range(13):
                m.box(
                    x + j * 0.32 - 2.11,
                    -16.34 - 0.28 * (j % 5),
                    3.46,
                    0.36,
                    0.43,
                    0.14 + 0.085 * (j % 6),
                    BAND if j % 3 else BRICK,
                    "brick",
                )
    for z in [0.19, 0.51, 3.04, 3.39]:
        m.box(0, -10.34, z, 45.93, 15.42, 0.134, LIME, "lime")
    for x in np.linspace(-16, 16, 105):
        m.turn([(0.097, 3.44), (0.055, 3.68), (0.081, 3.82), (0.05, 4.0)], LIME, n=6, offset=(x, -17.88, 0))
    m.box(0, -17.88, 3.95, 32.52, 0.31, 0.16, LIME, "lime")
    # West face, drawn in a rotated frame looking toward the east.
    m.angle = -pi / 2
    for x in [5.94, 10.34, 14.74]:
        hall_window(m, x, -19.51, 3.85, 1.72, 6.22)
        m.box(x, -19.61, 3.89, 1.96, 0.17, 3.62, "465354")
        for side in [-1, 1]:
            m.stick((x + side * 1.25, -19.76, 7.58), (x, -19.76, 8.03), 0.16, BAND, "lime")
    for x in [3.18, 4.12, 8.15, 12.53, 16.56, 17.49]:
        column(m, x, -22.68)
    for z in [12.62, 13.22, 13.61]:
        m.box(10.34, -21.35, z, 15.72, 3.95, 0.31, LIME, "lime")
    for x in np.linspace(2.99, 17.65, 40):
        m.box(x, -22.95, 13.11, 0.17, 0.44, 0.35, BAND, "lime")
    for x in np.linspace(3.36, 17.34, 16):
        for sign in [-1, 1]:
            m.stick((x - sign * 0.39, -22.91, 3.41), (x + sign * 0.39, -22.91, 4.17), 0.12, LIME, "lime")
    m.box(10.34, -22.92, 4.08, 15, 0.21, 0.19, BAND, "lime")
    for x in [-15.43, -12.34, -9.25, -6.16, -3.07, 0.02]:
        m.box(x, -21.45, 4.97, 1.8, 0.2, 1.87, "475151")
        m.box(x, -21.45, 8.86, 2.22, 0.2, 0.81, "475151")
        m.box(x, -21.45, 8.54, 2.6, 0.31, 0.17, BAND, "lime")
    for x in [-13.14, -5.29]:
        hall_window(m, x, -21.43, 0, 1.47, 2.4)
    m.box(-7.84, -21.38, 7.68, 20.22, 0.54, 0.21, BAND, "lime")
    m.export("gaddi_baithak_after" if after else "gaddi_baithak", 15.0)


def wing(m, west, south, east, north, z, color):
    # A hipped roof with a ridge running down the long axis of each wing.
    rx, ry = (east - west) / 2, (north - south) / 2
    h = min(3.72, min(rx, ry) * 0.43)
    inset = min(rx, ry) - 0.19

    def corners(d, level):
        return np.array(
            [
                [west + d, south + d, level],
                [east - d, south + d, level],
                [east - d, north - d, level],
                [west + d, north - d, level],
            ]
        )

    base = corners(0, z - 0.2)
    eave = corners(0, z)
    top = corners(inset, z + h)
    m.shell(base, eave, WOOD)
    for i in range(4):
        m.add([eave[i - 1], eave[i], top[i], top[i - 1]], color, "tile")
        m.stick(eave[i], top[i], 0.153, TRIM, "tile")
        m.stick(top[i - 1], top[i], 0.18, TRIM, "tile")
        u = eave[i - 1]
        v = eave[i]
        n = int(np.linalg.norm(u - v) / 1.6)
        if n > 2:
            for t in np.linspace(0.09, 0.91, n):
                edge = u * (1 - t) + v * t
                inner = top[i - 1] * (1 - t) + top[i] * t
                end = edge + (inner - edge) * (1.26 / inset) - [0, 0, 1.27]
                m.stick(edge - [0, 0, 0.16], end, 0.15, WOOD)
    m.add(top, TRIM, "tile")


def palace(after):
    m = Model()
    # Approximate roof strips over the court walls of relation 2678582. The tower
    # has its own mesh at (25, -50) in this frame. Gaddi adjoins the southwest.
    wings = [
        (-22.6, -56.4, 18.7, -40.2),
        (31.7, -54.2, 55.0, -42.6),
        (52.0, -57.0, 66.7, -12.4),
        (51.8, -14.3, 63.2, 19.15),
        (25.8, 9.0, 59.5, 19.56),
        (26.9, -49.0, 41.4, 10.63),
        (37.8, -26.7, 53.8, -4.89),
        (5.0, 8.4, 27.54, 20.01),
        (16.3, 17.6, 27.54, 40.58),
        (-1.31, 5.8, 7.89, 57.91),
        (6.93, 32.23, 20.7, 41.37),
        (13.52, 39.1, 20.92, 57.94),
        (6.0, 46.87, 17.4, 57.93),
        (-9.84, -45.85, 3.77, -4.49),
        (-44.25, -8.47, 6.47, 7.12),
        (-37.84, -46.27, -27.46, -5.33),
        (-45.36, -36.6, -7.95, -22.83),
        (-59.94, -33.98, -37.02, -22.41),
        (-58.58, -6.71, -41.92, 6.64),
        (-59.85, -49.41, -20.68, -44.42),
        (-45.03, -48.25, -34.61, -32.56),
    ]
    for i, bounds in enumerate(wings):
        wing(m, *bounds, 10.11 + 0.14 * (i % 3), ("a66a4c", "b97e56", "96634c")[i % 3])
    # West wall is oblique. Orient its eaves separately.
    m.angle = -0.25
    wing(m, -57.93, -44.26, -49.16, -8.58, 10.24, "ae704d")
    m.angle = 0
    if after:
        # Illustrative shoring along the northern and eastern sides of Nasal Chowk.
        for x in [8.0, 10.0, 12.0, 17.0, 19.0, 21.0, 23.0]:
            y = 8.39 + (x - 5.37) * 0.033
            m.stick((x, y - 3.0, 0.02), (x, y + 0.05, 8.59), 0.28, "8b643f")
            m.stick((x, y - 1.55, 4.2), (x, y, 4.2), 0.225, WOOD)
        for y in np.linspace(-35.0, -3.0, 10):
            x = 26.08 + (9.08 - y) * 0.0312
            m.stick((x - 3.32, y, 0.02), (x + 0.07, y, 9.2), 0.26, "8e6743")
        for x in [9.0, 15.0, 20.0]:
            crack(m, x, 8.39 + (x - 5.37) * 0.033 - 0.074, 2.0, 2.87)
    m.export("hanuman_dhoka_after" if after else "hanuman_dhoka", 13.83)


if __name__ == "__main__":
    for damaged in (False, True):
        for build in [tower, kumari, gaddi, palace]:
            build(damaged)
