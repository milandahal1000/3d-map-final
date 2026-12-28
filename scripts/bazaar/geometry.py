"""Low-poly mesh builder for the bazaar kit, in metres, Y up, +Z out of shop."""

import itertools
from math import cos, sin, tau
from pathlib import Path

import numpy as np
import trimesh as tm
from trimesh.visual.material import PBRMaterial
from trimesh.visual.texture import TextureVisuals

OUT = Path(__file__).resolve().parents[2] / "godot" / "bazaar"
# Each code addresses a 512 px tile, or a 512 x 128 shop fascia in the lower half.
PLASTER, WOOD, LATTICE, TILE, FABRIC, GLASS, LAMP, EYES = range(8)
SIGN = 8


class Part:
    def __init__(self):
        self.points = []
        self.faces = []
        self.colors = []
        self.uvs = []

    def face(self, points, color, tile=PLASTER, shade=1.0, top=1.0):
        i = len(self.points)
        self.points.extend(points)
        self.faces.append((i, i + 1, i + 2))
        if len(points) == 4:
            self.faces.append((i, i + 2, i + 3))
        if tile >= SIGN:
            row, col = divmod(tile - SIGN, 4)
            x, y, height = col * 512, 1024 + row * 128, 128
        else:
            x, y, height = tile % 4 * 512, tile // 4 * 512, 512
        rgb = bytes.fromhex(color)
        for u, v in [(0, 1), (1, 1), (1, 0), (0, 0)][: len(points)]:
            value = shade if v else shade * top
            self.colors.append([min(255, round(c * value)) for c in rgb] + [255])
            self.uvs.append(((x + 6 + 500 * u) / 2048, 1 - (y + 5 + (height - 10) * v) / 2048))

    def box(self, x, y, z, w, h, d, color, tile=PLASTER, top=1.0, front_only=False):
        a, b, l, t, k, f = x - w * 0.5, x + w * 0.5, y - h * 0.5, y + h * 0.5, z - d * 0.5, z + d * 0.5
        self.face([(a, l, f), (b, l, f), (b, t, f), (a, t, f)], color, tile, top=top)
        if front_only:
            return
        self.face([(b, l, k), (a, l, k), (a, t, k), (b, t, k)], color, tile, 0.81, top)
        self.face([(b, l, f), (b, l, k), (b, t, k), (b, t, f)], color, tile, 0.85, top)
        self.face([(a, l, k), (a, l, f), (a, t, f), (a, t, k)], color, tile, 0.91, top)
        self.face([(a, t, f), (b, t, f), (b, t, k), (a, t, k)], color, tile, 1.08 * top)
        self.face([(a, l, k), (b, l, k), (b, l, f), (a, l, f)], color, tile, 0.59)

    def profile(self, x, y, z, rings, color, sides=10, tile=PLASTER):
        """Revolve (height, radius) rings. Use a zero-radius tip for caps."""
        for i in range(sides):
            a, b = i * tau / sides, (i + 1) * tau / sides
            for (h, r), (j, s) in itertools.pairwise(rings):
                pts = [
                    (x + r * cos(b), y + h, z + r * sin(b)),
                    (x + r * cos(a), y + h, z + r * sin(a)),
                    (x + s * cos(a), y + j, z + s * sin(a)),
                    (x + s * cos(b), y + j, z + s * sin(b)),
                ]
                if not r:
                    pts.pop(0)
                if not s:
                    pts.pop()
                self.face(pts, color, tile)

    def beam(self, p, q, r, color, tile=PLASTER, sides=5):
        axis = np.subtract(q, p, dtype=float)
        axis /= np.linalg.norm(axis)
        u = np.cross(axis, (1.0, 0.0, 0.0) if abs(axis[0]) < 0.9 else (0.0, 1.0, 0.0))
        u *= r / np.linalg.norm(u)
        v = np.cross(axis, u)
        ring = [u * cos(i * tau / sides) + v * sin(i * tau / sides) for i in range(sides)]
        for a, b in zip(ring, ring[1:] + ring[:1]):
            self.face([p + a, p + b, q + b, q + a], color, tile)

    def mesh(self):
        mesh = tm.Trimesh(vertices=self.points, faces=self.faces, process=False)
        assert mesh.area_faces.min() > 1e-10 and np.isfinite(mesh.vertices).all()
        mesh.visual = TextureVisuals(uv=self.uvs, material=PBRMaterial(name="Bazaar", metallicFactor=0.0))
        mesh.visual.vertex_attributes["color"] = np.array(self.colors, dtype=np.uint8)
        return mesh


def export(parts):
    scene = tm.Scene()
    for i, (name, part) in enumerate(parts.items()):
        # Spaced apart for direct inspection in an external DCC.
        mat = tm.transformations.translation_matrix([(i % 6) * 8, 0.0, (i // 6) * 10])
        scene.add_geometry(part.mesh(), node_name=name, geom_name=name, transform=mat)
    (OUT / "kit.glb").write_bytes(tm.exchange.gltf.export_glb(scene, include_normals=True))
    print(len(parts), "kit parts,", sum(len(m.faces) for m in scene.geometry.values()), "triangles")
