"""Build four 480 m landmark neighbourhoods in the existing local UTM frame."""

from shapely import Point, Polygon, box

if __package__:
    from . import building_parts, city_data, osm
else:
    import building_parts
    import city_data
    import osm

OUTPUT = osm.OUTPUT.with_name("valley.json")
BHAKTAPUR = (85.422, 27.666, 85.435, 27.678)
SIDE = 480
# Tile, footprint, local east/north, yaw, model height, walk entry in east/south and eye target.
SITES = {
    "patan": (city_data.TILES[6], "way/120443307", (1765.38, -3379.41, -15.83, 19.67), (1785, 3397, 10)),
    "bhaktapur": (BHAKTAPUR, "way/211081981", (11971.44, -3695.18, -13, 15.7), (11945, 3690, 7.8)),
    "swayambhunath": (
        city_data.TILES[0],
        "way/201223707",
        (-1579.11, 1244.62, 8.26, 30.78),
        (-1550, -1244, 15.5),
    ),
    "boudha": (city_data.TILES[1], "way/56688295", (5486.77, 1874.81, -9.86, 43.45), (5498, -1939, 19)),
}


def build(key):
    tile, osm_id, pin, spawn = SITES[key]
    x, n = pin[:2]
    west, north = round(x / 10) * 10 - SIDE // 2, round(n / 10) * 10 + SIDE // 2
    bounds = box(west, north - SIDE, west + SIDE, north)
    data = city_data.read([tile])
    result = city_data.project(data, bounds, detailed=True)
    buildings = result["buildings"]
    shapes = [Polygon(b["outer"], b["holes"]) for b in buildings]
    osm.prepare_buildings(buildings, shapes, result["roads"])
    for b, p in zip(buildings, shapes):
        # Low values on stepped shrines often describe only the stone platform.
        if b["id"] in building_parts.PARTS:
            building_parts.add_parts(b, data["way"])
        elif b["class"] == "temple_pagoda" and b["height_m"] < 2.5:
            b.update(height_m=12 if p.area > 55 else 6, height_source="profile_estimate")
        if key in ("patan", "bhaktapur") and b["class"] == "rcc_modern" and p.distance(Point(x, n)) < 130:
            if "parts" in b:
                b["class"] = "newari_traditional"
            else:
                osm.classify(b, p, kind="newari_traditional")
    result.update(bounds=[west, -north, SIDE, SIDE], pin=[*pin, osm_id], spawn=spawn)
    return result


if __name__ == "__main__":
    patches = {key: build(key) for key in SITES}
    osm.save(OUTPUT, patches)
    for name, patch in patches.items():
        print(name, len(patch["buildings"]), len(patch["roads"]), len(patch["areas"]))


# North-up, one pixel represents ten metres, including the terrain between the four visits.
VIEW = [-4400, -5800, 18820, 11400]


def overview(dem, cx, cz, step, extension, outline, patches):
    import numpy as np
    from PIL import Image, ImageDraw

    left, top, w, h = VIEW
    x0, z0 = dem.shape[0] // 2 + (left - cx) // step, dem.shape[0] // 2 + (top - cz) // step
    y = dem[z0 : z0 + h // step, x0 : x0 + w // step]
    assert y.shape == (h // step, w // step)
    dz, dx = np.gradient(y, step)
    relief = np.clip((dx * 0.7 + dz) * 0.63, -0.28, 0.35)
    green = np.clip((y - 1305) / 265, 0, 1)
    colors = np.array([225, 207, 176]) + green[:, :, None] * [-90, -48, -62]
    image = Image.fromarray(np.clip(colors * (1 + relief[:, :, None]), 0, 255).astype("uint8"))
    draw = ImageDraw.Draw(image, "RGBA")

    def px(points):
        return [((x - left) / step, (-n - top) / step) for x, n in points]

    for data in [extension, *patches.values()]:
        for road in data["roads"]:
            draw.line(px(road["line"]), (255, 248, 226, 195), 1 if road["width_m"] < 8 else 3)
        for b in data["buildings"]:
            draw.polygon(px(b["outer"]), (146, 100, 84, 100))
        for r in data.get("rivers", []):
            draw.line(px(r["line"]), "#518d97", max(2, round(r["width_m"] / step)))
    for boundary in (outline, city_data.BHAKTAPUR):
        draw.line(px(boundary.exterior.coords), "#886548", 3, joint="curve")
    return image
