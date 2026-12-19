"""Build the landmark studies. Local east, north, up in metres until glTF export."""

from functools import cache
from itertools import pairwise
from math import cos, pi, sin, tau
from pathlib import Path

import numpy as np
import trimesh as tm
from PIL import Image
from trimesh.visual.material import PBRMaterial
from trimesh.visual.texture import TextureVisuals

OUTPUT = Path(__file__).resolve().parents[1] / "godot/models"
LIME = "f6f2e8"
BAND = "d7ceba"
IRON = "373439"
WOOD = "54352b"
DOOR = "332320"
DARK = "211919"
GOLD = "edb451"
STONE = "aa9682"
BRICK = "b96246"
TILE = "bb7357"
TRIM = "894638"


@cache
def material(kind):
    if kind == "glass":
        return PBRMaterial(
            name="lm_glass", baseColorFactor=[210, 229, 247, 65], alphaMode="BLEND",
            doubleSided=True, roughnessFactor=0.18, metallicFactor=0.05,
        )
    # All microtexture is generic, including the joints. No photographic pixels.
    rng = np.random.default_rng(1)
    y, x = np.mgrid[0:256, 0:256]
    tone = rng.normal(222, 8, x.shape)
    if kind in ("brick", "stone"):
        nx, ny = (32, 12.8) if kind == "brick" else (64, 32)
        row = (y / ny).astype(int)
        u = (x + row * nx // 2) % 256
        tone += rng.normal(0, 15, (20, 8))[row, u // nx]
        tone[(u % nx == 0) | (y % ny < 1.2)] *= 0.72
    elif kind == "tile":
        tone += 19 * np.sin(x * tau / 16)
        tone -= 65 * np.exp(-(y % 32) / 5)
        tone += rng.normal(0, 10, (8, 16))[y // 32, x // 16]
    elif kind == "timber":
        tone += rng.normal(0, 12, 256)[x]
    elif kind == "lime":
        tone += rng.normal(10, 4, 256)[x]
    image = Image.fromarray(tone.clip(0, 255).astype("uint8")).convert("RGB")
    return PBRMaterial(
        name="lm_" + kind,
        baseColorTexture=image,
        roughnessFactor=0.42 if kind == "metal" else 0.92,
        metallicFactor=0.42 if kind == "metal" else 0,
    )


@cache
def colour(hexcode):
    srgb = np.frombuffer(bytes.fromhex(hexcode), dtype=np.uint8) / 255
    return [*np.rint(((srgb + 0.055) / 1.055) ** 2.4 * 255).astype(int), 255]


class Model:
    def __init__(self):
        self.parts = {}
        self.angle = 0

    def add(self, faces, color, kind="timber"):
        # One group of quads per surface type. Orient repeated bays around the centre.
        v = np.asarray(faces, dtype=float).reshape(-1, 4, 3)
        if self.angle:
            c, s = cos(self.angle), sin(self.angle)
            v = v @ [[c, s, 0], [-s, c, 0], [0, 0, 1]]
        self.parts.setdefault(kind, []).append((v, colour(color)))

    def box(self, x, y, z, w, d, h, color, kind="timber"):
        """Box (centre X/Y, bottom Z)."""
        bottom = np.array(
            [
                [x - w / 2, y - d / 2, z],
                [x + w / 2, y - d / 2, z],
                [x + w / 2, y + d / 2, z],
                [x - w / 2, y + d / 2, z],
            ]
        )
        self.shell(bottom, bottom + [0, 0, h], color, kind)

    def shell(self, bottom, top, color, kind="timber"):
        self.add(
            [bottom[::-1], top, *[[bottom[i - 1], bottom[i], top[i], top[i - 1]] for i in range(4)]],
            color,
            kind,
        )

    def stick(self, a, b, width, color, kind="timber"):
        """Square strut or rail between two points."""
        axis = np.subtract(b, a, dtype=float)
        axis /= np.linalg.norm(axis)
        u = np.cross(axis, [1.0, 0.0, 0.0] if abs(axis[2]) > 0.99 else [0.0, 0.0, 1.0])
        u *= width / (2 * np.linalg.norm(u))
        v = np.cross(axis, u)
        rect = np.array([-u - v, u - v, u + v, -u + v])
        self.shell(rect + a, rect + b, color, kind)

    def turn(self, profile, color, kind="lime", n=48, offset=(0.0, 0.0, 0.0)):
        """Lathe (radius, height) rings, ordered bottom to top."""
        t = np.arange(n + 1) * tau / n
        rings = [
            np.column_stack((r * np.cos(t), r * np.sin(t), z + np.zeros(n + 1))) + offset for r, z in profile
        ]
        for a, b in pairwise(rings):
            self.add(np.stack([a[:-1], a[1:], b[1:], b[:-1]], axis=1), color, kind)

    def export(self, name, expected_height=None):
        scene = tm.Scene()
        count = 0
        for kind, pieces in self.parts.items():
            v = np.concatenate([f for f, _ in pieces])
            rgb = np.repeat([c for _, c in pieces], [len(f) * 4 for f, _ in pieces], axis=0)
            side = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0])
            assert np.all(np.linalg.norm(side, axis=1) > 1e-9), (name, kind)
            dominant = np.argmax(abs(side), axis=1)
            uv = v[:, :, [0, 2]].copy()
            uv[dominant == 0, :, 0] = v[dominant == 0, :, 1]
            uv[dominant == 2, :, 1] = v[dominant == 2, :, 1]
            vis = TextureVisuals(uv=uv.reshape(-1, 2) / 2, material=material(kind))
            if kind == "relief":
                photo = Image.open(OUTPUT.parent / "photos/kal_bhairav.jpg")
                vis = TextureVisuals(
                    uv=np.array([[0.23, 0.20], [0.8, 0.20], [0.8, 0.974], [0.23, 0.974]]),
                    material=PBRMaterial(
                        name="relief", baseColorTexture=photo, roughnessFactor=0.87, metallicFactor=0
                    ),
                )
            vis.vertex_attributes["color"] = rgb.astype(np.uint8)
            faces = np.arange(len(v))[:, None] * 4 + [0, 1, 2, 0, 2, 3]
            v = v.reshape(-1, 3)[:, [0, 2, 1]] * [1, 1, -1]
            mesh = tm.Trimesh(v, faces.reshape(-1, 3), visual=vis, process=False)
            assert mesh.area_faces.min() > 1e-10 and np.isfinite(v).all()
            scene.add_geometry(mesh, geom_name="lm_" + name + "_" + kind)
            count += len(mesh.faces)
        assert count < 150000
        if expected_height:
            assert abs(scene.bounds[1, 1] - expected_height) < 0.01
        OUTPUT.mkdir(exist_ok=True, parents=True)
        path = OUTPUT / (name + ".glb")
        path.write_bytes(tm.exchange.gltf.export_glb(scene, include_normals=True))
        print(f"{name}: {count} triangles; height {scene.bounds[1, 1]:.2f} m")


def debris(m, radius, base, n, timber=False):
    rng = np.random.default_rng(2071)
    for _ in range(n):
        m.angle = rng.random() * tau
        r = radius * np.sqrt(rng.random())
        h = rng.uniform(0.1, 0.38)
        m.box(
            0,
            r,
            base - 0.06 + rng.random() * 0.33 * (1 - r / radius),
            h * 1.8,
            h,
            h * 0.72,
            rng.choice([BRICK, TILE, "825042", STONE, TRIM]),
            "brick",
        )
    if timber:
        for _ in range(23):
            m.angle = rng.random() * tau
            r = radius * rng.uniform(-0.6, 0.6)
            m.stick((-rng.uniform(1, 4), r, base + 0.12), (rng.uniform(0, 3), r, base + 0.56), 0.19, WOOD)
    m.angle = 0


def arch(m, y, z, r, height, color):
    # Round-headed opening with a projecting trim.
    m.box(0, y, z, 2 * r, 0.09, height, DARK)
    for t in np.arange(12) * pi / 12:
        a, b = t, t + pi / 12
        x1, z1 = r * cos(a), z + height + r * sin(a)
        x2, z2 = r * cos(b), z + height + r * sin(b)
        m.add(
            [
                (x1, y - 0.05, z + height - 0.1),
                (x1, y - 0.05, z1),
                (x2, y - 0.05, z2),
                (x2, y - 0.05, z + height - 0.1),
            ],
            DARK,
        )
        m.stick((x1, y - 0.08, z1), (x2, y - 0.08, z2), 0.09, color, "lime")
    for sign in [-1, 1]:
        m.box(sign * r, y - 0.08, z, 0.09, 0.1, height, color, "lime")


def dharahara_base(after):
    m = Model()
    # Historical circular podium. Steps lead east to way 169116991.
    m.turn([(11, -0.5), (11, 0.35), (10.9, 0.5), (0.01, 0.5)], STONE, "stone", 80)
    m.turn([(7.45, 0.47), (7.36, 3.05), (7.48, 3.05), (7.48, 3.24), (0.01, 3.24)], "907664", "stone", 80)
    m.angle = pi / 2
    for i in range(16):
        m.box(0, -10.85 + 0.25 * i, 0.45, 1.95, 0.26, 0.05 + 0.174 * (i + 1), "998275", "stone")
        for sign in [-1, 1]:
            m.box(sign * 1.04, -10.85 + 0.25 * i, 0.45, 0.2, 0.26, 0.38 + 0.174 * (i + 1), TRIM, "brick")
    for side in [-1, 1]:
        m.box(side * 0.82, -4.06, 3.24, 0.15, 0.25, 3.96, LIME, "lime")
        for z in (5.47, 6.42, 7.2):
            m.box(side * 0.82, -4.06, z, 0.27, 0.3, 0.09, BAND, "lime")
    m.box(0, -4, 3.24, 1.7, 0.22, 3.96, LIME, "lime")
    arch(m, -4.17, 3.24, 0.59, 1.71, WOOD)
    for z in [5.55, 6.57]:
        m.box(0, -4.15, z + 0.15, 0.57, 0.1, 0.31, IRON)
        for x in [-0.74, 0.74]:
            m.stick((x, -4.2, z + 0.25), (x * 0.72, -4.2, z + 0.56), 0.07, BAND, "lime")
            m.stick((x * 0.72, -4.2, z + 0.56), (0, -4.2, z + 0.78), 0.07, BAND, "lime")
    m.angle = 0
    if after:
        # The broken rim varies around the circumference. Its precise contour is unknown.
        t = np.arange(73) * tau / 72
        rim = 9.4 + 0.95 * np.cos(t * 2) + 0.38 * np.sin(t * 5) + 0.3 * np.sin(t * 19)
        m.turn([(4.05, 3.2), (3.87, rim - 0.67)], "d5c8ac", "lime", 72)
        m.turn([(3.87, rim - 0.67), (3.84, rim), (1.92, rim - 0.26), (1.9, 4), (0.01, 4)], BRICK, "brick", 72)
    return m


def dharahara(after):
    m = dharahara_base(after)
    if after:
        debris(m, 7.15, 3.24, 1100)
        debris(m, 10.7, 0.5, 780)
        m.export("dharahara_after")
        return
    m.turn([(4.05, 3.21), (2.52, 44.72)], LIME, n=80)
    for z in np.linspace(9.24, 44.54, 7):
        r = 4.05 - (z - 3.21) * 0.03686
        m.turn(
            [
                (r - 0.05, z - 0.26),
                (r + 0.1, z - 0.21),
                (r + 0.11, z - 0.14),
                (r + 0.05, z - 0.08),
                (r + 0.19, z + 0.02),
                (r + 0.19, z + 0.16),
                (r + 0.08, z + 0.2),
                (r - 0.05, z + 0.3),
            ],
            BAND,
            n=80,
        )
    t = np.linspace(0, tau, 25)

    def circle(radius, r, z):
        return np.column_stack((radius * np.cos(t), np.full(t.shape, -r - 0.065), z + radius * np.sin(t)))

    for i in range(19):
        z = 7.96 + i * 1.88
        r = 4.05 - (z - 3.21) * 0.03686
        m.angle = pi / 2 + i * 2.32
        for a, b, color in [(0.36, 0.282, BAND), (0.282, 0.233, "90826e"), (0.233, 0.005, DARK)]:
            outer, inner = circle(a, r, z), circle(b, r, z)
            m.add(np.stack([outer[:-1], outer[1:], inner[1:], inner[:-1]], axis=1), color, "lime")
    m.angle = 0
    m.turn(
        [(2.51, 44.51), (3.89, 44.89), (3.89, 45.11), (2.54, 45.11), (2.29, 49.45), (2.29, 53.55)], LIME, n=80
    )
    for z in [49.38, 53.42]:
        m.turn([(2.23, z - 0.17), (2.55, z - 0.03), (2.55, z + 0.12), (2.24, z + 0.22)], BAND)
    for z in [45.12, 46.24, 47.47]:
        m.turn([(3.79, z), (3.84, z), (3.84, z + 0.061), (3.79, z + 0.061), (3.79, z)], IRON, "metal")
    for i in range(144):
        m.angle = i * tau / 144
        full = i % 9 == 0
        m.box(0, -3.806, 45.12, 0.042, 0.05, 2.41 if full else 1.18, IRON, "metal")
        if full:
            m.box(0, -3.31, 44.79, 0.085, 2.13, 0.12, IRON, "metal")
            m.stick((0, -3.81, 47.49), (0, -2.38, 47.98), 0.038, IRON, "metal")
    for i in range(4):
        m.angle = i * pi / 2
        arch(m, -2.33, 50.58, 0.35, 1.06, BAND)
        if i % 2:
            arch(m, -2.56, 45.11, 0.49, 1.8, BAND)
    m.angle = 0
    m.turn(
        [
            (2.22, 53.43),
            (2.38, 53.89),
            (2.39, 54.38),
            (2.23, 54.87),
            (1.86, 55.3),
            (0.83, 56.11),
            (0.35, 56.74),
            (0.26, 57.14),
        ],
        LIME,
    )
    m.turn([(0.4, 56.76), (0.48, 57.13), (0.14, 57.67), (0.045, 61.88)], GOLD, "metal", 24)
    for i in range(9):
        z = 57.54 + i * 0.46
        m.turn([(0.08, z - 0.15), (0.24 - i * 0.018, z), (0.08, z + 0.16)], "805638", "metal", 16)
    m.export("dharahara", 61.88)


def sides(m):
    for i in range(4):
        m.angle = i * pi / 2
        yield i
    m.angle = 0


def screen(m, x, y, z, width, height, color=WOOD, grille=True):
    m.box(x, y, z, width, 0.14, height, DARK)
    for sign in (-1, 1):
        m.box(x + sign * width / 2, y - 0.09, z, 0.1, 0.2, height, color)
    for h in [z - 0.08, z + height]:
        m.box(x, y - 0.08, h, width + 0.32, 0.31, 0.12, color)
        m.box(x, y - 0.09, h + 0.09, width + 0.5, 0.33, 0.045, WOOD)
    if grille:
        for xx in np.arange(0.1, width - 0.06, 0.135):
            m.box(x - width / 2 + xx, y - 0.09, z, 0.035, 0.04, height, WOOD)
        for h in np.arange(0.13, height, 0.19):
            m.box(x, y - 0.113, z + h, width, 0.025, 0.035, WOOD)


def post(m, x, y, z, h, color):
    m.box(x, y, z, 0.2, 0.2, h, color)
    for offset, w, d in [
        (0.04, 0.29, 0.25),
        (0.44, 0.23, 0.08),
        (h - 0.6, 0.26, 0.07),
        (h - 0.46, 0.26, 0.17),
        (h - 0.34, 0.35, 0.1),
        (h - 0.24, 0.44, 0.08),
    ]:
        m.box(x, y, z + offset, w, w, d, color)
    m.box(x, y, z + h - 0.19, 0.78, 0.3, 0.19, color)


def roof(m, z, width, top, rise, support, shade, fringe=True):
    """Four hipped faces with a gently raised corner, ridge caps, rafters and struts."""
    r = width / 2
    inner = top / 2
    for _ in sides(m):

        def edge(u, t):
            radius = r * (1 - t) + inner * t
            lift = abs(u) ** 5 * 0.14 * (1 - t)
            return np.array([u * radius, -radius, z + lift + rise * (0.74 * t + 0.26 * t * t)])

        divisions = int(width * 3)
        for i in range(divisions):
            u = 2 * i / divisions - 1
            v = 2 * (i + 1) / divisions - 1
            p, q = edge(u, 0), edge(v, 0)
            a, b = edge(u, 0.44), edge(v, 0.44)
            c, d = edge(u, 1), edge(v, 1)
            e, f = p - [0, 0, 0.18], q - [0, 0, 0.18]
            m.add([[p, q, b, a], [a, b, d, c]], shade, "tile")
            m.add([[e, f, q, p], [f, e, c - [0, 0, 0.1], d - [0, 0, 0.1]]], WOOD)
            if fringe:
                dy = np.array([0, 0.012, 0.13 + 0.06 * cos(i * 0.85)])
                cloth = "ce3833" if i % 2 == 0 else "ad2629"
                m.add([e - dy, f - dy, f, e], cloth)
                m.add([e - dy, e, f, f - dy], cloth)
            if i % 2 == 0:
                m.stick(e - [0, 0, 0.026], c - [0, 0, 0.2], 0.075, "694034")
        m.stick(edge(1, 0), edge(1, 0.44), 0.14, "98634a")
        m.stick(edge(1, 0.44), edge(1, 1), 0.14, "98634a")
        m.stick(edge(1, 0.08), edge(1, 0) + [0.12, -0.12, 0.23], 0.115, "a67855")
        for u in np.linspace(-1, 1, max(4, int(support / 0.94))):
            a = (u * (support / 2 - 0.14), -support / 2, z - 1.04)
            b = edge(u * 0.91, 0.19) - [0, 0, 0.16]
            m.stick(a, b, 0.156, WOOD)
            m.stick(a, 0.4 * b + 0.6 * np.array(a), 0.2, "694637")
    m.box(0, 0, z + rise - 0.13, top + 0.06, top + 0.06, 0.14, DOOR)


def pinnacle(m, z, h, shade=BAND):
    m.turn(
        [
            (0.62, z),
            (0.62, z + h * 0.17),
            (0.5, z + h * 0.18),
            (0.43, z + h * 0.34),
            (0.49, z + h * 0.36),
            (0.22, z + h * 0.53),
            (0.14, z + h * 0.7),
        ],
        shade,
        "lime",
        16,
    )
    m.turn(
        [(0.13, z + h * 0.67), (0.215, z + h * 0.73), (0.11, z + h * 0.8), (0.03, z + h)], GOLD, "metal", 16
    )


def plinth(m, width, top, height, steps):
    for i, w in enumerate(np.linspace(width, top, steps)):
        z = (i + 1) * height / steps
        m.box(0, 0, -0.46, w, w, z + 0.38, BRICK, "brick")
        m.box(0, 0, z - 0.08, w + 0.06, w + 0.06, 0.08, STONE, "stone")


def kasthamandap(after):
    m = Model()
    base = 0.9
    m.box(0, 0, -0.46, 18.7, 18.73, 1.3, BRICK, "brick")
    m.box(0, 0, base - 0.08, 18.74, 18.76, 0.08, STONE, "stone")
    for side in sides(m):
        if side % 2:
            for i in range(5):
                m.box(0, -10.45 + i * 0.27, -0.24, 3.4, 0.285, 0.42 + i * 0.18, STONE, "stone")
        if not after:
            for x in np.linspace(-8.8, 8.8, 9)[:-1]:
                post(m, x, -8.8, base, 3.7, DOOR)
            m.box(0, -8.8, 4.33, 17.79, 0.36, 0.24, WOOD)
            for x in [-5.22, 5.22]:
                m.box(x, -8.8, base, 6.98, 0.27, 0.16, WOOD)
                m.box(x, -8.8, 1.77, 6.98, 0.25, 0.14, DOOR)
                for offset in np.linspace(-3.35, 3.35, 32):
                    m.box(x + offset, -8.8, base, 0.088, 0.09, 0.89, WOOD)
            for x in [-6.0, 6.0]:
                for offset in np.linspace(-3.96, 3.96, 22):
                    m.box(x + offset, -10, -0.04, 0.088, 0.09, 1.31, "a16c57")
                for h in (0.31, 1.03):
                    m.box(x, -10, h, 8, 0.095, 0.079, "975346")
    if after:
        debris(m, 8, base, 540, True)
        m.export("kasthamandap_after")
        return
    for x in (-2.24, 2.24):
        for y in (-2.24, 2.24):
            m.box(x, y, base, 0.52, 0.52, 7, WOOD)
            m.box(x * 2, y * 2, base, 1.5, 0.75, 6.98, BAND, "lime")
            m.box(x * 2.17, y * 2 - 0.38 * np.sign(y), base, 0.75, 1.5, 6.98, BAND, "lime")
    m.box(0, 0, 4.51, 17.72, 17.72, 0.16, DOOR)
    m.box(0, 0, 4.6, 11.5, 11.5, 6.57, LIME, "lime")
    m.box(0, 0, 8.31, 14.4, 14.4, 0.26, TRIM)
    for _ in sides(m):
        for x in (-2.44, 0, 2.44):
            screen(m, x, -5.78, 7.37, 0.84, 0.69, TRIM)
        screen(m, 0, -5.79, 8.55, 6.15, 2.25)
        for x in np.linspace(-7.02, 7.02, 9)[:-1]:
            m.box(x, -7.02, 8.55, 0.13, 0.13, 2.57, TRIM)
            m.stick((x * 0.82, -5.7, 7.92), (x, -7.05, 8.35), 0.14, WOOD)
        for x in np.linspace(-6.9, 6.9, 74):
            m.box(x, -7.04, 8.55, 0.042, 0.06, 0.78, TRIM)
        m.box(0, -7.04, 9.27, 14.34, 0.14, 0.108, TRIM)
    m.box(0, 0, 11.1, 5.63, 5.63, 3.46, WOOD)
    for _ in sides(m):
        screen(m, 0, -2.84, 13.38, 5.3, 1.04)
    roof(m, 4.59, 21.52, 11.38, 2.56, 17.6, "ae7058")
    roof(m, 11.11, 17.24, 5.57, 2.08, 14.04, "ad6e4d")
    roof(m, 14.46, 8.42, 0.95, 1.59, 5.63, "a96448")
    pinnacle(m, 16.05, 1.15)
    m.export("kasthamandap", 17.2)


# Base width, number of plinths, base height, first wall width, overall height.
TEMPLES = {
    "maju_dega": (24.93, 9, 7.44, 8.42, 23.54),
    "trailokya": (12.56, 5, 3.31, 7.12, 17.35),
    "narayan": (13.22, 3, 2.38, 6.6, 15.6),
    "jagannath": (13.88, 3, 1.88, 8.73, 12.6),
    "taleju": (40.0, 12, 13.45, 15.72, 36.6),
}


def temple(name, after):
    m = Model()
    width, steps, base, span, h = TEMPLES[name]
    brick = name in ("narayan", "jagannath", "taleju")
    columned = name not in ("jagannath", "taleju")
    plinth(m, width, span + 0.96, base, steps)
    if name == "maju_dega":
        m.angle = pi / 2
        for i in range(42):
            m.box(0, -12.53 + i * 0.185, -0.1, 1.64, 0.207, 0.38 + (i + 2) * 0.175, STONE, "stone")
        for x in (-0.96, 0.96):
            m.stick((x, -12.61, 0.79), (x, -4.68, base + 1.07), 0.32, BAND, "lime")
        m.angle = 0
    if after and name not in ("taleju", "jagannath"):
        debris(m, span / 2, base, 288, True)
        m.export(name + "_after")
        return
    tiers = 2 if name == "jagannath" else 3
    ratio = (h - base) / (10.72 if tiers == 2 else 16.1)
    core = span * 0.66 if columned else span
    m.box(0, 0, base, core, core, 4.47 * ratio, BRICK if brick else LIME, "brick" if brick else "lime")
    color = TRIM if name in ("maju_dega", "trailokya") else WOOD
    if columned:
        m.box(0, 0, base + 2.74 * ratio, span + 0.24, span + 0.24, 0.42 * ratio, color)
    for side in sides(m):
        if columned:
            bays = 5 if name != "narayan" else 3
            for x in np.linspace(-span / 2, span / 2, bays + 1)[:-1]:
                post(m, x, -span / 2, base, 2.8 * ratio, color)
            for x in np.linspace(-span / 2, span / 2, 40):
                m.box(x, -span / 2 - 0.14, base + 2.93 * ratio, 0.089, 0.19, 0.14, WOOD)
        for x in [0] if columned else [-core * 0.31, 0, core * 0.31]:
            screen(m, x, -core / 2 - 0.03, base + 0.09, 1.5 * ratio, 2.33 * ratio, WOOD, False)
            m.box(x, -core / 2 - 0.11, base + 0.14, 1.32 * ratio, 0.11, 2.23 * ratio, color)
            for xx in (-0.58, 0, 0.58):
                m.box(x + xx * ratio, -core / 2 - 0.16, base + 0.18, 0.082, 0.1, 2.13 * ratio, DOOR)
            for z in [0.33, 1.1, 2.03]:
                m.box(x, -core / 2 - 0.19, base + z * ratio, 1.25 * ratio, 0.065, 0.06, WOOD)
        if name == "taleju":
            for x in [-5.04, 0, 5.04]:
                for sign in [-1, 1]:
                    m.stick(
                        (x, -core / 2 - 0.22, base + 4.15),
                        (x + sign, -core / 2 - 0.22, base + 3.37),
                        0.15,
                        GOLD,
                        "metal",
                    )
    shades = {
        "maju_dega": "aa6042",
        "trailokya": "9f674b",
        "narayan": "b77753",
        "jagannath": "985940",
        "taleju": "6d6860",
    }
    eaves = [(4.41, 1.68, 1.79), (10.14, 1.15, 1.48), (13.67, 0.75, 1.13)]
    if tiers == 2:
        eaves = [(3.82, 1.39, 1.88), (8.42, 0.81, 1.28)]
    for i, (level, proportion, rise) in enumerate(eaves):
        bottom = base + level * ratio
        wall = span * [1, 0.74, 0.43][i]
        if i:
            lower = base + (eaves[i - 1][0] + eaves[i - 1][2]) * ratio
            gap = bottom - lower
            m.box(
                0,
                0,
                lower,
                wall,
                wall,
                gap + 0.06,
                LIME if columned else WOOD,
                "lime" if columned else "timber",
            )
            m.box(0, 0, lower + gap * 0.27, wall + 0.31, wall + 0.31, 0.22, DOOR)
            m.box(0, 0, lower + gap * 0.27 + 0.22, wall + 0.43, wall + 0.43, 0.11, WOOD)
            for _ in sides(m):
                screen(m, 0, -wall / 2 - 0.02, lower + gap * 0.52, wall * 0.31, gap * 0.4)
        top = span * [0.71, 0.41][i] if i < tiers - 1 else 1.05
        roof(m, bottom, span * proportion, top, rise * ratio, wall, shades[name])
    if after and name == "jagannath":
        # Illustrative shoring. The damage report does not locate individual cracks.
        for _ in sides(m):
            m.box(0, -span / 2 - 0.18, base + 2.44, span, 0.14, 0.24, TRIM)
            for x in [-3, -1.6, 1.6, 3]:
                m.stick((x, -width / 2, 0.42), (x, -span / 2 - 0.26, base + 2.59), 0.16, WOOD)
    if not after or name == "jagannath":
        pinnacle(m, bottom + rise * ratio, h - bottom - rise * ratio, GOLD if name == "taleju" else LIME)
    m.export(name + ("_after" if after else ""), None if after else h)


def kal_bhairav():
    m = Model()
    for i in range(4):
        m.box(0, 0, -0.25, 5.3 - i * 0.18, 3.45 - i * 0.35, 0.43 + 0.16 * i, STONE, "stone")
    m.box(0, -0.3, 0.66, 4.04, 1.1, 3.89, BRICK, "brick")
    for x in [-1.96, 1.96]:
        post(m, x, 0.27, 0.66, 3.9, STONE)
    m.box(0, -0.25, 4.54, 4.62, 1.95, 0.17, WOOD)
    m.box(0, 0.705, 4.46, 4.58, 0.08, 0.21, "a92620")
    for i in range(18):
        m.box(0, -0.25, 4.71 + i * 0.04, 4.84 - i * 0.16, 2.39 - i * 0.112, 0.06, TILE, "tile")
    for x in [-1.4, 0, 1.4]:
        m.turn([(0.12, 5.44), (0.14, 5.54), (0.01, 5.8)], GOLD, "metal", offset=(x, -0.25, 0))
    # North-facing relief. Map only the central shrine from S Pakhrin's CC BY photo.
    m.add(
        [(1.83, 0.36, 0.76), (-1.83, 0.36, 0.76), (-1.83, 0.36, 4.42), (1.83, 0.36, 4.42)], "ffffff", "relief"
    )
    m.export("kal_bhairav", 5.8)


if __name__ == "__main__":
    kal_bhairav()
    for damaged in (False, True):
        dharahara(damaged)
        kasthamandap(damaged)
        for landmark in TEMPLES:
            temple(landmark, damaged)
