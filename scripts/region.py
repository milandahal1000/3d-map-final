"""Bake the lower-detail districts into independently readable Godot meshes."""

import zlib
from collections import defaultdict
from itertools import pairwise
from math import atan2, ceil, floor, pi

import mapbox_earcut
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from shapely import LineString, Polygon, union_all

if __package__:
    from . import city_data
    from .osm import ROOT
else:
    import city_data
    from osm import ROOT

MAP = ROOT / "godot/map"
BLOCK_SIZE = 360
# Earth and plaster colours, in the same sRGB space as facade.gdshader.
PALETTE = (
    np.array(
        [
            [202, 170, 141],
            [213, 192, 172],
            [185, 136, 111],
            [194, 178, 164],
            [220, 204, 172],
            [178, 183, 168],
            [222, 183, 159],
            [159, 170, 177],
            [175, 98, 68],
            [163, 87, 62],
        ]
    )
    / 255
)


def bounds(poly):
    west, south, east, north = poly.bounds
    left, top = floor(west / 20) * 20 - 200, floor(-north / 20) * 20 - 200
    return [left, top, ceil(east / 20) * 20 + 200 - left, ceil(-south / 20) * 20 + 200 - top]


def landscape(data, core, polygon, *, name="regional", frame=None):
    """Keep the high-resolution core masks. The city map includes both detail levels."""
    left, top, width, depth = frame or bounds(polygon)
    scale = min(1.0, (6144 if name == "north" else 8192) / max(width, depth))
    size = round(width * scale), round(depth * scale)
    cover = Image.new("RGB", size)
    plan = Image.new("RGB", size, "#e2d0b5")
    terrain, ink = ImageDraw.Draw(cover), ImageDraw.Draw(plan)

    def pos(points, factor=1):
        return [(round((x - left) * scale * factor), round((-n - top) * scale * factor)) for x, n in points]

    def line(draw, points, color, metres):
        draw.line(points, color, max(1, round(metres * scale)), joint="curve")

    ponds = []
    for area in data["areas"]:
        tags = area["tags"]
        if tags.get("natural") == "water" or "waterway" in tags:
            ponds.append(area)
            continue
        if (
            tags.get("landuse")
            in {"grass", "recreation_ground", "forest", "meadow", "military", "farmland", "orchard"}
            or tags.get("natural") in {"wood", "grassland", "scrub"}
            or tags.get("leisure") in {"park", "pitch", "garden", "golf_course", "recreation_ground"}
        ):
            terrain.polygon(pos(area["outer"]), "#00ff00")
            ink.polygon(pos(area["outer"]), "#92a778")
            for hole in area["holes"]:
                terrain.polygon(pos(hole), "black")
                ink.polygon(pos(hole), "#e2d0b5")
    for area in ponds:
        color = 148 if "waterway" in area["tags"] or area["tags"].get("water") == "river" else 255
        terrain.polygon(pos(area["outer"]), (0, 0, color))
        ink.polygon(pos(area["outer"]), "#48868a")
        for hole in area["holes"]:
            terrain.polygon(pos(hole), "black")
            ink.polygon(pos(hole), "#e2d0b5")
    # Keep mapped banks as the high-water limit. Leave one texel of shore when dry.
    banks = union_all(
        [Polygon(a["outer"], a["holes"]) for a in ponds if a["tags"].get("waterway") == "riverbank"]
    )
    dry = banks.buffer(-1 / scale)
    channels = []
    for river in data["rivers"]:
        route = LineString(river["line"])
        w = river["width_m"]
        channels.extend(
            (pos(part.coords), w) for part in city_data.parts(route.difference(banks), LineString)
        )
        # In the channel, green stores the downstream angle instead of vegetation.
        for a, b in pairwise(river["line"]):
            angle = round((atan2(a[1] - b[1], b[0] - a[0]) / pi + 1) * 127.5)
            strip = LineString([a, b]).buffer(w * 0.34, quad_segs=3)
            for part in city_data.parts(strip.intersection(dry), Polygon):
                terrain.polygon(pos(part.exterior.coords), (0, angle, 198))
    # Only reaches without a bank polygon need the estimated channel widths.
    for factor, strength in [(1.24, 85), (1.0, 148), (0.68, 198)]:
        for points, w in channels:
            for a, b in pairwise(points):
                if a != b:
                    angle = round((atan2(b[1] - a[1], b[0] - a[0]) / pi + 1) * 127.5)
                    line(terrain, [a, b], (0, angle, strength), w * factor)
            if factor == 1:
                line(ink, points, "#518d97", w)
    # Supersample just the road channel so long diagonal curbs stay smooth at street level.
    roads = Image.new("L", (size[0] * 3, size[1] * 3))
    asphalt = ImageDraw.Draw(roads)
    for row in sorted(data["roads"], key=lambda r: r["width_m"]):
        points = pos(row["line"])
        w = row["width_m"]
        paved = row["tags"]["highway"] in {"footway", "steps", "pedestrian", "living_street", "path"}
        if row["tags"].get("bridge", "no") == "no":
            line(terrain, points, "black", w)
            line(asphalt, pos(row["line"], 3), 44 if paved else 255, w * 3)
        line(ink, points, "#fff8e7" if w < 8 else "#fffcf1", max(3, w))
    cover = Image.merge(
        "RGB", (roads.resize(size, Image.Resampling.BOX), cover.getchannel("G"), cover.getchannel("B"))
    )
    del asphalt, roads
    light = Image.new("L", size, 255)
    shadow = ImageDraw.Draw(light)
    for layer in (data, core):
        for b in layer["buildings"]:
            points = pos(b["outer"])
            shadow.polygon(points, 53)
            ink.polygon(points, "#a98674")
            for h in b["holes"]:
                ink.polygon(pos(h), "#e2d0b5")
                shadow.polygon(pos(h), 255)
    cover.putalpha(light.filter(ImageFilter.GaussianBlur(1.8)))
    mask = Image.new("1", size, 1)
    draw = ImageDraw.Draw(mask)
    for piece in city_data.parts(polygon, Polygon):
        outline = pos(piece.exterior.coords)
        draw.polygon(outline, 0)
        for h in piece.interiors:
            draw.polygon(pos(h.coords), 1)
    if name in {"north", "lalitpur"}:
        cover.paste((0, 0, 0, 0), mask=mask)
    else:
        plan.paste("#c6beac", mask=mask)
        ink.line(outline, "#7e6449", 5, joint="curve")
        plan.thumbnail((3456, 3456), Image.Resampling.LANCZOS)
        plan.save(MAP / f"{name}_plan.png")
    cover.save(MAP / f"{name}_cover.png")
    # One bit per texel keeps collisions off open water without a second full-sized texture in memory.
    blocked = cover.getchannel("B").point(lambda b: 255 if b >= 125 else 0, mode="1")
    # The river stays visible beneath the arch. Its deck links the two walkable banks.
    passage = ImageDraw.Draw(blocked)
    for row in data["roads"]:
        if row["tags"].get("bridge", "no") != "no":
            line(passage, pos(row["line"]), 0, row["width_m"])
    blocked.paste(1, mask=mask)
    packed = zlib.compress(blocked.tobytes())
    (MAP / ("blocked.bin" if name == "regional" else f"{name}_blocked.bin")).write_bytes(packed)
    return cover


def elevation(grid, points):
    """Interpolate the triangle under each footprint vertex, matching City.height_at."""
    x, z = points[:, 0], -points[:, 1]
    east, south, heights = grid
    i, j = np.searchsorted(east, x, side="right") - 1, np.searchsorted(south, z, side="right") - 1
    u = (x - east[i]) / (east[i + 1] - east[i])
    v = (z - south[j]) / (south[j + 1] - south[j])
    a, b, c, d = heights[j, i], heights[j, i + 1], heights[j + 1, i], heights[j + 1, i + 1]
    return np.where(u + v <= 1, a + (b - a) * u + (c - a) * v, d + (c - d) * (1 - u) + (b - d) * (1 - v))


def tank_site(row, seed):
    if row["class"] != "rcc_modern" or row["height_m"] <= 5 or seed % 3 or "parts" in row or "roof_shape" in row:
        return None
    # The mean of the corners can fall in a courtyard or outside a concave terrace.
    inset = Polygon(row["outer"], row["holes"]).buffer(-0.85)
    if inset.is_empty:
        return None
    point = inset.representative_point()
    return round(point.x, 3), round(-point.y, 3)


def mesh(rows, grid, tanks):
    # Index the roof rings, preserving holes, then process all walls of a tile together.
    footprints, faces, edges, offsets, seeds = [], [], [], [], []
    roof_uv = []
    count = 0
    for b in rows:
        corners = []
        ends = []
        offsets.append(count)
        seeds.append(int(b["id"].split("/")[1].split("#")[0]))
        for ring in [b["outer"], *b["holes"]]:
            start = count + len(corners)
            corners.extend(ring[:-1])
            ends.append(len(corners))
            edges.extend(range(start + 1, count + len(corners)))
            edges.append(start)
        xy = np.asarray(corners)
        # Project every ring onto the longest exterior edge, with north pointing along -Z.
        border = np.diff(b["outer"], axis=0)
        dx, dn = border[(border**2).sum(axis=1).argmax()]
        # Match the exported float32 positions before measuring edges far from the origin.
        projected = xy.astype("<f4")
        roof_uv.append((projected - projected[0]) @ [[dx, dn], [dn, -dx]] / np.hypot(dx, dn))
        triangles = mapbox_earcut.triangulate_float64(xy, np.asarray(ends, "uint32"))
        assert triangles.size, b["id"]
        faces.append(triangles.reshape(-1, 3)[:, ::-1] + count)
        footprints.append(xy)
        count += len(corners)
    xy = np.concatenate(footprints)
    roof = np.concatenate(faces).ravel()
    if "ground" in rows[0]:
        low, high = np.array([b["ground"] for b in rows]).T
    else:
        heights = elevation(grid, xy)
        low, high = np.minimum.reduceat(heights, offsets), np.maximum.reduceat(heights, offsets)
    floor = high + .06
    top = floor + [r["height_m"] for r in rows]
    for row, seed, height in zip(rows, seeds, top):
        site = tank_site(row, seed)
        if site:
            tanks.append((site[0], height, site[1]))
    owner = np.repeat(np.arange(len(rows)), np.diff(offsets + [count]))
    levels = np.array([max(1, b["levels"]) for b in rows])[owner]
    brick = np.array([b["class"] in ("newari_traditional", "temple_pagoda") for b in rows])
    palette = np.where(brick, 8 + np.asarray(seeds) % 2, np.asarray(seeds) % 8)
    # Opaque façades use alpha as a stable dye seed shared by walls and roof.
    variation = [(1 + zlib.crc32(b["id"].encode()) % 254) / 255 for b in rows]
    rgba = np.column_stack([PALETTE[palette], variation])[owner]
    points = np.column_stack([xy[:, 0], top[owner], -xy[:, 1]])
    end = points[edges]
    base, far = points.copy(), end.copy()
    base[:, 1] = far[:, 1] = low[owner] - .08
    # Six vertices per wall. Preserve the engine's clockwise front face convention.
    walls = np.stack([base, points, end, end, far, base], axis=1).reshape(-1, 3)
    xyz = np.vstack([walls, points[roof]])
    normal = np.zeros_like(xyz)
    edge = end - points
    length = np.linalg.norm(edge, axis=1)
    assert length.min() > 0 and np.isfinite(xyz).all()
    edge[:, [0, 2]] = -edge[:, [2, 0]] * [1, -1]
    normal[: len(walls)] = (edge / length[:, None]).repeat(6, axis=0)
    normal[len(walls) :, 1] = 1
    tint = np.vstack([rgba.repeat(6, axis=0), rgba[roof] * [0.76, 0.76, 0.76, 1]])
    uv = np.empty((len(xyz), 2))
    uv[: len(walls)] = (
        np.stack([np.maximum(1, np.floor(length / 2.5)), levels], axis=1)[:, None, :]
        * [[0, 0], [0, 1], [1, 1], [1, 1], [1, 0], [0, 0]]
    ).reshape(-1, 2)
    # Negative V is a solid plinth in facade.gdshader. Keep all storeys
    # above the uphill side without adding another wall or draw surface.
    bottom = levels * (base[:, 1] - floor[owner]) / (top - floor)[owner]
    uv[:len(walls)].reshape(-1, 6, 2)[:, [0, 4, 5], 1] = bottom[:, None]
    uv[len(walls) :] = np.concatenate(roof_uv)[roof]
    style = np.zeros_like(uv)
    style[: len(walls), 0] = np.where(brick[owner], 1, 2).repeat(6)
    style[len(walls) :, 0] = np.where(brick[owner[roof]], -5, -4)
    return b"".join(a.astype("<f4").tobytes() for a in [xyz, normal, tint, uv, style])


def blocks(data, grid, *, prefix=""):
    groups = defaultdict(list)
    for row in data["buildings"]:
        x, n = row["outer"][0]
        groups[(floor(x / BLOCK_SIZE), floor(-n / BLOCK_SIZE))].append(row)
    arrays = [np.asarray(grid[key]) for key in ("east", "south", "y")]
    tiles = []
    tanks = []
    with (MAP / f"{prefix}blocks.bin").open("wb") as stream:
        for key, rows in sorted(groups.items()):
            raw = mesh(rows, arrays, tanks)
            blob = zlib.compress(raw, 4)
            points = np.asarray([p for row in rows for p in row["outer"]]) * [1, -1]
            tiles.append(
                [*points.min(axis=0), *points.max(axis=0), stream.tell(), len(blob), len(raw), len(rows)]
            )
            stream.write(blob)
    assert sum(tile[-1] for tile in tiles) == len(data["buildings"])
    np.asarray(tanks, dtype="<f4").tofile(MAP / f"{prefix}tanks.bin")
    return tiles
