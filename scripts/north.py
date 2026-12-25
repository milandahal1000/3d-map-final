"""Complete Kathmandu and Bhaktapur districts in the 1 April 2015 scene."""

import argparse
import gzip
import json
import time

import city_data
import fetch_data
import lalitpur
import numpy as np
import osm
import rasterio
import region
import terrain
from scipy.ndimage import gaussian_filter, map_coordinates
from shapely import MultiLineString, Polygon, build_area, union_all
from shapely.geometry import mapping, shape

ROOT = osm.ROOT
MAP = ROOT / "godot/map"
OUT = osm.OUTPUT.with_name("north.json")
BORDER = OUT.with_name("north_boundary.json")
TILES = (
    (85.18, 27.56, 85.24, 27.83),
    (85.50, 27.61, 85.58, 27.83),
    (85.24, 27.56, 85.38, 27.585),
    (85.24, 27.81, 85.50, 27.83),
    (85.24, 27.585, 85.50, 27.67),
    (85.24, 27.75, 85.50, 27.81),
    (85.24, 27.67, 85.29, 27.75),
    (85.29, 27.67, 85.34, 27.71),
    (85.29, 27.71, 85.34, 27.75),
    (85.34, 27.67, 85.39, 27.75),
    (85.39, 27.67, 85.50, 27.75),
)


def boundaries():
    query = f'[out:json][timeout:90][date:"{osm.DATE}"];rel(id:4583247,4583251);out meta geom;'
    rows = osm.read(ROOT / "data/raw/north-districts.json", query, city_data.ENDPOINTS)
    features = []
    for row in rows:
        name, version = {4583247: ("Kathmandu", 7), 4583251: ("Bhaktapur", 6)}[row["id"]]
        assert row["version"] == version
        boundary = build_area(MultiLineString([osm.vertices(m) for m in row["members"] if m["type"] == "way"]))
        assert isinstance(boundary, Polygon) and boundary.is_valid
        print(name, boundary.bounds, boundary.area / 1e6, flush=True)
        props = {"name": name, "id": f'relation/{row["id"]}', "version": version, "date": osm.DATE}
        features.append({"type": "Feature", "properties": props, "geometry": mapping(boundary)})
    osm.save(BORDER, {"type": "FeatureCollection", "features": features})
    return union_all([shape(f["geometry"]) for f in features])


def read():
    # Reuse the valley archive for footprints. Request roads separately so the
    # directed traffic graph has access, one-way and roundabout tags.
    indexed = {"node": {}, "way": {}, "relation": {}}
    for i, (w, s, e, n) in enumerate(TILES):
        bbox = f"({s},{w},{n},{e})"
        extra = f"way[building]{bbox};" if i < 4 else ""
        query = f"""[out:json][timeout:120][date:"{osm.DATE}"];
(
way[highway]{bbox};
way[waterway]{bbox};
way[natural~"^(wood|water|grassland|scrub)$"]{bbox};
way[landuse~"^(grass|forest|farmland|meadow|orchard)$"]{bbox};
way[leisure]{bbox};
{extra}
)->.ways;
(.ways;node[place][name]{bbox};rel(bw.ways)[type=multipolygon];);
out meta geom;"""
        path = ROOT / f"data/raw/north/{w}-{s}-{e}-{n}.json"
        if not path.exists():
            time.sleep(2)
        print("Reading", bbox, flush=True)
        rows = osm.read(path, query, city_data.ENDPOINTS)
        for row in rows:
            group = indexed[row["type"]]
            if group.setdefault(row["id"], row) != row:
                raise ValueError(f"Conflicting versions for {row['id']}")
    return indexed


def additional(boundary):
    south = shape(json.loads(OUT.with_name("lalitpur_boundary.json").read_text())["geometry"])
    return boundary.difference(union_all([city_data.coverage(), city_data.BHAKTAPUR, south]))


def extract():
    extra = additional(boundaries())
    model = city_data.project(read(), extra, include_core=True)
    with gzip.open(fetch_data.ARCHIVE) as source:
        archive = json.load(source)
    assert archive["date"] == osm.DATE and not archive["missing_tiles_wgs84"]
    seen = {b["id"] for b in model["buildings"]}
    for name in ("extension", "bhaktapur", "lalitpur", "osm"):
        layer = json.loads(OUT.with_name(name + ".json").read_text())
        seen.update(b["id"] for b in layer["buildings"])
    for row in archive["buildings"]:
        if row["id"] in seen:
            continue
        fp = Polygon(row["outer"], row["holes"])
        if extra.covers(fp.representative_point()):
            model["buildings"].append({k: v for k, v in row.items() if k not in {"tags", "seed"}})
    print({k: len(v) for k, v in model.items()})
    osm.save(OUT, model)


def heights(frame):
    """Replace only the distant slopes around the playable Lalitpur and city grid."""
    terrain.fetch()
    left, top, width, depth = frame
    old = json.loads((MAP / "lalitpur.json").read_text())["grid"]
    ox, oz = (np.asarray(old[k]) for k in ("east", "south"))
    oy = np.fromfile(MAP / "lalitpur_heights.bin", "<f4").reshape(len(oz), len(ox))
    origin = json.loads((MAP / "city.json").read_text())["grid"]["origin_height_m"]
    # Retain the original 20 m cells and detailed central streets verbatim.
    rim = np.cumsum(np.geomspace(40, 1200, 76)).round()
    east = np.r_[left - rim[::-1], np.arange(left, ox[76], 40), ox[76:-76],
                 np.arange(ox[-77] + 40, left + width, 40), left + width, left + width + rim]
    south = np.r_[top - rim[::-1], np.arange(top, oz[76], 40), oz[76:]]
    x, z = np.meshgrid(east, south)
    with rasterio.open(terrain.DEM) as src:
        lon, lat = osm.PROJECT.transform(x + osm.X0, osm.Y0 - z, direction="INVERSE")
        cols, rows = (~src.transform) * (lon, lat)
        y = map_coordinates(src.read(1).astype("f"), [rows - .5, cols - .5], order=1, mode="nearest")
        del lon, lat, rows, cols
    y = gaussian_filter(y, 1.05) - origin
    distance = np.maximum(np.maximum(ox[76] - x, x - ox[-77]), oz[76] - z)
    edge = (distance > 0) & (distance < 400)
    previous = region.elevation((ox, oz, oy), np.column_stack((x[edge], -np.minimum(z[edge], oz[-1] - .01))))
    y[edge] = previous + (y[edge] - previous) * (distance[edge] / 400)
    i, j = int(east.searchsorted(ox[76])), int(south.searchsorted(oz[76]))
    y[j:, i:i + len(ox) - 152] = oy[76:, 76:-76]
    # Store only the added vertices in row order. The shared middle comes from lalitpur_heights.
    y[distance > 0].astype("<f4").tofile(MAP / "north_heights.bin")
    return {"east": east.tolist(), "south": south.tolist(), "y": y, "insert": [i, j, 76]}


def bake():
    boundary = union_all([shape(f["geometry"]) for f in json.loads(BORDER.read_text())["features"]])
    extra = additional(boundary)
    frame = region.bounds(boundary)
    grid = heights(frame)
    print("Expanded grid", grid["y"].shape, flush=True)
    data = json.loads(OUT.read_text())
    tiles = region.blocks(data, grid, prefix="north_")
    print(len(tiles), "blocks", flush=True)
    data["rivers"] = [r for r in data["rivers"]
                      if r["tags"].get("covered") != "yes" and r["tags"].get("tunnel", "no") == "no"]
    cover = region.landscape(data, {"buildings": []}, extra, name="north", frame=frame)
    lalitpur.vegetation(data, cover, frame, prefix="north")
    # The same street tile can straddle both sides of a district boundary.
    roads = data["roads"] + json.loads(lalitpur.OUT.read_text())["roads"]
    streets = lalitpur.street_tiles(roads, prefix="valley")
    print(len(streets["tiles"]), "street tiles", flush=True)
    grid.pop("y")
    osm.save(MAP / "north.json", {"grid": dict(grid, region=frame), "mask_size": cover.size,
                                 "tiles": tiles, "streets": streets})


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--extract", action="store_true")
    if parser.parse_args().extract:
        extract()
    else:
        bake()
