"""A continuous shaded relief map and an index of street geometry for close zooms."""

import json
from collections import defaultdict
from itertools import pairwise
from math import floor

import lalitpur
import numpy as np
import osm
import rasterio
import region
import terrain
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, map_coordinates
from shapely import union_all
from shapely.geometry import shape

MAP = region.MAP


def relief(left, top, width, height):
    terrain.fetch()
    # Compute hillshade at about the resolution of the source elevation tile.
    x, z = np.meshgrid(np.linspace(left, left + width, 1400), np.linspace(top, top + height, 1720))
    with rasterio.open(terrain.DEM) as src:
        lon, lat = osm.PROJECT.transform(x + osm.X0, osm.Y0 - z, direction="INVERSE")
        cols, rows = (~src.transform) * (lon, lat)
        y = map_coordinates(src.read(1).astype("f"), [rows - .5, cols - .5], order=1, mode="nearest")
    dz, dx = np.gradient(gaussian_filter(y, .85), 28)
    shade = np.clip((dx + dz) * 66, -52, 39)
    high = np.clip((y - 1310) / 470, 0, 1)
    rgb = np.array([233, 221, 190]) - high[..., None] * [87, 51, 60] + shade[..., None]
    return Image.fromarray(rgb.clip(0, 255).astype("uint8"))


def bake():
    boundaries = json.loads(lalitpur.OUT.with_name("north_boundary.json").read_text())["features"]
    boundaries.append(json.loads(lalitpur.BORDER.read_text()))
    districts = [shape(f["geometry"]) for f in boundaries]
    valley = union_all(districts)
    west, top, width, depth = frame = region.bounds(valley)
    scale = 4096 / max(width, depth)
    size = round(width * scale), round(depth * scale)
    image = relief(*frame).resize(size, Image.Resampling.BICUBIC)
    draw = ImageDraw.Draw(image)

    def path(points):
        return [((x - west) * scale, (-n - top) * scale) for x, n in points]

    places = {}
    lines = []
    for layer in ("extension", "lalitpur", "bhaktapur", "north", "osm"):
        data = json.loads(lalitpur.OUT.with_name(layer + ".json").read_text())
        for b in data["buildings"]:
            draw.polygon(path(b["outer"]), "#b29177")
        if layer == "osm":
            continue
        for p in data["places"]:
            x, n = p["point"]
            tags = p["tags"]
            if tags.get("name"):
                en = tags.get("name:en", tags["name"])
                places[p["id"]] = [en, tags.get("name:ne", tags["name"]), x, -n]
        for row in data["rivers"] + data["roads"]:
            if row["tags"].get("tunnel", "no") != "no":
                continue
            width_m = row["width_m"]
            kind = 0 if "highway" not in row["tags"] else (1 if width_m < 6 else 2 if width_m < 9 else 3)
            lines.append((kind, row))
    groups = defaultdict(list)
    for kind, row in sorted(lines, key=lambda item: item[0]):
        pts = path(row["line"])
        if kind >= 2:
            draw.line(pts, "#bb8554", kind + 1, joint="curve")
        draw.line(pts, ("#458894", "#fbf2da", "#fffbec", "#ffdf9f")[kind], (2, 1, 2, 2)[kind])
        for (x, n), (u, v) in pairwise(row["line"]):
            # Each segment is stored once. The index records its actual extent.
            groups[floor(x / 1000), floor(-n / 1000), kind].extend([(x, -n), (u, -v)])
    mask = Image.new("1", size, 1)
    outlines = []
    for district in districts:
        outline = path(district.exterior.coords)
        ImageDraw.Draw(mask).polygon(outline, 0)
        draw.line(outline, "#937859", 3, joint="curve")
        outlines.append([[x, -n] for x, n in district.exterior.coords])
    image.paste("#c5c6af", mask=mask)
    draw.line(path(valley.exterior.coords), "#645940", 6, joint="curve")
    image.save(MAP / "valley_plan.png")
    tiles = []
    with (MAP / "valley_lines.bin").open("wb") as stream:
        for (_, _, kind), pts in sorted(groups.items()):
            coordinates = np.asarray(pts, dtype="<f4")
            tiles.append([*map(float, coordinates.min(axis=0)), *map(float, coordinates.max(axis=0)),
                          kind, stream.tell() // 8, len(pts)])
            coordinates.tofile(stream)
    osm.save(MAP / "valley_map.json", {
        "frame": frame, "outlines": outlines, "tiles": tiles,
        "places": dict(sorted(places.items(), key=lambda item: item[1][0].casefold())),
    })
    print(len(places), "named places,", len(tiles), "groups", frame)


if __name__ == "__main__":
    bake()
