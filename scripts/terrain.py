"""Bake the local grid and ground cover from the dated map and the GLO-30 tile."""

import hashlib
import json
import random
from collections import Counter

import city_data
import footpaths
import mapbox_earcut
import numpy as np
import rasterio
import region
import requests
import valley
from osm import CFG, OUTPUT, PROJECT, ROOT, X0, Y0, save
from PIL import Image, ImageDraw, ImageFilter
from rasterio.warp import Resampling, reproject
from scipy.ndimage import gaussian_filter, map_coordinates
from shapely import LineString, Point, Polygon, STRtree, box, contains_xy
from shapely.affinity import rotate

TILE = "Copernicus_DSM_COG_10_N27_00_E085_00_DEM"
URL = f"https://copernicus-dem-30m.s3.amazonaws.com/{TILE}/{TILE}.tif"
DIGEST = "5a0ec09cda62bcacfccacae0724e6493bee8f3f6fe11fb0ef47ccf3fa3716194"
MAP = ROOT / "godot/map"
STEP = CFG["terrain_resolution_m"]
# East and south offsets. Keep (0,0) exactly on a sample in both grids.
LEFT, TOP, WIDTH, DEPTH = -400, -1280, 1740, 2000
SIZE = 2049
DEM = ROOT / "data/raw/dem.tif"
SCALE = 2


def fetch():
    if not DEM.exists():
        reply = requests.get(URL, timeout=(15, 180))
        reply.raise_for_status()
        if hashlib.sha256(reply.content).hexdigest() != DIGEST:
            raise ValueError("GLO-30 source has changed, verify the new tile first")
        DEM.parent.mkdir(exist_ok=True, parents=True)
        DEM.write_bytes(reply.content)
    if hashlib.sha256(DEM.read_bytes()).hexdigest() != DIGEST:
        raise ValueError("Wrong DEM tile checksum")


def axis(a, b, core, length, windows):
    # Keep the original 10 m grid at each site. The long gap east of Boudha is scenery.
    rim = np.cumsum(np.geomspace(STEP * 2, 1200, 76)).round()
    samples = np.arange(a, b + 1, 2 * STEP)
    samples = samples[(samples <= 7200) | (samples >= 10200) | (samples % 100 == 0)]
    for lo, span in [(core, length), *windows]:
        samples = np.union1d(samples, np.arange(lo, lo + span + 1, STEP))
    return np.r_[a - rim[::-1], samples, b + rim]


def shape(row):
    return Polygon(row["outer"], row["holes"])


def openings(sites):
    # Remove complete grid cells, then triangulate the level rim right up to each surveyed or modelled edge.
    pit = rotate(box(568.4, -355.9, 594.4, -329.9), -13.43)
    for name, outline in [("sundhara", pit), ("rani_pokhari", sites["way/21565774"])]:
        x1, y1, x2, y2 = outline.bounds
        left, top = np.floor([x1 / STEP, -y2 / STEP]) * STEP
        right, bottom = np.ceil([x2 / STEP, -y1 / STEP]) * STEP
        rim = [[left, top], [right, top], [right, bottom], [left, bottom]]
        rim += [[x, -n] for x, n in list(outline.exterior.coords)[:-1]]
        indices = mapbox_earcut.triangulate_float64(np.array(rim), np.array([4, len(rim)], "uint32"))
        yield {"site": name, "rim": rim, "faces": indices.tolist()}


def terrain(areas, extension, outline, patches):
    left, top, width, depth = region.bounds(outline)
    region_bounds = left, top, width, depth
    west, south, east, north = map(int, city_data.BHAKTAPUR.bounds)
    bhaktapur = [west, -north, east - west, north - south]
    # Keep the existing DEM sample locations fixed when extending the playable surface.
    cx, cz = 4190, top + depth // 2
    width = east + 2 * STEP - left
    assert max(cx - left, left + width - cx, depth // 2) <= SIZE // 2 * STEP
    with rasterio.open(DEM) as src:
        dem = np.empty((SIZE, SIZE), np.float32)
        origin = rasterio.transform.from_origin(
            X0 + cx - STEP * SIZE / 2, Y0 - cz + STEP * SIZE / 2, STEP, STEP
        )
        reproject(
            rasterio.band(src, 1),
            dem,
            dst_transform=origin,
            dst_crs=CFG["crs_work"],
            resampling=Resampling.cubic,
        )
        dem = gaussian_filter(dem, 3.2)
        # A single level for the linked open squares. Feather the transition into the streets.
        v, u = np.indices(dem.shape)
        x = cx + (u - SIZE // 2) * STEP
        z = cz + (v - SIZE // 2) * STEP
        # Shallow incisions follow open channels, including where a bridge masks the water.
        channels = Image.new("L", (SIZE, SIZE))
        draw = ImageDraw.Draw(channels)
        for channel in extension["rivers"]:
            path = [
                (round((e - cx) / STEP) + SIZE // 2, round((-n - cz) / STEP) + SIZE // 2)
                for e, n in channel["line"]
            ]
            draw.line(path, 255, max(1, round(channel["width_m"] / STEP)))
        dem -= gaussian_filter(np.asarray(channels, dtype="f") / 255, 0.65) * 2.6
        sites = {a["id"]: shape(a) for a in areas}
        # Restrict flattening to bounded ponds. Riverbanks slope with the local ground.
        for area in extension["areas"]:
            tags = area["tags"]
            if area["id"] in sites or tags.get("natural") != "water" or tags.get("water") == "river":
                continue
            pond = shape(area)
            x1, n1, x2, n2 = pond.bounds
            window = (
                slice(max(0, int(SIZE // 2 + (-n2 - cz) / STEP) - 4), int(SIZE // 2 + (-n1 - cz) / STEP) + 6),
                slice(max(0, int(SIZE // 2 + (x1 - cx) / STEP) - 4), int(SIZE // 2 + (x2 - cx) / STEP) + 6),
            )
            mask = contains_xy(pond.buffer(8), x[window], -z[window])
            if mask.any():
                patch = dem[window]
                patch[mask] = np.median(patch[mask])
        plazas = []
        for key, patch in patches.items():
            x0, n0 = patch["pin"][:2]
            plazas.append(
                Point(x0, n0).buffer({"swayambhunath": 38, "patan": 48, "boudha": 68, "bhaktapur": 72}[key])
            )
        for surface in [
            *plazas,
            Polygon([(-104, -39), (143, -53), (172, 118), (52, 153), (-114, 59)]),
            Point(523, -371).buffer(24),
            sites["way/70954208"].buffer(7),  # Sundhara steps
            sites["way/136526480"].union(sites["way/246827162"]).convex_hull,  # Indra Chowk
            sites["way/326105495"],  # Asan
            sites["way/81148059"].union(sites["way/184884797"]),  # Both halves of Tundikhel
            *(
                shape(a)
                for a in areas
                if a["tags"].get("natural") == "water"
                or a["tags"].get("leisure") == "common"
                and shape(a).area < 4000
            ),
        ]:
            x1, n1, x2, n2 = surface.bounds
            window = np.ix_(
                (z[:, 0] >= -n2 - 90) & (z[:, 0] <= -n1 + 90), (x[0] >= x1 - 90) & (x[0] <= x2 + 90)
            )
            xx, nn = x[window], -z[window]
            mask = contains_xy(surface, xx, nn)
            if mask.any():
                weight = gaussian_filter(contains_xy(surface.buffer(20), xx, nn).astype("f"), 1.25)
                patch = dem[window]
                dem[window] += (np.median(patch[mask]) - patch) * np.minimum(1, weight * 1.1)
        cuts = list(openings(sites))
        for cut in cuts:
            (x1, z1), _, (x2, z2), _ = cut["rim"][:4]
            patch = (x >= x1) & (x <= x2) & (z >= z1) & (z <= z2)
            dem[patch] = np.median(dem[patch])
        assert 1100 < dem.min() and dem.max() < 2800
        assert dem[(abs(x) < 2000) & (abs(z) < 2000)].min() > 1200
        lo, hi = float(dem.min()), float(dem.max())
        processed = OUTPUT.parent
        ((dem - lo) * 65535 / (hi - lo)).round().clip(0, 65535).astype("<u2").tofile(
            processed / "terrain.raw"
        )
        height = float(dem[SIZE // 2 - cz // STEP, SIZE // 2 - cx // STEP])
        meta = {
            "minH": lo,
            "maxH": hi,
            "origin_height_m": height,
            "origin_utm": [X0, Y0],
            "size": SIZE,
            "step_m": STEP,
            "crs": CFG["crs_work"],
            "northwest_sample_utm": list(origin * (0.5, 0.5)),
            "format": "uint16 little-endian, north first",
        }
        save(processed / "terrain_meta.json", meta)
        windows = [p["bounds"] for p in patches.values()]
        east = axis(left, left + width, LEFT, WIDTH, [(l, w) for l, t, w, h in windows])
        south = axis(top, top + depth, TOP, DEPTH, [(t, h) for l, t, w, h in windows])
        overview = valley.overview(dem, cx, cz, STEP, extension, outline, patches)
        overview.save(MAP / "valley.png")
        gx, gz = np.meshgrid(east, south)
        lon, lat = PROJECT.transform(gx + X0, Y0 - gz, direction="INVERSE")
        cols, rows = (~src.transform) * (lon, lat)
        hills = map_coordinates(src.read(1), [rows - 0.5, cols - 0.5], order=1, mode="nearest")
        local = map_coordinates(
            dem, [(gz - cz) / STEP + SIZE // 2, (gx - cx) / STEP + SIZE // 2], order=1, mode="nearest"
        )
        blend = np.clip(np.maximum(abs(gx - (left + width / 2)) - width / 2, abs(gz - cz) - depth / 2) / 950, 0, 1)
        grid = np.round(local * (1 - blend) + hills * blend - height, 3)
        return {
            "east": east.tolist(),
            "south": south.tolist(),
            "y": grid.tolist(),
            "bounds": [LEFT, TOP, WIDTH, DEPTH],
            "cuts": cuts,
            "extent": list(outline.bounds),
            "region": region_bounds,
            "bhaktapur": bhaktapur,
            "overview": valley.VIEW,
            "surface": [left, top, width, depth],
            "start": 76,
            "step": STEP,
            "origin_height_m": height,
        }


def paint(data, bounds=None):
    left, top, width, depth = bounds or (LEFT, TOP, WIDTH, DEPTH)
    # RGB masks are asphalt, vegetation and water. Paving covers the remaining surface.
    size = width * SCALE, depth * SCALE
    mask = Image.new("RGB", size)
    shade = Image.new("L", size)
    shadow = ImageDraw.Draw(shade)
    minimap = Image.new("RGB", size, "#dec9a9")
    layers = ImageDraw.Draw(mask), ImageDraw.Draw(minimap)

    def pos(points):
        return [(round((x - left) * SCALE), round((-n - top) * SCALE)) for x, n in points]

    if bounds:
        key = data["pin"][4]
        radius = {"way/56688295": 65, "way/201223707": 31}.get(key)
        if radius:
            x, n = data["pin"][:2]
            plaza = pos(Point(x, n).buffer(radius).exterior.coords)
            layers[0].polygon(plaza, "#380000")
            layers[1].polygon(plaza, "#ead3b7")
    for row in sorted(data["areas"], key=lambda a: a["tags"].get("natural") == "water"):
        tags = row["tags"]
        if tags.get("natural") == "water" or "waterway" in tags:
            colors = "#0000ff", "#48868a"
        elif (
            tags.get("landuse") in ("grass", "meadow", "recreation_ground", "military")
            or tags.get("leisure") in ("park", "pitch")
            or row["id"] == "way/81148060"
        ):
            colors = "#00ff00", "#8d9a6b"
        elif (
            (bounds and (tags.get("highway") == "pedestrian" or row["id"] == "way/197122578"))
            or tags.get("surface") in ("brick", "cobblestone")
            or tags.get("amenity") == "marketplace"
            or row["id"] in {"way/70954208", "way/136526480"}
            or "Chowk" in tags.get("name", "")
        ):
            colors = "#380000", "#ead3b7"
        else:
            continue
        for layer, color in zip(layers, colors):
            layer.polygon(pos(row["outer"]), color)
    for row in sorted(data["roads"], key=lambda r: r["width_m"]):
        points = pos(footpaths.plaza_path(row))
        wide = (1.5 if row["id"] == "way/197122576" else row["width_m"]) * SCALE
        road = row["tags"]["highway"] not in ("footway", "steps", "pedestrian", "living_street")
        if row["tags"].get("bridge", "no") == "no":
            layers[0].line(points, "#960000" if road else "#510000", round(wide + 1.6), joint="curve")
            layers[0].line(points, "#ff0000" if road else "#2a0000", round(wide), joint="curve")
        layers[1].line(points, "#fff6da", round(max(5, wide)), joint="curve")
    if not bounds:
        # The plinths in landmark_models extend past the mapped temple walls.
        # Leave a stone margin on both sides of the narrow Durbar Square lane.
        for x, n, yaw, size in [(-35.67, 45.75, -17.5, 24.93), (-23.24, 65.29, -22.24, 13.22)]:
            r = size / 2 + .8
            plinth = rotate(box(x-r, n-r, x+r, n+r), yaw)
            layers[0].polygon(pos(plinth.exterior.coords), "black")
    for b in data["buildings"]:
        shadow.polygon(pos(b["outer"]), 200)
        layers[1].polygon(pos(b["outer"]), "#804638" if b["class"] == "temple_pagoda" else "#ab866e")
        for h in b["holes"]:
            shadow.polygon(pos(h), 0)
            layers[1].polygon(pos(h), "#dec9a9")
    # Ink in the joints and at the edge of plinths, even on the low graphics preset.
    for row in data["roads"]:
        points = pos(footpaths.plaza_path(row))
        shadow.line(points, fill=58, width=round((row["width_m"] + 1.2) * SCALE), joint="curve")
        shadow.line(points, fill=0, width=round(row["width_m"] * SCALE), joint="curve")
    ao = Image.blend(
        shade.filter(ImageFilter.GaussianBlur(2)), shade.filter(ImageFilter.GaussianBlur(7)), 0.55
    )
    if bounds:
        mask.putalpha(ao.point(lambda v: 255 - v))
        return mask, minimap.resize((width, depth), Image.Resampling.LANCZOS)
    ao.save(MAP / "shade.png")
    mask.save(MAP / "cover.png")
    minimap.resize((WIDTH, DEPTH), Image.Resampling.LANCZOS).save(MAP / "plan.png")
    return mask


def trees(data, mask, region_bounds=None):
    left, top, width, depth = region_bounds or [LEFT, TOP, WIDTH, DEPTH]
    rng = random.Random(2071)
    occupied = STRtree(
        [shape(b) for b in data["buildings"]]
        + [shape(a) for a in data["areas"] if a["id"] in ("way/70954208", "way/193705373")]
    )
    result = [r["point"] + [11.0] for r in data.get("points", []) if r["tags"].get("natural") == "tree"]

    tower_view = LineString([(472, -341), (522.77, -370.86)]).buffer(4)

    def plant(x, n):
        if region_bounds and LEFT <= x <= LEFT + WIDTH and TOP <= -n <= TOP + DEPTH:
            return
        i, j = int((x - left) * mask.width / width), int((-n - top) * mask.height / depth)
        if not (0 <= i < mask.width and 0 <= j < mask.height):
            return
        if (
            mask.getpixel((i, j))[::2] == (0, 0)
            and not tower_view.contains(Point(x, n))
            and not occupied.query(Point(x, n), predicate="dwithin", distance=2.5).size
        ):
            result.append([round(x, 2), round(n, 2), round(rng.uniform(4, 10), 2)])

    for row in data["areas"]:
        if row["tags"].get("leisure") == "park" or (region_bounds and row["tags"].get("natural") == "wood"):
            poly = shape(row)
            x, y, u, v = poly.bounds
            for _ in range(int((u - x) * (v - y) / 98)):
                px, pn = rng.uniform(x, u), rng.uniform(y, v)
                if poly.contains(Point(px, pn)):
                    plant(px, pn)
    for r in data["roads"]:
        if r["width_m"] >= (8 if region_bounds else 6):
            path = LineString(r["line"])
            for side in [-1, 1]:
                edge = path.offset_curve(side * (r["width_m"] / 2 + 2))
                for d in np.arange(6, edge.length, 30 if region_bounds else 18):
                    p = edge.interpolate(d + rng.uniform(-4, 4))
                    plant(p.x, p.y)
    if region_bounds:
        return result
    shore = next(shape(a) for a in data["areas"] if a["id"] == "way/21565774").buffer(4).exterior
    for d in np.arange(0, shore.length, 16):
        p = shore.interpolate(d + rng.uniform(-3, 3))
        if p.distance(Point(789.789, 430.04)) > 6:
            plant(p.x, p.y)
    return result


def poles(data):
    shapes = STRtree([shape(b) for b in data["buildings"]])
    groups = []
    for r in data["roads"]:
        if r["tags"]["highway"] not in ("residential", "secondary", "tertiary", "living_street", "primary"):
            continue
        edge = LineString(r["line"]).offset_curve(r["width_m"] / 2 + 0.46)
        prev = []
        for d in np.arange(3.0, edge.length - 1.0, 20.0):
            p = edge.interpolate(d)
            if shapes.query(p, predicate="dwithin", distance=0.52).size:
                prev = []
                continue
            xy = [round(p.x, 2), round(p.y, 2)]
            if prev and shapes.query(LineString([prev[-1], xy]), predicate="intersects").size:
                prev = []
            if not prev:
                groups.append(prev)
            prev.append(xy)
    return [g for g in groups if len(g) >= 2]


def export(data):
    MAP.mkdir(exist_ok=True, parents=True)
    (MAP / "landmarks.json").write_bytes((ROOT / "data/landmarks/landmarks.json").read_bytes())
    outline = city_data.coverage()
    extension = json.loads(OUTPUT.with_name("extension.json").read_text())
    bhaktapur = json.loads(OUTPUT.with_name("bhaktapur.json").read_text())
    for district in (extension, bhaktapur):
        district["rivers"] = [
            r for r in district["rivers"]
            if r["tags"].get("covered") != "yes" and r["tags"].get("tunnel", "no") == "no"
        ]
    patches = json.loads(valley.OUTPUT.read_text())
    combined = {layer: extension[layer] + bhaktapur[layer] for layer in extension}
    grid = terrain(data["areas"], combined, outline, patches)
    region_cover = region.landscape(extension, data, outline)
    east_cover = region.landscape(
        bhaktapur, {"buildings": []}, city_data.BHAKTAPUR, name="bhaktapur", frame=grid["bhaktapur"]
    )
    # Detailed visits replace their streamed counterparts, including collision meshes.
    upgraded = {b["id"] for p in patches.values() for b in p["buildings"]}
    detailed = [
        b for b in combined["buildings"] if ("parts" in b or "roof_shape" in b) and b["id"] not in upgraded
    ]
    # Give the surrounding temples the same pitched roof treatment as the square.
    detailed.extend(
        b for b in bhaktapur["buildings"] if b["class"] == "temple_pagoda" and b["id"] not in upgraded
    )
    for b in detailed:
        b.update(seed=int(b["id"].split("/")[1]), party_wall_edges=[], street_facing_edges=[])
        upgraded.add(b["id"])
    # Distinct source IDs can trace the very same walls. Prefer known heights over estimates.
    blocks = {}
    for b in combined["buildings"]:
        if b["id"] in upgraded:
            continue
        outline = shape(b).normalize()
        if outline not in blocks or blocks[outline]["height_source"] in ("fallback", "profile_estimate"):
            blocks[outline] = b
    tiles = region.blocks({"buildings": list(blocks.values())}, grid)
    sources = Counter(b["height_source"] for b in blocks.values())
    sources.update(b["height_source"] for b in data["buildings"] + detailed)
    for patch in patches.values():
        sources.update(b["height_source"] for b in patch["buildings"])
    tagged = sources["height_tag"] + sources["levels_tag"]
    print(
        f"Playable footprints: {tagged:,} tagged heights or levels, {sources['fallback']:,} "
        f"seeded 3–7 floor fallbacks, {sources.total() - tagged - sources['fallback']:,} "
        f"mapped parts or special profiles. {dict(sources)}"
    )
    cover = paint(data)
    vegetation = trees(data, cover) + trees(extension, region_cover, grid["region"])
    # The dense square retains its own trees. Use the new layer outside that window.
    left, top, width, depth = patches["bhaktapur"]["bounds"]
    vegetation.extend(
        p for p in trees(bhaktapur, east_cover, grid["bhaktapur"])
        if not (left <= p[0] < left + width and top <= -p[1] < top + depth)
    )
    atlas = Image.new("RGBA", (valley.SIDE * 2 * SCALE,) * 2)
    plans = Image.new("RGB", (valley.SIDE * 2,) * 2)
    waters = {a["id"]: a["outer"] for a in data["areas"] if a["tags"].get("natural") == "water"}
    for idx, (key, patch) in enumerate(patches.items()):
        mask, plan = paint(patch, patch["bounds"])
        u, v = idx % 2 * valley.SIDE, idx // 2 * valley.SIDE
        atlas.paste(mask, (u * SCALE, v * SCALE))
        plans.paste(plan, (u, v))
        waters.update({a["id"]: a["outer"] for a in patch["areas"] if a["tags"].get("natural") == "water"})
        if key == "bhaktapur":
            vegetation.extend(trees(patch, mask, patch["bounds"]))
        patches[key] = {k: patch[k] for k in ("bounds", "pin", "spawn", "buildings")}
    # Keep the estimated plantings away from temple platforms and the two stupa circuits.
    for key, radius in [("swayambhunath", 40), ("patan", 32), ("bhaktapur", 38), ("boudha", 66)]:
        x, n = patches[key]["pin"][:2]
        vegetation = [p for p in vegetation if (p[0] - x) ** 2 + (p[1] - n) ** 2 > radius**2]
    atlas.save(MAP / "sites_cover.png")
    plans.save(MAP / "sites_plan.png")
    for row in data["buildings"] + detailed + [b for patch in patches.values() for b in patch["buildings"]]:
        rings = [row["outer"], *row["holes"]]
        points = np.vstack([r[:-1] for r in rings])
        indices = mapbox_earcut.triangulate_float64(
            points, np.cumsum([len(r) - 1 for r in rings], dtype="uint32")
        )
        row["roof_faces"] = indices.tolist()
        site = region.tank_site(row, row["seed"])
        if site:
            row["tank"] = site
        for part in row.get("parts", []):
            ring = np.array(part["outer"][:-1])
            part["faces"] = mapbox_earcut.triangulate_float64(ring, np.array([len(ring)], "uint32")).tolist()
    save(
        MAP / "city.json",
        {
            "grid": grid,
            "tiles": tiles,
            "mask_size": region_cover.size,
            "buildings": data["buildings"],
            "district_details": detailed,
            "trees": vegetation,
            "poles": poles(data),
            "water": waters,
            "valley": patches,
            "bridge": next(r["line"] for r in data["roads"] if r["id"] == "way/169116990"),
        },
    )
    print(
        f"{len(data['buildings'])} central and {len(blocks)} streamed buildings across {len(tiles)} tiles, {len(upgraded)} detailed buildings outside the core, {len(vegetation)} trees. Origin {grid['origin_height_m']:.2f} m."
    )


if __name__ == "__main__":
    fetch()
    export(json.loads(OUTPUT.read_text()))
