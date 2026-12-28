"""Make the reusable architectural parts first. A bay is 5 m wide with its
origin on the threshold. The shop datum is 3.5 m, upper storeys are 3 m.
"""

from math import cos, sin, tau
from random import Random

from geometry import EYES, FABRIC, GLASS, LAMP, LATTICE, SIGN, TILE, WOOD, Part, export

TIMBER = "663626"
DARK = "39222a"
GOLD = "e6a153"
CREAM = "f7dcb2"
IRON = "302a32"
CLAY = "a44128"
MILK = "fff6d6"
PALETTE = ["df5243", "40797a", "edaa31", "7f2447", "f8d394", "3f6681", "c35c35"]
SHOPS = ["chai", "cloth", "fruit", "sweets", "metal", "spice"]
FLOORS = ["bahal", "ochre", "jade", "rose", "timber", "lime"]
ROOFS = ["terrace", "gable", "hip", "tank"]


def shop(k):
    p = Part()
    b = p.box
    rng = Random(9 + k)
    accent = [TIMBER, "77253f", "346260", "b83a26", "285660", "9d3819"][k]
    # Recessed stalls, end piers, sill and a walk-up step.
    b(0, 1.75, -3.4, 4.99, 3.5, 3.2, "965440", top=0.69)
    b(0, 1.44, -1.79, 4.58, 2.5, 0.04, "ad5933" if k != 4 else "554236", WOOD, 0.67)
    b(0, 0.09, -0.56, 4.99, 0.18, 2.66, "988075")
    b(0, 0.20, -0.66, 4.99, 0.11, 2.35, "d3b598")
    b(0, 3.14, -0.81, 5, 0.72, 2.04, accent, WOOD)
    b(0, 3.47, 0.13, 5.02, 0.095, 0.48, "b57343")
    b(0, 2.8, 0.16, 4.97, 0.119, 0.31, TIMBER, WOOD)
    for s in (-1, 1):
        b(2.36 * s, 1.52, -0.82, 0.28, 2.88, 2.04, "b57554" if k % 2 else "a56149", top=0.72)
        b(s * 2.16, 1.49, 0.09, 0.19, 2.63, 0.22, accent, WOOD)
        for y, w in [(0.48, 0.27), (0.65, 0.234), (2.51, 0.27), (2.65, 0.39)]:
            b(s * 2.16, y, 0.09, w, 0.119, w, TIMBER, WOOD)
        b(s * 2.16, 2.57, 0.09, 0.30, 0.028, 0.32, GOLD)
        b(s * 2.337, 1.7, 0.22, 0.038, 1.95, 0.047, "e5ad74")
    for j in range(4):
        b(0, 0.83 + 0.49 * j, -1.58, 4.39, 0.075, 0.49, TIMBER, WOOD)
        b(0, 0.84 + 0.49 * j, -1.31, 4.34, 0.037, 0.035, GOLD)
        for i in range(11):
            h = rng.uniform(0.19, 0.405)
            x = (i - 5) * 0.387
            color = rng.choice(PALETTE)
            if k == 1:
                for t in range(3):
                    b(x, 0.94 + j * 0.49 + t * 0.125, -1.536, 0.365, 0.113, 0.352, rng.choice(PALETTE), FABRIC)
            else:
                b(x, 0.87 + j * 0.49 + h * 0.5, -1.508, 0.22, h, 0.231, color, WOOD if k == 4 else 0)
                b(x, 0.87 + j * 0.49 + h * 0.55, -1.383, 0.217, h * 0.37, 0.017, CREAM, front_only=True)
                b(x, 0.87 + j * 0.49 + h, -1.508, 0.25, 0.046, 0.248, accent)
    # Counters and stock vary in silhouette as well as colour.
    if k == 0:
        b(-0.46, 0.726, -0.04, 3.16, 0.945, 0.71, accent, WOOD)
        b(-0.46, 1.24, -0.04, 3.29, 0.09, 0.81, "df9251", WOOD)
        for j in range(13):
            b(-1.91 + j * 0.246, 0.72, 0.329, 0.154, 0.73, 0.03, "996438", WOOD)
        for x in [-1.57, -0.98, -0.42]:
            p.profile(
                x, 1.285, -0.03, [(0, 0.13), (0.19, 0.224), (0.339, 0.156), (0.36, 0.184), (0.4, 0)], GOLD
            )
            p.profile(x, 1.66, -0.03, [(0, 0.066), (0.11, 0.048), (0.11, 0)], TIMBER, 7)
        for i in range(4):
            p.profile(
                0.122 + 0.192 * i, 1.29, 0.12, [(0, 0.049), (0.126, 0.075), (0.14, 0.061), (0.12, 0)], MILK, 7
            )
        for x in [-1.3, 0.435]:
            b(x, 0.516, 0.944, 0.51, 0.097, 0.45, "b97643", WOOD)
            for dx in [-0.17, 0.17]:
                for z in [0.817, 1.061]:
                    b(x + dx, 0.25, z, 0.057, 0.502, 0.057, TIMBER)
    elif k == 1:
        for i in range(10):
            x = -1.884 + i * 0.308
            y = rng.uniform(0.35, 0.97)
            b(x, (y + 2.61) * 0.5, -0.299, 0.292, 2.61 - y, 0.294, PALETTE[i % 7], FABRIC)
            b(x, y + 0.177, -0.149, 0.29, 0.036, 0.03, GOLD)
            b(x, y + 0.098, -0.149, 0.29, 0.085, 0.03, CREAM, LATTICE)
        for i in range(7):
            x = -0.84 + 0.431 * i
            p.profile(
                x,
                0.256,
                0.264,
                [(0, 0.18), (rng.uniform(0.67, 1.221), 0.18), (1.22, 0.06)],
                PALETTE[(i + 1) % 7],
                8,
                FABRIC,
            )
    elif k in (2, 5):
        for i in range(8):
            x = (i % 4) * 0.8 - 1.21
            y = 0.26 if i < 4 else 0.14
            z = -0.24 if i < 4 else 0.55
            h = rng.uniform(0.43, 0.68) + (i < 4) * 0.34
            color = ["edb730", "ce3a16", "88a23b", "ff8230", "93b649", "972619", "ef7026", "a7ba43"][i]
            if k == 2:
                b(x, y + h * 0.5, z, 0.772, h, 0.653, "885032", WOOD)
                for t in range(3):
                    b(x, y + h - t * 0.161, z + 0.332, 0.777, 0.124, 0.055, "d69555", WOOD)
                for j in range(12):
                    p.profile(
                        x + (j % 4 - 1.5) * 0.169,
                        y + h + rng.uniform(0, 0.072),
                        z + (j // 4 - 1) * 0.18,
                        [(-0.066, 0.064), (0.004, 0.097), (0.074, 0.062), (0.092, 0)],
                        color,
                        5,
                    )
            else:
                p.profile(
                    x, y, z, [(0, 0.26), (h - 0.08, 0.331), (h, 0.344), (h + 0.05, 0.302)], "dba76e", 10, FABRIC
                )
                p.profile(x, y + h, z, [(0, 0.307), (0.098, 0.198), (0.252, 0)], color, 10)
    elif k == 3:
        b(0.463, 0.594, -0.03, 3.11, 0.659, 0.74, accent, WOOD)
        for y in [0.93, 1.226, 1.513]:
            b(0.463, y, -0.033, 3.13, 0.053, 0.78, "ffc071")
            for i in range(8):
                b(-0.862 + i * 0.381, y + 0.088, -0.004, 0.345, 0.115, 0.631, [GOLD, "fd9633", "ffe1b3"][i % 3])
        for x in [-1.091, 0.46, 2.018]:
            b(x, 1.227, 0.323, 0.039, 0.585, 0.043, CREAM)
        for i in range(4):
            p.beam((-1.8 + i, 1.94, 0.0), (-1.8 + i, 2.77, 0.0), 0.023, "9b3825")
            p.profile(-1.8 + i, 1.82, 0.0, [(0, 0), (0.143, 0.134), (0.171, 0.11), (0.227, 0.034)], GOLD)
    else:
        b(0, 0.59, -0.1, 3.89, 0.664, 0.785, TIMBER, WOOD)
        for i in range(7):
            h = rng.uniform(0.42, 0.88)
            p.profile(
                -1.59 + i * 0.53,
                0.942,
                -0.041,
                [
                    (0, 0.13),
                    (0.071, 0.182),
                    (0.12, 0.11),
                    (h * 0.63, 0.228),
                    (h * 0.82, 0.092),
                    (h, 0.139),
                    (h, 0.083),
                    (h - 0.07, 0),
                ],
                "e89a4e" if i % 2 else "f3b763",
                12,
            )
        for i in range(3):
            x = -1.38 + i * 1.36
            p.beam((x, 2.17, 0.0), (x, 2.78, 0.0), 0.012, GOLD)
            p.profile(x, 1.93, 0.0, [(0, 0.207), (0.082, 0.183), (0.3, 0.095), (0.366, 0)], GOLD)
    # Warm pendant under the lintel, with a copper reflector.
    for x in [-1.35, 1.35]:
        b(x, 2.644, -0.417, 0.031, 0.36, 0.03, IRON)
        p.profile(x, 2.367, -0.417, [(0, 0.192), (0.113, 0.078), (0.14, 0)], accent, 8)
        p.profile(x, 2.29, -0.417, [(0, 0), (0.018, 0.078), (0.075, 0.081), (0.085, 0)], "ffda86", 8, LAMP)
    return p


def window(kind):
    p = Part()
    b = p.box
    width = [1.14, 1.34, 1.25, 1.16][kind]
    b(0, 0, 0.025, width + 0.142, 1.68, 0.08, "3d2930")
    b(0, 0, 0.101, width, 1.53, 0.115, TIMBER, WOOD)
    b(
        0,
        0,
        0.17,
        width - 0.142,
        1.32,
        0.03,
        ["656179", "f89d4c", "cf8053", "373949"][kind],
        LATTICE if kind == 2 else GLASS,
        1.29,
    )
    for i in [-1, 1]:
        b(i * width * 0.473, 0, 0.18, 0.072, 1.58, 0.115, "7f4934", WOOD)
        b(0, i * 0.74, 0.177, width + 0.089, 0.107, 0.165, TIMBER, WOOD)
        b(0, i * 0.833, 0.158, width + 0.268, 0.073, 0.31, "9e6043", WOOD)
        if kind == 3:
            b(i * (width * 0.5 + 0.175), 0, 0.112, 0.34, 1.58, 0.08, "28746d", WOOD)
            for j in range(8):
                b(i * (width * 0.5 + 0.175), -0.6 + j * 0.172, 0.17, 0.291, 0.06, 0.071, "246159")
    for x in [-0.285, 0, 0.285] if kind == 2 else [0]:
        b(x, 0, 0.21, 0.063, 1.421, 0.087, DARK, WOOD)
    for y in [0.45, -0.46] if kind == 2 else [0.26]:
        b(0, y, 0.218, width, 0.055, 0.072, DARK)
    if kind == 2:
        for y, w in [(0.92, 1.653), (0.989, 1.77), (1.064, 1.84)]:
            b(0, y, 0.13, w, 0.073, 0.41, TIMBER if y < 0.95 else "87442c", WOOD)
        for s in (-1, 1):
            p.beam((s * 0.485, -1.14, 0.03), (s * 0.485, -0.83, 0.264), 0.068, TIMBER, WOOD, 4)
    return p


def balcony(timber):
    p = Part()
    b = p.box
    c = TIMBER if timber else IRON
    b(0, 0, 0.447, 4.45, 0.145, 1.093, c, WOOD)
    for x in [-2.13, -1.05, 0, 1.05, 2.13]:
        p.beam((x, -0.272, 0.018), (x, -0.056, 0.831), 0.059, c, WOOD, 4)
        b(x, 0.482, 0.927, 0.085, 0.957, 0.086, c)
    for y in [0.148, 0.755, 0.943]:
        b(0, y, 0.925, 4.424, 0.06, 0.085, c, WOOD)
        for s in [-1, 1]:
            b(s * 2.14, y, 0.476, 0.062, 0.055, 0.932, c)
    if timber:
        b(0, 0.454, 0.925, 4.24, 0.542, 0.072, "bb7343", LATTICE)
    else:
        for i in range(23):
            b(-2.071 + i * 0.188, 0.46, 0.918, 0.033, 0.825, 0.039, c)
    for s in [-1, 1]:
        for i in range(4):
            b(s * 2.131, 0.464, 0.131 + i * 0.198, 0.05, 0.879, 0.046, c)
    return p


def upper(k):
    p = Part()
    b = p.box
    accent = [TIMBER, CREAM, "2f534c", "e6a976", DARK, "b9a085"][k]
    for y, w, h, d in [(0.023, 5.04, 0.138, 0.29), (2.717, 5.01, 0.052, 0.16), (2.938, 5.084, 0.119, 0.28)]:
        b(0, y, 0.056, w, h, d, accent, WOOD if k in [0, 4] else 0)
    for s in [-1, 1]:
        x = s * 2.39
        b(x, 1.45, 0.055, 0.145, 2.91, 0.128, accent, WOOD)
        if k in [1, 2, 3, 5]:
            for y in [0.177, 2.533]:
                b(x, y, 0.093, 0.203, 0.185, 0.179, accent)
        if k in [0, 4]:
            b(s * 0.833, 1.46, 0.05, 0.078, 2.86, 0.106, TIMBER, WOOD)
    if k in [0, 3, 4]:
        for i in range(15):
            b(-2.346 + i * 0.335, 2.81, 0.191, 0.095, 0.143, 0.186, accent, WOOD)
    if k == 4:
        b(0, 1.51, 0.056, 4.96, 2.641, 0.095, "975133", WOOD)
    if k in [2, 5]:
        for x in [-1.37, 1.37]:
            b(x, 2.46, 0.274, 1.73, 0.109, 0.624, accent)
    if k == 3:
        b(0, 0.49, 0.037, 4.77, 0.28, 0.133, "87422b", LATTICE)
    return p


def roof(k):
    p = Part()
    b = p.box
    b(0, 0.063, -2.37, 5.12, 0.184, 5.59, TIMBER if k in [1, 2] else "b2866b", WOOD)
    if k in (0, 3):
        for z in [0.044, -4.885]:
            b(0, 0.367, z, 4.99, 0.47, 0.139, "b6724c" if k == 3 else "d8a475")
            b(0, 0.625, z, 5.075, 0.066, 0.207, "714835")
        for s in [-1, 1]:
            b(s * 2.409, 0.394, -2.42, 0.153, 0.47, 4.89, "b27056")
        if k == 3:
            b(0.83, 0.744, -2.11, 2.87, 1.36, 2.29, "c98b61")
            b(0.83, 1.437, -2.11, 3.13, 0.165, 2.48, "614034")
            p.profile(
                0.81,
                1.53,
                -1.83,
                [(0, 0.642), (0.14, 0.699), (1.154, 0.699), (1.314, 0.5), (1.42, 0.36), (1.42, 0)],
                "30303a",
                16,
            )
            for i in range(4):
                p.profile(0.81, 1.71 + i * 0.26, -1.83, [(0, 0.72), (0.06, 0.72)], "171925", 16)
            p.beam((-0.92, 0.0, -0.53), (-0.92, 2.77, -0.53), 0.038, IRON)
            for i in range(4):
                b(-0.92, 2.32 + i * 0.115, -0.53, 1.18 - i * 0.17, 0.024, 0.027, IRON)
        return p
    pitched(p, 0, 0.17, -2.18, 2.572, 2.958, 1.312, k == 2)
    for i in range(9):
        x = -2.25 + i * 0.5625
        p.beam((x, -0.46, 0.03), (x, 0.185, 0.639), 0.064, TIMBER, WOOD, 4)
    return p


def pitched(p, x, y, z, w, d, h, hip=True):
    ridge = w * 0.44 if hip else w
    a, b = (x - ridge, y + h, z), (x + ridge, y + h, z)
    for side in [-1, 1]:
        left, right = (x - w, y, z + side * d), (x + w, y, z + side * d)
        p.face([left, right, b, a] if side > 0 else [right, left, a, b], "bf5d39", TILE)
        p.box(x, y, z + side * d, w * 2 + 0.07, 0.155, 0.164, DARK, WOOD)
        p.box(x, y + 0.067, z + side * d, w * 2 + 0.148, 0.074, 0.178, "dc7643")
        p.beam(left, a, 0.057, CLAY)
        p.beam(right, b, 0.057, CLAY)
        l, r = (x + side * w, y, z + d), (x + side * w, y, z - d)
        p.face([l, r, b] if side > 0 else [r, l, a], "b85633", TILE)
    p.beam(a, b, 0.124, "aa4829", WOOD, 8)


def sign(i):
    p = Part()
    if i < 16:
        p.box(0, 0, 0, 4.08, 0.708, 0.132, DARK)
        p.box(0, 0, 0.077, 3.98, 0.655, 0.032, "ffffff", SIGN + i, front_only=True)
    else:
        p.box(0, 0.369, 0.583, 0.052, 0.063, 1.296, IRON)
        p.box(0, 0, 0.702, 0.125, 0.62, 1.034, DARK)
        for s in (-1, 1):
            p.face(
                [
                    (s * 0.068, -0.277, 0.702 + s * 0.485),
                    (s * 0.068, -0.277, 0.702 - s * 0.485),
                    (s * 0.068, 0.277, 0.702 - s * 0.485),
                    (s * 0.068, 0.277, 0.702 + s * 0.485),
                ],
                "ffffff",
                SIGN + i,
            )
    return p


def awning(color):
    p = Part()
    for i in range(12):
        x = -2.166 + 0.361 * i
        tone = color if i % 2 == 0 else "ffdfb3"
        p.face([(x, 0, 1.071), (x + 0.361, 0, 1.071), (x + 0.361, 0.351, 0.086), (x, 0.351, 0.086)], tone)
        p.box(x + 0.181, -0.082, 1.075, 0.361, 0.172, 0.053, tone)
    for x in (-2.11, 2.11):
        p.beam((x, -0.333, 0.022), (x, 0.0, 1.06), 0.024, IRON)
    return p


def span(kind):
    p = Part()
    rng = Random(82)
    # One metre between sockets, scaled along local X by the assembler.
    for j in range(4 if kind == "bundle" else 1):
        n = 26 if kind == "flags" else 16
        sag = [0.46, 0.52, 0.71, 0.87][j]
        for i in range(n):

            def cord(t, j=j, sag=sag):
                return (t, j * 0.127 - 4 * sag * t * (1 - t), j * 0.075)

            x, y, z = cord(i / n)
            a, b, c = cord((i + 1) / n)
            for dz, dy in [(0.012, 0), (0, 0.018)]:
                p.face([(x, y, z), (a, b, c), (a, b + dy, c + dz), (x, y + dy, z + dz)], IRON)
            if kind == "flags":
                v = rng.uniform(0.249, 0.364)
                tone = ["28529b", "f7f0ce", "c53236", "24816a", "e6a523"][i % 5]
                p.face(
                    [
                        (x + 0.002, y - v, 0.121),
                        (a - 0.004, b - v, 0.161),
                        (a - 0.004, b, c),
                        (x + 0.002, y, z),
                    ],
                    tone,
                    FABRIC,
                )
            if kind == "festoon":
                p.box(x, y - 0.032, 0, 0.005, 0.092, 0.045, IRON)
                p.box(x, y - 0.095, 0, 0.008, 0.065, 0.059, "ffe597", LAMP)
    return p


def garden():
    p = Part()
    rng = Random(26)
    p.profile(0, 0, 0, [(0, 0.112), (0.244, 0.184), (0.265, 0.206), (0.319, 0.201), (0.32, 0)], "be5d35")
    for j in range(21):
        a = j * 2.4
        h = rng.uniform(0.22, 0.606)
        r = rng.uniform(0.198, 0.366)
        u, v = cos(a), sin(a)
        p.face(
            [
                (0, 0.294, 0),
                (u * r * 0.56 - v * 0.062, 0.31 + h * 0.86, v * r * 0.56 + u * 0.062),
                (u * r, 0.313 + h * 0.73, v * r),
                (u * r * 0.56 + v * 0.062, 0.31 + h, v * r * 0.56 - u * 0.062),
            ],
            rng.choice(["537133", "80a54b", "4e842d", "375c37", "71983b"]),
        )
        if j % 3 == 0:
            p.profile(
                u * r * 0.74, 0.33 + h * 0.98, v * r * 0.74, [(-0.064, 0), (0, 0.074), (0.067, 0)], "ff8824", 5
            )
    return p


def pole():
    p = Part()
    p.profile(0, 0, 0, [(0, 0.116), (7.47, 0.077), (7.47, 0)], "877d75", 9)
    p.box(0.196, 3.235, 0, 0.361, 0.579, 0.272, "5c6168")
    for i in range(3):
        p.box(0.19, 3.27 + i * 0.059, 0.145, 0.211, 0.029, 0.02, IRON)
    for y in [5.64, 6.93]:
        p.box(0, y, 0, 1.54, 0.082, 0.074, IRON)
        for x in [-0.653, -0.251, 0.251, 0.653]:
            p.profile(
                x, y, 0, [(0, 0.035), (0.124, 0.034), (0.173, 0.089), (0.2, 0.035), (0.27, 0)], "424043", 7
            )
    for y in [1.0, 1.5, 2.0, 4.3, 4.39, 4.48, 5.2, 6.33]:
        p.profile(0, y, 0, [(0, 0.119), (0.066, 0.119)], "393941", 9)
    p.beam((0.0, 4.41, 0.0), (1.0, 4.963, 0.0), 0.042, IRON)
    p.box(1.13, 4.952, 0, 0.61, 0.107, 0.29, IRON)
    p.box(1.15, 4.89, 0, 0.482, 0.052, 0.215, "ffe4ac", LAMP)
    return p


def chaitya():
    p = Part()
    for i in range(3):
        p.box(0, 0.25 + i * 0.48, 0, 8.2 - i, 0.51, 8.2 - i, "9b6651" if i < 2 else CREAM)
        p.box(0, 0.478 + i * 0.48, 0, 8.32 - i, 0.09, 8.32 - i, "d5a06a")
    rings = [(i * 0.26, 3.1 * (1 - (i / 12) ** 2) ** 0.5) for i in range(13)]
    p.profile(0, 1.47, 0, rings, MILK, 32)
    p.box(0, 4.371, 0, 2.235, 0.216, 2.235, CLAY)
    p.box(0, 5.055, 0, 1.938, 1.216, 1.938, "ffffff", EYES)
    p.box(0, 5.666, 0, 2.17, 0.176, 2.17, "9f2d14")
    p.profile(0, 5.741, 0, [(0, 1.039), (2.335, 0.182)], GOLD, 16)
    for i in range(13):
        r = 1.083 - 0.069 * i
        p.profile(0, 5.784 + i * 0.176, 0, [(0, r), (0.044, r), (0.107, r - 0.08)], "ffd464", 16)
    p.profile(0, 8.056, 0, [(0, 0.174), (0.161, 0.468), (0.229, 0.467), (0.331, 0.117), (0.673, 0)], GOLD, 16)
    # Saffron scallops follow the dome's curvature.
    last = None
    for i in range(97):
        a = i * tau / 96
        h = 1.58 + 0.74 * abs(sin(a * 6))
        r = 3.133 * (1 - (h / 3.12) ** 2) ** 0.5
        point = (cos(a) * r, 1.47 + h, sin(a) * r)
        if last:
            p.beam(last, point, 0.038, "eca12a", sides=4)
        last = point
    for i in range(11):
        x = (i - 5) * 0.49
        p.profile(
            x,
            1.452,
            3.143,
            [(0, 0.164), (0.062, 0.163), (0.086, 0.09), (0.424, 0.09), (0.472, 0.158), (0.529, 0)],
            "c58435",
            8,
        )
    for h in [1.473, 1.992]:
        p.box(0, h, 3.145, 5.51, 0.067, 0.218, "923321", WOOD)
    return p


def marigolds():
    p = Part()
    for i in range(49):
        x = i * 0.084 - 2.016
        y = -0.295 * abs(sin(i * tau / 32.0))
        for j in range(1 if i % 8 else 4):
            p.profile(
                x,
                y - j * 0.097,
                0,
                [(-0.065, 0.033), (0, 0.079), (0.064, 0.033)],
                ["f66712", "ff9e17", "f79514"][i % 3],
                5,
            )
    return p


def placard():
    p = Part()
    for i in range(3):
        w = 0.319 + i * 0.031
        h = 0.378 + i * 0.082
        y = 0.22 * i
        x = 0.1 * (-1) ** i
        p.box(x, y, i * 0.008, w, h, 0.012, "deccac")
        p.box(x, y + 0.115, i * 0.008 + 0.012, w * 0.92, 0.119, 0.006, "edc888", SIGN + 24 + i, front_only=True)
        for j in range(4):
            p.box(
                x,
                y - 0.039 * j,
                i * 0.008 + 0.012,
                w * 0.74 - j * 0.03,
                0.015,
                0.007,
                "653e31",
                front_only=True,
            )
    return p


def generate():
    parts = {}
    for i, name in enumerate(SHOPS):
        parts["shop_" + name] = shop(i)
    for i, name in enumerate(FLOORS):
        parts["upper_" + name] = upper(i)
    for i, name in enumerate(ROOFS):
        parts["roof_" + name] = roof(i)
    for i in range(4):
        parts[f"window_{i}"] = window(i)
    for i in range(22):
        parts[f"sign_{i}"] = sign(i)
    for name in ["flags", "bundle", "festoon"]:
        parts[name] = span(name)
    parts["balcony_wood"] = balcony(True)
    parts["balcony_iron"] = balcony(False)
    parts["awning_red"] = awning("a3322d")
    parts["awning_green"] = awning("266b61")
    parts["planter"] = garden()
    parts["pole"] = pole()
    parts["chaitya"] = chaitya()
    parts["toran"] = marigolds()
    parts["notices"] = placard()
    export(parts)


if __name__ == "__main__":
    generate()
