"""Illustrative city traffic, metres, wheels on Y=0, front towards -Z."""

from math import cos, pi, sin, tau

import numpy as np
import trimesh as tm
from landmark_models import OUTPUT, colour
from motorbike import AMBER, BLACK, CHROME, RUBBER, STEEL, bike_parts
from trimesh.visual.material import PBRMaterial
from trimesh.visual.texture import TextureVisuals

# The traffic shader uses these vertex colours for paint and lamps.
BLUE, HEADLIGHT, TAILLIGHT = "2866ab", "fff4c4", "f3341d"
IVORY, GOLD, GLASS = "eee9dd", "ffbd29", "384859"


def box(center, size, color):
    mesh = tm.creation.box(size).apply_translation(center)
    mesh.unmerge_vertices()
    return mesh, color


def rod(start, end, radius, color, n=8):
    return tm.creation.cylinder(radius, segment=(start, end), sections=n), color


def hull(rings, color):
    mesh = tm.PointCloud(np.vstack(rings)).convex_hull
    mesh.unmerge_vertices()
    return mesh, color


def ring(y, width, front, back, corner=0.12):
    w, c = width, corner
    return np.array(
        [
            (-w + c, y, front),
            (w - c, y, front),
            (w, y, front + c),
            (w, y, back - c),
            (w - c, y, back),
            (-w + c, y, back),
            (-w, y, back - c),
            (-w, y, front + c),
        ]
    )


def taxi_sign():
    yield box((0, 1.455, 0.18), (0.46, 0.05, 0.21), BLACK)
    yield box((0, 1.529, 0.18), (0.435, 0.115, 0.17), GOLD)
    # Raised lettering on both faces.
    for s in [-1, 1]:
        for a, b, c, d in [
            (-16, 4, -10, 4),
            (-13, 4, -13, -4),
            (-8, -4, -5, 4),
            (-5, 4, -2, -4),
            (-7, -1, -3, -1),
            (1, 4, 7, -4),
            (1, -4, 7, 4),
            (12, 4, 12, -4),
        ]:
            z = 0.18 + s * 0.086
            yield rod((s * a / 100, 1.53 + b / 100, z), (s * c / 100, 1.53 + d / 100, z), 0.008, BLACK, 4)


def car(name):
    van, taxi = name == "microbus", name == "taxi"
    paint = IVORY if van or taxi else BLUE
    if name in ("suv", "pickup"):
        w, length, axle, radius = 0.885, 2.19, 1.34, 0.356
        lamp_y, window_y, roof_y, mirror_z = 0.8, 1.07, 1.65, -0.86
        front, top, rear = -1.18, -0.71, 0.36 if name == "pickup" else 1.94
    elif van:
        w, length, axle, radius = 0.855, 2.375, 1.505, 0.33
        lamp_y, window_y, roof_y, mirror_z = 0.79, 1.066, 1.78, -1.92
        front, top, rear = -2.31, -1.955, 2.29
    else:
        w, length, axle, radius = 0.75, 1.725, 1.13, 0.275
        lamp_y, window_y, roof_y, mirror_z = 0.62, 0.9, 1.335, -0.62
        front, top, rear = -0.89, -0.325, 1.425
    # Tapered nose, sill, belt line, raked glass and rolled roof shoulders.
    roof = BLACK if taxi else paint
    sill = ring(0.33, w, -length, length)
    belt = ring(lamp_y + 0.087, w, -length, length)
    bottom = ring(window_y, w - 0.018, front, 0.43 if name == "pickup" else length - 0.04)
    upper = ring(roof_y, w - (0.064 if van else 0.112), top, rear, 0.085)
    crown = ring(roof_y + 0.069, w - 0.17, top + 0.085, rear - 0.07, 0.14)
    yield hull([ring(0.21, w - 0.047, -length + 0.07, length - 0.07), sill], BLACK)
    yield hull([sill, belt, bottom], paint)
    yield hull([bottom, upper], GLASS)
    yield hull(
        [upper, crown, ring(2.04 if van else roof_y + 0.108, w - 0.245, top + 0.21, rear - 0.195)], roof
    )
    if taxi:
        yield from taxi_sign()
    if name == "suv":
        for side in [-1, 1]:
            yield box((side * 0.57, 1.81, 0.65), (0.04, 0.1, 2.22), BLACK)
            yield box((0, 1.85, 0.69 + side * 0.76), (1.34, 0.04, 0.07), STEEL)
            yield box((side * w, 0.31, 0), (0.12, 0.085, 1.8), CHROME)
    if name == "pickup":
        yield box((0, 0.925, 1.31), (1.73, 0.09, 1.66), RUBBER)
        for x in np.linspace(-0.72, 0.72, 11):
            yield box((x, 0.976, 1.31), (0.055, 0.015, 1.57), STEEL)
        for side in [-1, 1]:
            yield box((side * 0.82, 1.02, 1.285), (0.12, 0.27, 1.63), paint)
            yield box((side * 0.82, 1.17, 1.285), (0.13, 0.04, 1.63), BLACK)
            yield rod((side * 0.69, 1.65, 0.52), (side * 0.8, 1.1, 0.92), 0.045, STEEL)
        yield box((0, 1.63, 0.52), (1.49, 0.08, 0.09), STEEL)
        yield box((0, 1.0, 2.1), (1.68, 0.31, 0.11), paint)
        yield box((0, 1.05, 2.16), (0.28, 0.05, 0.04), BLACK)

    # Painted pillars at the four corners, black rubber seals between the panes.
    for i in [1, 3, 5, 7]:
        j = (i + 1) % 8
        wall = np.array([bottom[i], bottom[j], upper[i], upper[j]])
        yield hull([wall, wall * [1.013, 1, 1.005]], paint)
    blade = np.array([0, window_y, front]) + 0.094 * np.array([0, roof_y - window_y, top - front])
    for x in [-0.28, 0.28]:
        yield rod(blade + [x - 0.24, 0, -0.006], blade + [x + 0.24, 0, -0.006], 0.011, BLACK, 5)
        yield rod((x + 0.175, window_y, front), blade + [x, 0, -0.006], 0.01, BLACK, 5)
    for s in [-1, 1]:
        yield rod(bottom[2] * [s, 1, 1], bottom[3] * [s, 1, 1], 0.017, BLACK)
        for z in [-0.97, -0.03, 0.93, 1.6] if van else [0.24] if name == "pickup" else [0.28, 1.085]:
            yield rod((s * (w - 0.018), window_y, z), (s * upper[2, 0], roof_y, z), 0.032, BLACK)
        for z in [-0.97, 0.32] if van else [-0.755, 0.28] if name == "pickup" else [-0.755, 0.28, 1.085]:
            seam = (s * w, lamp_y + 0.087, z)
            yield rod((s * w, 0.62 if z > 1.0 else 0.33, z), seam, 0.006, STEEL, 4)
            yield rod(seam, (s * (w - 0.018), window_y, z), 0.006, STEEL, 4)
        yield box((s * w, 0.545, 0), (0.031, 0.052, 2 * length - 0.22), BLACK)
        for z in [-1.09, -0.83] if van else [0.163] if name == "pickup" else [0.163, 0.935]:
            yield box((s * (w + 0.003), window_y - 0.107, z), (0.036, 0.039, 0.147), BLACK)
            yield box((s * (w + 0.02), window_y - 0.106, z), (0.012, 0.014, 0.117), CHROME)
        if not van:
            # Pressed bonnet seams follow the slope from the lamps to the windshield.
            yield rod(
                (s * (w - 0.244), lamp_y + 0.087, -length),
                (s * (w - 0.149), window_y, front),
                0.004,
                STEEL,
                5,
            )
        if van:
            yield box((s * w, 0.837, 0), (0.014, 0.145, 4.5), BLUE)
            yield box((s * w, 0.724, 0), (0.014, 0.041, 4.5), GOLD)
            yield box((s * 0.60, 2.04, 0.125), (0.034, 0.058, 3.8), STEEL)
        # Mirror stalk, casing and silver face.
        my = window_y + 0.077
        yield rod((s * (w - 0.08), my - 0.07, mirror_z), (s * (w + 0.105), my, mirror_z), 0.026, BLACK)
        yield box((s * (w + 0.092), my + 0.033, mirror_z), (0.15, 0.185 if van else 0.102, 0.105), BLACK)
        yield box(
            (s * (w + 0.092), my + 0.033, mirror_z + 0.052), (0.126, 0.159 if van else 0.077, 0.008), CHROME
        )

        for z in [-axle, axle]:
            # Dark wheel wells, tyre sidewalls, pressed rims and hub caps.
            arch = [
                (s * w, radius + radius * 1.115 * sin(t), z + radius * 1.115 * cos(t))
                for t in np.linspace(0, pi, 11)
            ]
            yield hull([arch, np.array(arch) + [s * 0.018, 0, 0]], RUBBER)
            yield from wheel(s * (w - 0.046), z, radius)

        # Both ends have a wraparound bumper and a recessed registration plate.
        yield hull(
            [
                ring(0.288, w + 0.008, s * length - 0.047, s * length + 0.056, 0.041),
                ring(0.471, w - 0.01, s * length - 0.036, s * length + 0.033, 0.032),
            ],
            BLACK,
        )
        yield box((0, 0.393, s * (length + 0.046)), (0.41, 0.12, 0.023), BLACK if van or taxi else "a11a23")
        for x in [-0.15, -0.115, -0.034, 0.008, 0.051, 0.095, 0.143]:
            yield box((x, 0.398, s * (length + 0.059)), (0.022, 0.048, 0.004), IVORY)
        for end, color in [(-1, HEADLIGHT), (1, TAILLIGHT)]:
            yield box((s * (w - 0.249), lamp_y, end * length), (0.31, 0.16, 0.057), BLACK)
            yield box((s * (w - 0.126), lamp_y, end * (length + 0.015)), (0.051, 0.128, 0.042), AMBER)
            x = s * (w - 0.275)
            if end == 1:
                yield box((x, lamp_y + 0.018, length + 0.015), (0.238, 0.091, 0.042), color)
                yield box((x, lamp_y - 0.047, length + 0.015), (0.238, 0.028, 0.042), IVORY)
            else:
                yield box((x, lamp_y, -length - 0.018), (0.238, 0.128, 0.031), STEEL)
                for offset, size in [(-0.058, 0.045), (0.049, 0.056)]:
                    u = x + s * offset
                    yield rod(
                        (u, lamp_y, -length - 0.031), (u, lamp_y, -length - 0.039), size + 0.006, CHROME, 12
                    )
                    yield rod((u, lamp_y, -length - 0.038), (u, lamp_y, -length - 0.042), size, color, 12)
        # Lower air intakes and fog lamp surrounds sit inside the bumper.
        x = s * (w - 0.189)
        yield box((x, 0.38, -length - 0.042), (0.211, 0.114, 0.022), RUBBER)
        yield rod((x, 0.38, -length - 0.05), (x, 0.38, -length - 0.057), 0.049, STEEL, 12)
        yield rod((x, 0.38, -length - 0.055), (x, 0.38, -length - 0.06), 0.035, IVORY, 12)

    grille = 2 * w - 0.814
    height = lamp_y - 0.42
    yield box((0, lamp_y + 0.066 - height / 2, -length), (grille, height, 0.045), RUBBER)
    for i, dy in enumerate(np.arange(0.057, 0.07 - height, -0.045)):
        trim = CHROME if i in (0, 2) else STEEL
        yield box((0, lamp_y + dy, -length - 0.025), (grille, 0.013, 0.011), trim)
    yield rod((0, lamp_y, -length - 0.029), (0, lamp_y, -length - 0.041), 0.059, CHROME, 16)
    yield rod((0, lamp_y, -length - 0.04), (0, lamp_y, -length - 0.043), 0.045, BLACK, 16)
    yield box((0, lamp_y, length), (0.41, 0.058, 0.035), BLACK)
    yield box((0, roof_y - 0.017, rear), (0.31, 0.041, 0.042), TAILLIGHT)


def rotating(parts, r, z):
    # The traffic mesh stays in one draw. Its UV channel stores the axle in
    # local metres. Trimesh flips V on glTF export, so compensate here.
    for mesh, color in parts:
        mesh.metadata["pivot"] = (r, 1.0 - z)
        yield mesh, color


def wheel_parts(x, z, r):
    half = 0.061 if not x else 0.13 if r > 0.4 else 0.102
    axle = [[0, 0, 1, x], [1, 0, 0, r], [0, 1, 0, z], [0, 0, 0, 1]]
    # Rounded shoulder, flat tread and recessed face of a pressed wheel.
    section = np.array([[0.58, -1], [0.88, -1], [1, -0.73], [1, 0.73], [0.88, 1], [0.58, 1], [0.58, -1]]) * [
        r,
        half,
    ]
    yield tm.creation.revolve(section, sections=20, transform=axle), "25262a"
    yield rod((x - half, r, z), (x + half, r, z), r * 0.62, CHROME, 20)
    for side in [-1, 1] if not x else [np.sign(x)]:
        at = x + side * half
        yield rod((at, r, z), (at + side * 0.006, r, z), r * 0.53, "353941", 20)
        for i in range(6):
            angle = i * tau / 6
            center = (at + side * 0.011, r + r * 0.35 * cos(angle), z + r * 0.35 * sin(angle))
            spoke, color = box((0, 0, 0), (0.013, 0.391 * r, 0.138 * r), CHROME)
            spoke.apply_transform(tm.transformations.rotation_matrix(angle, [1, 0, 0]))
            yield spoke.apply_translation(center), color
        yield rod((at, r, z), (at + side * 0.021, r, z), r * 0.214, STEEL, 12)
        yield rod((at, r, z), (at + side * 0.025, r, z), r * 0.129, CHROME, 10)


def wheel(x, z, r):
    yield from rotating(wheel_parts(x, z, r), r, z)


def rider(scooter=False):
    if scooter:
        for z in (-0.61, 0.61):
            yield from wheel(0, z, 0.226)
        yield box((0, 0.224, -0.08), (0.39, 0.084, 0.77), RUBBER)
        yield hull([ring(0.22, 0.17, -0.57, -0.36), ring(0.85, 0.23, -0.52, -0.4)], BLUE)
        yield hull([ring(0.36, 0.13, -0.02, 0.77), ring(0.68, 0.237, -0.09, 0.82)], BLUE)
        yield hull([ring(0.68, 0.23, -0.09, 0.82), ring(0.8, 0.2, -0.02, 0.72)], BLACK)
        yield box((0, 0.635, 0.815), (0.22, 0.075, 0.028), TAILLIGHT)
        yield box((0, 0.965, -0.465), (0.43, 0.173, 0.24), BLUE)
        yield box((0, 0.97, -0.596), (0.244, 0.113, 0.033), HEADLIGHT)
        yield rod((-0.335, 1.058, -0.36), (0.335, 1.058, -0.36), 0.032, BLACK)
        for s in (-1, 1):
            yield rod((s * 0.09, 0.23, -0.61), (s * 0.09, 0.9, -0.46), 0.035, STEEL)
            yield rod((s * 0.18, 1.02, -0.46), (s * 0.31, 1.21, -0.46), 0.011, BLACK)
            yield box((s * 0.31, 1.21, -0.46), (0.114, 0.075, 0.048), BLACK)
    else:
        wheels = {}
        yield from bike_parts(parked=False, wheels=wheels)
        for name, z in [("front", -0.655), ("rear", 0.655)]:
            yield from rotating(wheels[name], 0.31, z)
    jacket, denim = ("396c70" if scooter else "ab532a"), "29374d"

    # Elliptical cross sections from hips up to the shoulders, helmet and visor.
    def oval(y, z, w, d):
        return [(w * cos(t), y, z + d * sin(t)) for t in np.arange(12) * tau / 12]

    yield hull([oval(0.795, 0.215, 0.164, 0.136), oval(0.938, 0.184, 0.157, 0.133)], denim)
    yield hull(
        [oval(0.91, 0.19, 0.159, 0.142), oval(1.26, 0.08, 0.214, 0.133), oval(1.354, 0.047, 0.145, 0.095)],
        jacket,
    )
    yield hull([oval(1.18, 0.105, 0.208, 0.146), oval(1.21, 0.098, 0.211, 0.145)], IVORY)
    yield rod((0, 0.93, 0.04), (0, 1.265, -0.055), 0.006, STEEL)
    yield rod((0, 1.31, 0.054), (0, 1.456, 0.003), 0.097, BLACK)
    yield hull(
        [
            oval(1.394, 0.002, 0.123, 0.148),
            oval(1.57, 0.006, 0.147, 0.165),
            oval(1.654, 0.012, 0.112, 0.119),
            oval(1.697, 0.012, 0.058, 0.064),
        ],
        "2c415d",
    )
    yield hull([oval(1.406, -0.012, 0.126, 0.154), oval(1.438, -0.02, 0.131, 0.158)], BLACK)
    yield hull([oval(1.483, -0.066, 0.134, 0.121), oval(1.567, -0.056, 0.145, 0.136)], "57768c")
    for s in [-1, 1]:
        yield rod((s * 0.122, 1.527, -0.03), (s * 0.15, 1.527, -0.03), 0.023, BLACK)
        yield rod((s * 0.149, 1.527, -0.03), (s * 0.152, 1.527, -0.03), 0.013, CHROME)
        yield rod((s * 0.232, 1.184, 0.006), (s * 0.246, 1.157, -0.011), 0.08, IVORY)
        knee, foot = (s * 0.211, 0.639, -0.15), (s * 0.20, 0.354, 0.079)
        elbow, hand = (s * 0.279, 1.082, -0.063), (s * 0.312, 1.068, -0.36)
        yield rod((s * 0.109, 0.886, 0.207), knee, 0.092, denim)
        yield rod((s * 0.203, 0.665, -0.174), foot, 0.074, denim)
        yield box((s * 0.20, 0.336, 0.022), (0.116, 0.101, 0.239), BLACK)
        yield box((s * 0.20, 0.293, 0.022), (0.118, 0.026, 0.241), STEEL)
        yield rod((s * 0.172, 1.277, 0.068), elbow, 0.077, jacket)
        yield rod((s * 0.278, 1.086, -0.024), hand, 0.062, jacket)
        yield rod((s * 0.312, 1.064, -0.299), (s * 0.312, 1.064, -0.406), 0.064, BLACK)


def export(name, parts):
    meshes, colors = zip(*parts)
    mesh = tm.util.concatenate(meshes)
    pivots = np.repeat(
        [m.metadata.get("pivot", (0.0, 1.0)) for m in meshes], [len(m.vertices) for m in meshes], axis=0
    )
    mesh.visual = TextureVisuals(uv=pivots, material=PBRMaterial(metallicFactor=0.115, roughnessFactor=0.44))
    mesh.visual.vertex_attributes["color"] = np.repeat(
        [colour(c) for c in colors], [len(m.vertices) for m in meshes], axis=0
    ).astype(np.uint8)
    assert len(mesh.faces) < 5500 and mesh.area_faces.min() > 1e-10 and np.isfinite(mesh.vertices).all()
    for lamp, end in [(HEADLIGHT, -1), (TAILLIGHT, 1)]:
        assert lamp in colors and all(m.centroid[2] * end > 0 for m, c in zip(meshes, colors) if c == lamp)
    np.testing.assert_allclose(mesh.bounds[0, 1], 0, atol=0.001)
    np.testing.assert_allclose(mesh.bounds.sum(axis=0)[[0, 2]], 0.0, atol=0.001)
    path = OUTPUT / "traffic" / (name + ".glb")
    path.parent.mkdir(exist_ok=True)
    path.write_bytes(tm.exchange.gltf.export_glb(mesh, include_normals=True))
    print(f"{name}: {len(mesh.faces)} triangles, {mesh.extents.round(3)} m")


if __name__ == "__main__":
    for name in ("hatchback", "taxi", "microbus"):
        export(name, car(name))
    export("motorbike", rider())
    export("suv", car("suv"))
    export("pickup", car("pickup"))
    export("scooter", rider(True))
