"""Parked and rideable commuter bikes in metres, facing Godot's -Z direction."""

from math import cos, radians, sin, tau

import numpy as np
import trimesh as tm
from landmark_models import OUTPUT, colour
from trimesh.visual.material import PBRMaterial
from trimesh.visual.texture import TextureVisuals

BLACK, RUBBER, STEEL, CHROME = "222329", "18181b", "646b71", "bac5c8"
PAINT, CREAM, AMBER = "b92929", "ffdea0", "ff931e"
HEADLIGHT, TAILLIGHT = "fff4c4", "f3341d"


def bike_parts(parked, wheels=None):
    parts = []

    def add(mesh, color):
        parts.append((mesh, color))

    def box(center, size, color):
        mesh = tm.creation.box(size).apply_translation(center)
        mesh.unmerge_vertices()
        add(mesh, color)

    def rod(a, b, radius, color, n=6):
        add(tm.creation.cylinder(radius, segment=(a, b), sections=n), color)

    def shell(sections, color):
        # Rounded cross sections along the bike, (z, height, half-width, half-depth).
        ring = np.arange(12) * tau / 12
        points = [(x * cos(t), y + h * sin(t), z) for z, y, x, h in sections for t in ring]
        add(tm.PointCloud(points).convex_hull, color)

    # Turn the tyre, rim and raised mudguard around the X axle.
    for z in (-0.655, 0.655):
        start = len(parts)
        axle = [[0, 0, 1, 0], [1, 0, 0, 0.31], [0, 1, 0, z], [0, 0, 0, 1]]
        add(tm.creation.torus(0.26, 0.05, 24, 8, transform=axle), RUBBER)
        add(tm.creation.annulus(0.199, 0.22, 0.055, sections=24, transform=axle), CHROME)
        rod((-0.097, 0.31, z), (0.097, 0.31, z), 0.061, STEEL, 12)
        rod((-0.117, 0.31, z), (0.117, 0.31, z), 0.031, CHROME)
        for i in range(16):
            a = i * tau / 16
            tip = (0, 0.31 + 0.21 * cos(a), z + 0.21 * sin(a))
            rod(((-1) ** i * 0.036, 0.31, z), tip, 0.004, CHROME, 3)
        if wheels is not None:
            wheels["front" if z < 0 else "rear"] = parts[start:]
            del parts[start:]
        profile = [
            (0.32, -0.06),
            (0.34, -0.051),
            (0.346, 0),
            (0.34, 0.051),
            (0.32, 0.06),
            (0.315, 0.05),
            (0.315, -0.05),
            (0.32, -0.06),
        ]
        fender = tm.creation.revolve(profile, angle=2.48, sections=10)
        fender.apply_transform(tm.transformations.rotation_matrix(-1.04 if z < 0 else -1.46, (0, 0, 1)))
        add(fender.apply_transform(axle), PAINT if z < 0 else BLACK)

    # Fuel tank with cream waist stripe, cap, side covers and a long padded saddle.
    tank = [
        (-0.46, 0.8, 0.088, 0.085),
        (-0.38, 0.81, 0.164, 0.133),
        (-0.23, 0.81, 0.175, 0.134),
        (-0.08, 0.773, 0.146, 0.096),
        (0.062, 0.74, 0.1, 0.066),
    ]
    shell(tank, PAINT)
    stripe = [(s * w, y + dy, z) for z, y, w, _ in tank for s in (-1, 1) for dy in (-0.012, 0.012)]
    add(tm.PointCloud(stripe).convex_hull, CREAM)
    rod((0, 0.932, -0.29), (0, 0.956, -0.29), 0.037, CHROME, 8)
    shell([(-0.04, 0.63, 0.095, 0.054), (0.115, 0.585, 0.141, 0.12), (0.39, 0.68, 0.125, 0.051)], PAINT)
    shell(
        [
            (-0.02, 0.742, 0.114, 0.044),
            (0.17, 0.752, 0.162, 0.061),
            (0.65, 0.791, 0.173, 0.065),
            (0.8, 0.797, 0.143, 0.045),
        ],
        BLACK,
    )
    shell([(0.38, 0.772, 0.174, 0.069), (0.42, 0.775, 0.174, 0.069)], "453e38")
    box((0, 0.713, 0.749), (0.106, 0.083, 0.157), BLACK)
    box((0, 0.713, 0.846), (0.155, 0.085, 0.088), TAILLIGHT)
    rod((-0.17, 0.86, 0.84), (0.17, 0.86, 0.84), 0.015, CHROME)

    # Air-cooled single, cooling fins, kickstand, pegs and swept exhaust.
    rod((-0.155, 0.364, -0.007), (0.155, 0.364, -0.007), 0.117, STEEL, 12)
    rod((-0.164, 0.364, -0.007), (0.164, 0.364, -0.007), 0.079, CHROME, 10)
    box((0, 0.656, -0.158), (0.133, 0.09, 0.107), STEEL)
    box((0, 0.479, -0.146), (0.208, 0.326, 0.16), BLACK)
    for j in range(5):
        box((0, 0.459 + j * 0.039, -0.146), (0.234, 0.021, 0.181), CHROME)
    if parked:
        rod((-0.105, 0.288, 0.127), (-0.27, 0.043, 0.249), 0.016, STEEL)
        box((-0.27, 0.042, 0.249), (0.066, 0.019, 0.076), BLACK)
    rod((-0.248, 0.273, 0.058), (0.248, 0.273, 0.058), 0.026, RUBBER)
    rod((0.066, 0.55, -0.204), (0.138, 0.227, -0.302), 0.032, STEEL)
    rod((0.138, 0.227, -0.302), (0.173, 0.25, 0.3), 0.032, CHROME)
    rod((0.165, 0.249, 0.246), (0.17, 0.315, 0.829), 0.065, CHROME, 10)
    rod((0.17, 0.315, 0.828), (0.17, 0.317, 0.853), 0.037, BLACK)

    # Fork, frame, swing arms, shocks, bars, mirrors, indicators and headlamp.
    for side in (-1, 1):
        x = side * 0.091
        rod((x, 0.31, -0.655), (x, 0.601, -0.575), 0.029, STEEL)
        rod((x, 0.595, -0.575), (x, 1.009, -0.466), 0.021, CHROME)
        rod((x, 0.791, -0.47), (x, 0.271, -0.257), 0.024, BLACK)
        rod((x, 0.271, -0.257), (x, 0.291, 0.13), 0.024, BLACK)
        rod((x, 0.291, 0.13), (x, 0.749, 0.452), 0.024, BLACK)
        rod((x, 0.291, 0.13), (x, 0.31, 0.655), 0.025, STEEL)
        rod((x, 0.31, 0.655), (x, 0.755, 0.457), 0.024, CHROME)
        rod((x, 0.513, 0.565), (x, 0.753, 0.457), 0.039, STEEL)
        rod((x, 0.712, 0.616), (side * 0.158, 0.86, 0.84), 0.015, CHROME)
        rod((0, 0.99, -0.46), (side * 0.27, 1.055, -0.42), 0.018, CHROME)
        rod((side * 0.246, 1.052, -0.424), (side * 0.39, 1.06, -0.358), 0.023, RUBBER)
        rod((side * 0.242, 1.055, -0.42), (side * 0.329, 1.211, -0.475), 0.01, STEEL)
        rod((side * 0.329, 1.211, -0.49), (side * 0.329, 1.211, -0.46), 0.059, BLACK, 10)
        rod((side * 0.329, 1.211, -0.46), (side * 0.329, 1.211, -0.456), 0.051, CHROME, 10)
        for y, z in [(0.846, -0.556), (0.719, 0.821)]:
            rod((0, y, z), (side * 0.189, y, z), 0.014, BLACK)
            box((side * 0.189, y, z), (0.06, 0.05, 0.058), AMBER)
    rod((0, 0.881, -0.489), (0, 0.881, -0.646), 0.101, BLACK, 14)
    rod((0, 0.881, -0.63), (0, 0.881, -0.656), 0.104, CHROME, 14)
    rod((0, 0.881, -0.656), (0, 0.881, -0.666), 0.089, HEADLIGHT, 14)
    return parts


def build(parked=True):
    groups = {"bike": [], "paint": []}
    parts = bike_parts(parked, None if parked else groups)
    center = np.zeros(3)
    colors = {PAINT: "paint"}
    if parked:
        lean = tm.transformations.rotation_matrix(radians(6), [0, 0, 1])
        for part, _ in parts:
            part.apply_transform(lean)
        points = np.vstack([m.bounds for m, _ in parts])
        center = (points.min(axis=0) + points.max(axis=0)) * [0.5, 0, 0.5]
    else:
        colors.update({HEADLIGHT: "headlight", TAILLIGHT: "taillight"})
    for part, color in parts:
        groups.setdefault(colors.get(color, "bike"), []).append((part, color))
    lights = {"headlight": [1.0, 0.83, 0.53], "taillight": [0.8, 0.025, 0.005]}
    scene = tm.Scene()
    for name, group in groups.items():
        painted = name == "paint"
        mesh = tm.util.concatenate([m for m, _ in group])
        paint = PAINT if parked else "ac1520"
        material = PBRMaterial(
            name=name,
            baseColorFactor=colour(paint if painted else "ffffff"),
            emissiveFactor=lights.get(name),
            metallicFactor=0.12,
            roughnessFactor=(0.33 if parked else 0.24) if painted else 0.64,
        )
        mesh.visual = TextureVisuals(material=material)
        if not painted:
            mesh.visual.vertex_attributes["color"] = np.repeat(
                [colour(c) for _, c in group], [len(m.vertices) for m, _ in group], axis=0
            ).astype(np.uint8)
        axle = mesh.bounds.mean(axis=0) if name in ("front", "rear") else np.zeros(3)
        scene.add_geometry(
            mesh.apply_translation(-center - axle), geom_name=name, node_name=name,
            transform=tm.transformations.translation_matrix(axle),
        )
    triangles = sum(len(m.faces) for m in scene.geometry.values())
    assert triangles < 4000
    assert all(m.area_faces.min() > 1e-10 and np.isfinite(m.vertices).all() for m in scene.geometry.values())
    if parked:
        np.testing.assert_allclose(scene.bounds, [[-0.4, 0, -0.965], [0.4, 1.296, 0.965]], atol=0.002)
    else:
        for name, z in [("front", -0.655), ("rear", 0.655)]:
            np.testing.assert_allclose(scene.graph[name][0][:3, 3], [0, 0.31, z], atol=1e-6)
        np.testing.assert_allclose(scene.bounds[0, 1], 0, atol=1e-6)
    print(f"{'motorbike' if parked else 'ride'}: {triangles} triangles, {scene.extents.round(3)} m")
    return scene


if __name__ == "__main__":
    for name in ("motorbike", "ride"):
        bike = build(parked=name == "motorbike")
        (OUTPUT / f"{name}.glb").write_bytes(tm.exchange.gltf.export_glb(bike, include_normals=True))
