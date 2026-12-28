"""Bake player versions of the two traffic meshes with their fixed riders removed."""

from pathlib import Path

import numpy as np
import trimesh as tm

MODELS = Path(__file__).resolve().parents[1] / "godot" / "models"


def bake(name):
    scene = tm.load_scene(MODELS / "traffic" / (name + ".glb"), process=False)
    mesh, = scene.geometry.values()
    # The traffic generator appends the rider, starting with the denim hips.
    colors = mesh.visual.vertex_attributes["color"]
    first = np.flatnonzero((colors[:, :3] == [6, 10, 19]).all(axis=1))[0]
    body = mesh.faces < first
    assert (body.all(axis=1) == body.any(axis=1)).all()
    mesh.update_faces(body.all(axis=1))
    mesh.remove_unreferenced_vertices()
    assert 1.1 < mesh.bounds[1, 1] < 1.4
    assert len(mesh.visual.vertex_attributes["color"]) == len(mesh.vertices)
    assert mesh.visual.uv[:, 0].max() > .2  # animated wheel pivots
    (MODELS / (name + "_empty.glb")).write_bytes(tm.exchange.gltf.export_glb(scene, include_normals=True))


if __name__ == "__main__":
    for vehicle in ("motorbike", "scooter"):
        bake(vehicle)
