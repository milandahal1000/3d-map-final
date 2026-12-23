"""Extract lower-detail blocks and the wider street network from the April 2015 snapshot."""

import json

from shapely import (
    LineString,
    MultiLineString,
    Point,
    Polygon,
    box,
    build_area,
    line_merge,
    make_valid,
    prepare,
    set_precision,
)
from shapely.geometry import shape

if __package__:
    from . import building_parts, osm
else:
    import building_parts
    import osm

RAW = osm.ROOT / "data/raw/city"
OUTPUT = osm.OUTPUT.with_name("extension.json")
BOUNDARY = osm.OUTPUT.with_name("boundary.json")
BHAKTAPUR_TILE = (85.38, 27.66, 85.5, 27.75)
# An east/north map frame around the historical city, not an administrative boundary.
BHAKTAPUR = box(10400, -4900, 14400, -2300)
TILES = (
    (85.265, 27.69, 85.305, 27.725),
    (85.345, 27.69, 85.38, 27.725),
    (85.305, 27.69, 85.325, 27.725),
    (85.325, 27.69, 85.345, 27.725),
    (85.296, 27.725, 85.348, 27.744),
    (85.281, 27.682, 85.304, 27.69),
    (85.312, 27.671, 85.355, 27.69),
    (85.284, 27.724, 85.297, 27.743),
    (85.3335, 27.7438, 85.3465, 27.7515),
    (85.3475, 27.7245, 85.362, 27.7365),
    (85.362, 27.7245, 85.376, 27.7365),
    (85.354, 27.673, 85.372, 27.691),
    (85.344, 27.666, 85.355, 27.672),
    (85.276, 27.677, 85.302, 27.691),
    (85.301, 27.67, 85.313, 27.691),
    (85.301, 27.656, 85.323, 27.672),
    (85.323, 27.656, 85.341, 27.672),
)
ENDPOINTS = osm.ENDPOINTS + ("https://overpass.private.coffee/api/interpreter",)
WIDTH = osm.WIDTH | {"trunk": 12, "trunk_link": 6, "primary_link": 6, "path": 2, "track": 3}
WATER_WIDTH = {"river": 10, "stream": 4, "canal": 3}
TRAFFIC_TAGS = {"oneway", "junction", "access", "vehicle", "motor_vehicle", "motorcar", "motorcycle", "bicycle"}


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
        # Keep Patan's ground-level buildings and Dharahara's tower above its separate plinth.
        if not info or (
            "building:part" in info and info.get("building") != "yes" and info.get("man_made") != "tower"
        ):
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


def project(data, boundary, *, detailed=False, include_core=False):
    prepare(boundary)
    core = set() if include_core else {r["id"] for r in json.loads(osm.OUTPUT.read_text())["buildings"]}
    result = {k: [] for k in ("buildings", "roads", "rivers", "areas", "places")}
    for number, node in data["node"].items():
        point = osm.local(node)
        if boundary.covers(Point(point)):
            result["places"].append({"id": f"node/{number}", "point": point, "tags": tags(node)})
    for number, row in data["way"].items():
        info = tags(row)
        if "highway" in info and info.get("area") != "yes":
            layer = "roads"
            # Traffic uses the continuous district roads, including those under the detailed squares.
            if not detailed:
                info.update((k, v) for k, v in row["tags"].items() if k in TRAFFIC_TAGS)
        elif info.get("waterway") in WATER_WIDTH:
            layer = "rivers"
        else:
            continue
        if len(row["nodes"]) < 2:
            continue
        source = LineString(osm.vertices(row))
        # Preserve the original direction for river flow and one-way streets.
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
                elif key in building_parts.PARTS:
                    building_parts.add_parts(record, data["way"])
                    block.update({k: record[k] for k in ("base_m", "height_m", "height_source", "parts")})
                elif info.get("roof:shape") in ("pyramidal", "dome") and footprint.equals(
                    footprint.convex_hull
                ):
                    block["roof_shape"] = info["roof:shape"]
                    if block["height_source"] in ("fallback", "profile_estimate"):
                        # Preserve the modelled shrine profiles instead of assigning residential floors.
                        block["height_source"] = "profile_estimate"
                        if block["roof_shape"] == "pyramidal":
                            block["height_m"] = round(8 * (footprint.area / 32) ** 0.5, 2)
                            block["levels"] = 1
                        else:
                            block.update(height_m=12, levels=4)
                result["buildings"].append({"id": segment_id(key, i)} | block | osm.polygon(footprint))
        elif any(
            k in info for k in ("natural", "waterway", "landuse", "leisure", "area", "amenity", "surface")
        ):
            clipped = set_precision(region.intersection(boundary), 0.001)
            for i, part in enumerate(parts(clipped, Polygon)):
                result["areas"].append({"id": segment_id(key, i), "tags": info} | osm.polygon(part))
    return result


if __name__ == "__main__":
    for path, source, bounds in [
        (OUTPUT, TILES, coverage()),
        (OUTPUT.with_name("bhaktapur.json"), [BHAKTAPUR_TILE], BHAKTAPUR),
    ]:
        model = project(read(source), bounds)
        osm.save(path, model)
        print(path.name, {key: len(records) for key, records in model.items()})
