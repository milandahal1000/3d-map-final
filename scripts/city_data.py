"""Extract lower-detail blocks and the wider street network from the April 2015 snapshot."""

import json

from shapely import (
    LineString,
    MultiLineString,
    Point,
    Polygon,
    build_area,
    line_merge,
    make_valid,
    prepare,
    set_precision,
)
from shapely.geometry import shape

if __package__:
    from . import osm
else:
    import osm

RAW = osm.ROOT / "data/raw/city"
OUTPUT = osm.OUTPUT.with_name("extension.json")
BOUNDARY = osm.OUTPUT.with_name("boundary.json")
TILES = (
    (85.265, 27.69, 85.305, 27.725),
    (85.345, 27.69, 85.38, 27.725),
    (85.305, 27.69, 85.325, 27.725),
    (85.325, 27.69, 85.345, 27.725),
    (85.296, 27.725, 85.348, 27.744),
    (85.281, 27.682, 85.304, 27.69),
    (85.312, 27.671, 85.355, 27.69),
)
ENDPOINTS = osm.ENDPOINTS + ("https://overpass.private.coffee/api/interpreter",)
WIDTH = osm.WIDTH | {"trunk": 12, "trunk_link": 6, "primary_link": 6, "path": 2, "track": 3}
WATER_WIDTH = {"river": 10, "stream": 4, "canal": 3}


def query(west, south, east, north):
    return f"""[out:json][timeout:120][date:"{osm.DATE}"];
node({south},{west},{north},{east})->.nodes;
way(bn.nodes)->.ways;
(
  node.nodes[place][name];
  .ways;
  rel(bw.ways)[type=multipolygon];
);
out meta geom;"""


def tile_path(west, south, east, north):
    return RAW / f"{osm.DATE[:10]}-{west}-{south}-{east}-{north}.json"


def read(tiles=TILES):
    indexed = {"node": {}, "way": {}, "relation": {}}
    for bounds in tiles:
        rows = osm.read(tile_path(*bounds), query(*bounds), ENDPOINTS)
        for row in rows:
            group = indexed[row["type"]]
            if group.setdefault(row["id"], row) != row:
                raise ValueError(f"Conflicting versions of {row['type']}/{row['id']}")
    return indexed


def coverage():
    features = json.loads(BOUNDARY.read_text())["features"]
    return shape(next(row["geometry"] for row in features if row["properties"]["id"] == "coverage"))


def tags(row):
    return {
        k: v for k, v in row.get("tags", {}).items() if k in osm.TAGS or k in ("tunnel", "covered", "ref")
    }


def parts(geom, kind):
    if geom.is_empty:
        return
    if isinstance(geom, kind):
        yield geom
    elif hasattr(geom, "geoms"):
        for child in geom.geoms:
            yield from parts(child, kind)


def polygons(data):
    # OSM relations can store building tags on the outer way or on the relation.
    # Join split rings and subtract courtyard holes before clipping.
    assigned = set()
    for number, row in data["relation"].items():
        members = [m for m in row["members"] if m["type"] == "way" and m["role"] in ("", "outer", "inner")]
        outer = [m["ref"] for m in members if m["role"] != "inner"]
        if not outer:
            continue
        info = tags(data["way"].get(outer[0], {})) | tags(row)
        if not info:
            continue
        region = build_area(MultiLineString([osm.vertices(m) for m in members]))
        if not region.is_empty:
            assigned.update(outer)
            yield f"relation/{number}", info, region
    for number, row in data["way"].items():
        if number in assigned or len(row["nodes"]) < 4 or row["nodes"][0] != row["nodes"][-1]:
            continue
        info = tags(row)
        if not info or "building:part" in info:
            continue
        region = Polygon(osm.vertices(row))
        yield f"way/{number}", info, region if region.is_valid else make_valid(region)


def line_width(info):
    width = osm.number(info.get("width", ""))
    if width:
        return width
    if "highway" in info:
        return WIDTH.get(info["highway"], 4)
    name = info.get("name", "").lower()
    if "bagmati" in name:
        return 28
    if "shnumati" in name:
        return 20
    return WATER_WIDTH[info["waterway"]]


def segment_id(key, index):
    return f"{key}#{index}" if index else key


def project(data, boundary, *, detailed=False):
    prepare(boundary)
    core = {r["id"] for r in json.loads(osm.OUTPUT.read_text())["buildings"]}
    result = {k: [] for k in ("buildings", "roads", "rivers", "areas", "places")}
    for number, node in data["node"].items():
        point = osm.local(node)
        if boundary.covers(Point(point)):
            result["places"].append({"id": f"node/{number}", "point": point, "tags": tags(node)})
    for number, row in data["way"].items():
        info = tags(row)
        if "highway" in info and info.get("area") != "yes":
            layer = "roads"
        elif info.get("waterway") in WATER_WIDTH:
            layer = "rivers"
        else:
            continue
        if len(row["nodes"]) < 2:
            continue
        source = LineString(osm.vertices(row))
        # Merge fragments coinciding with the boundary, preserving river flow direction.
        clipped = (
            source if boundary.covers(source) else line_merge(source.intersection(boundary), directed=True)
        )
        for i, part in enumerate(parts(set_precision(clipped, 0.001), LineString)):
            result[layer].append(
                {
                    "id": segment_id(f"way/{number}", i),
                    "tags": info,
                    "line": list(part.coords),
                    "width_m": line_width(info),
                }
            )
    for key, info, region in polygons(data):
        if key in core or not boundary.intersects(region):
            continue
        if info.get("building", "no") != "no" or info.get("man_made") == "tower":
            for i, footprint in enumerate(parts(set_precision(region, 0.001), Polygon)):
                if footprint.area < 6 or not boundary.covers(footprint.representative_point()):
                    continue
                record = {"id": key, "tags": info}
                osm.classify(record, footprint)
                block = {k: record[k] for k in ("class", "levels", "height_m", "height_source")}
                if detailed:
                    block.update(tags=info, seed=record["seed"])
                result["buildings"].append({"id": segment_id(key, i)} | block | osm.polygon(footprint))
        elif any(
            k in info for k in ("natural", "waterway", "landuse", "leisure", "area", "amenity", "surface")
        ):
            clipped = set_precision(region.intersection(boundary), 0.001)
            for i, part in enumerate(parts(clipped, Polygon)):
                result["areas"].append({"id": segment_id(key, i), "tags": info} | osm.polygon(part))
    return result


if __name__ == "__main__":
    model = project(read(), coverage())
    osm.save(OUTPUT, model)
    print({key: len(records) for key, records in model.items()})
