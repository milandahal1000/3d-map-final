"""Extend the 1 April 2015 scene to the entire Lalitpur District."""

import argparse
import json
import zlib
from collections import defaultdict
from math import floor

import city_data
import numpy as np
import osm
import rasterio
import region
import terrain
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, map_coordinates, maximum_filter
from shapely import MultiLineString, Point, Polygon, build_area
from shapely.geometry import mapping, shape

OUT = osm.OUTPUT.with_name("lalitpur.json")
BORDER = OUT.with_name("lalitpur_boundary.json")
MAP = region.MAP
TILES = (
    (85.23, 27.4, 85.445, 27.58),
    (85.23, 27.58, 85.35, 27.66),
    (85.35, 27.58, 85.445, 27.66),
    (85.23, 27.66, 85.31, 27.695),
    (85.31, 27.66, 85.345, 27.675),
    (85.31, 27.675, 85.345, 27.695),
    (85.345, 27.66, 85.445, 27.695),
)


def extract():
    query = f'[out:json][timeout:90][date:"{osm.DATE}"];rel(4583253);out meta geom;'
    row, = osm.read(osm.ROOT / "data/raw/lalitpur-boundary.json", query, city_data.ENDPOINTS)
    assert row["version"] == 13 and row["tags"]["admin_level"] == "6"
    district = build_area(MultiLineString([osm.vertices(m) for m in row["members"] if m["type"] == "way"]))
    assert isinstance(district, Polygon) and district.is_valid and 394e6 < district.area < 395e6
    osm.save(BORDER, {
        "type": "Feature",
        "properties": {"id": "relation/4583253", "version": row["version"], "date": osm.DATE},
        "geometry": mapping(district),
    })
    # Patan already has detailed buildings and a connected street graph inside the Ring Road.
    extension = district.difference(city_data.coverage()).difference(city_data.BHAKTAPUR)
    data = city_data.project(city_data.read(TILES), extension)
    known = set()
    for name in ("extension", "bhaktapur"):
        layer = json.loads(OUT.with_name(name + ".json").read_text())
        known.update(terrain.shape(b).normalize() for b in layer["buildings"])
    buildings = []
    for b in data["buildings"]:
        footprint = terrain.shape(b).normalize()
        if footprint not in known:
            buildings.append(b)
            known.add(footprint)
    data["buildings"] = buildings
    osm.save(OUT, data)
    print({k: len(v) for k, v in data.items()}, flush=True)


def heights(old, frame):
    """Keep the old surface exact. Sample GLO-30 to the south, with a new distant rim."""
    terrain.fetch()
    west, top, width, depth = frame
    x0, z0, w, h = old["surface"]
    rim = np.cumsum(np.geomspace(40, 1200, 76)).round()
    east = np.r_[west - rim[::-1], np.arange(west, x0, 20), np.asarray(old["east"])[old["start"]:]]
    east = np.union1d(east, np.arange(7200, 10200, 20))
    end = top + depth
    south = np.r_[np.asarray(old["south"])[:-old["start"]], np.arange(z0 + h + 20, end, 20), end, end + rim]
    x, z = np.meshgrid(east, south)
    with rasterio.open(terrain.DEM) as src:
        lon, lat = osm.PROJECT.transform(x + osm.X0, osm.Y0 - z, direction="INVERSE")
        cols, rows = (~src.transform) * (lon, lat)
        y = map_coordinates(src.read(1).astype("f"), [rows - .5, cols - .5], order=1, mode="nearest")
    y = gaussian_filter(y, 1.1) - old["origin_height_m"]
    # Interpolate added columns on the existing triangles to avoid a seam east of Patan.
    distance = np.maximum(x0 - x, z - (z0 + h))
    i = distance < 400
    arrays = [np.asarray(old[k]) for k in ("east", "south", "y")]
    previous = region.elevation(arrays, np.column_stack((np.minimum(x[i], east[-1] - .001), -z[i])))
    y[i] = previous + (y[i] - previous) * np.clip(distance[i] / 400, 0, 1)
    y.astype("<f4").tofile(MAP / "lalitpur_heights.bin")
    return {"east": east.tolist(), "south": south.tolist(), "y": y}


def street_tiles(roads, prefix="lalitpur"):
    """Stream a high resolution road mask near the viewer, with a margin to hide tile changes."""
    step, pad = 1024, 128
    groups = defaultdict(list)
    for street in sorted(roads, key=lambda r: r["width_m"]):
        if street["tags"].get("bridge", "no") != "no":
            continue
        for a, b in zip(street["line"], street["line"][1:]):
            x1, x2 = sorted((a[0], b[0]))
            z1, z2 = sorted((-a[1], -b[1]))
            for j in range(floor((z1 - pad - 20) / step), floor((z2 + pad + 20) / step) + 1):
                for i in range(floor((x1 - pad - 20) / step), floor((x2 + pad + 20) / step) + 1):
                    groups[i, j].append((street, a, b))
    size = step + pad * 2
    tiles = {}
    with (MAP / f"{prefix}_streets.bin").open("wb") as output:
        for (i, j), lines in sorted(groups.items()):
            mask = Image.new("L", (size * 3, size * 3))
            draw = ImageDraw.Draw(mask)
            for street, a, b in lines:
                points = [((x - i * step + pad) * 3, (-n - j * step + pad) * 3) for x, n in (a, b)]
                pedestrian = street["tags"]["highway"] in {"footway", "steps", "pedestrian", "living_street", "path"}
                draw.line(points, 44 if pedestrian else 255, max(1, round(street["width_m"] * 3)))
            raw = mask.resize((size, size), Image.Resampling.BOX).tobytes()
            blob = zlib.compress(raw, 3)
            tiles[f"{i},{j}"] = [output.tell(), len(blob)]
            output.write(blob)
    return {"step": step, "pad": pad, "tiles": tiles}


def plan(data, district, frame, grid):
    """North-up relief with a readable hierarchy of roads, waterways and settlement footprints."""
    left, top, width, depth = frame
    scale = 1 / 12
    size = round(width * scale), round(depth * scale)
    col = np.interp(left + np.arange(size[0]) / scale, grid["east"], np.arange(len(grid["east"])))
    row = np.interp(top + np.arange(size[1]) / scale, grid["south"], np.arange(len(grid["south"])))
    y = map_coordinates(grid["y"], np.meshgrid(row, col, indexing="ij"), order=1)
    dz, dx = np.gradient(gaussian_filter(y, 2), 1 / scale)
    shade = np.clip((dx + dz) * 68, -47, 38)
    high = np.clip((y - 15) / 430, 0, 1)
    rgb = np.array([228, 216, 183]) - high[..., None] * [82, 49, 58] + shade[..., None]
    image = Image.fromarray(rgb.clip(0, 255).astype("uint8"))
    draw = ImageDraw.Draw(image)

    def path(points):
        return [((x - left) * scale, (-n - top) * scale) for x, n in points]

    for b in data["buildings"]:
        draw.polygon(path(b["outer"]), "#ad8467")
    for river in data["rivers"]:
        draw.line(path(river["line"]), "#428090", max(2, round(river["width_m"] * .25)))
    for r in sorted(data["roads"], key=lambda r: r["width_m"]):
        points = path(r["line"])
        if r["width_m"] >= 6:
            draw.line(points, "#af8152", 7)
            draw.line(points, "#fff4d7", 4)
        else:
            draw.line(points, "#fff7e5", 2 if r["width_m"] >= 3 else 1)
    outline = path(district.exterior.coords)
    mask = Image.new("1", size, 1)
    ImageDraw.Draw(mask).polygon(outline, 0)
    image.paste("#c6beac", mask=mask)
    draw.line(outline, "#72513a", 8, joint="curve")
    image.save(MAP / "lalitpur_plan.png")


def vegetation(data, cover, frame, prefix="lalitpur"):
    """Estimate groves on an 8 m grid. Each byte holds eight planting sites."""
    left, top, width, depth = frame
    size = (int(np.ceil(width / 64)) * 8, int(np.ceil(depth / 8)))
    rng = np.random.default_rng(2071)
    woodland = Image.new("L", size)
    draw = ImageDraw.Draw(woodland)
    for a in data["areas"]:
        if a["tags"].get("landuse") != "forest" and a["tags"].get("natural") != "wood":
            continue
        for index, ring in enumerate([a["outer"], *a["holes"]]):
            draw.polygon([((x - left) / 8, (-n - top) / 8) for x, n in ring], int(index == 0))
    # Vary density in clusters and keep trunks off roads, bridges, rivers and buildings.
    groves = Image.fromarray(rng.random((size[1] // 16, size[0] // 16), dtype="f")).resize(
        size, Image.Resampling.BICUBIC)
    z = top + np.arange(size[1])[:, None] * 8
    rural = np.clip((z - 4800) / 10000, 0, 1)
    if prefix == "north":
        x = left + np.arange(size[0])[None, :] * 8
        rural = np.clip((np.hypot(x - 2800, z) - 8500) / 7400, 0, 1)
    density = (.025 + .57 * rural) * np.clip((np.asarray(groves) - .42) * 2, 0, 1)
    density = np.maximum(density, .65 * np.asarray(woodland))
    # Each planting is jittered by up to 3 m in the game. Reserve a clear margin.
    row = np.minimum(((np.arange(size[1]) * 8 + 4) * cover.height / depth).astype(int), cover.height - 1)
    col = np.minimum(((np.arange(size[0]) * 8 + 4) * cover.width / width).astype(int), cover.width - 1)
    blocked = np.asarray(cover.getchannel("A")) < 240
    for channel in ("R", "B"):
        blocked |= np.asarray(cover.getchannel(channel)) > 0
    clear = ~maximum_filter(blocked, size=5)[np.ix_(row, col)]
    planted = clear & (rng.random(clear.shape, dtype="f") < density)
    (MAP / f"{prefix}_trees.bin").write_bytes(zlib.compress(np.packbits(planted, axis=1).tobytes()))
    print(planted.sum(), "estimated trees", flush=True)


def landscape(data, district, frame, grid):
    data["rivers"] = [r for r in data["rivers"]
                      if r["tags"].get("covered") != "yes" and r["tags"].get("tunnel", "no") == "no"]
    # Use the existing city ground and water mask in northern Patan. Alpha zero selects it.
    extra = district.difference(city_data.coverage()).difference(city_data.BHAKTAPUR)
    cover = region.landscape(data, {"buildings": []}, extra, name="lalitpur", frame=frame)
    vegetation(data, cover, frame)
    old = json.loads(OUT.with_name("extension.json").read_text())
    for key in ("buildings", "roads", "rivers"):
        data[key].extend(old[key])
    plan(data, district, frame, grid)
    return cover


def places():
    """Include the already-built part of Patan in the district place finder."""
    district = shape(json.loads(BORDER.read_text())["geometry"])
    entries = {}
    for path in (OUT, OUT.with_name("extension.json")):
        for node in json.loads(path.read_text())["places"]:
            x, north = node["point"]
            if not district.covers(Point(x, north)):
                continue
            tags = node["tags"]
            name = tags.get("name:en", tags["name"])
            entries[node["id"]] = [name, tags.get("name:ne", tags["name"]), x, -north]
    osm.save(MAP / "lalitpur_places.json", {
        "outline": [[x, -north] for x, north in district.exterior.coords],
        "places": dict(sorted(entries.items(), key=lambda t: t[1][0].casefold())),
    })


def bake():
    places()
    district = shape(json.loads(BORDER.read_text())["geometry"])
    frame = region.bounds(district)
    data = json.loads(OUT.read_text())
    grid = heights(json.loads((MAP / "city.json").read_text())["grid"], frame)
    tiles = region.blocks(data, grid, prefix="lalitpur_")
    print(len(tiles), "blocks", flush=True)
    streets = street_tiles(data["roads"])
    print(len(streets["tiles"]), "street tiles", flush=True)
    cover = landscape(data, district, frame, grid)
    osm.save(MAP / "lalitpur.json", {
        "grid": {"region": frame, "east": grid["east"], "south": grid["south"]},
        "mask_size": cover.size, "tiles": tiles, "streets": streets,
    })


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--extract", action="store_true", help="refresh the dated OpenStreetMap extract")
    if parser.parse_args().extract:
        extract()
    else:
        bake()
