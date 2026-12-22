"""Fetch the April 2015 Overpass snapshot and build the local metre map."""

import json
import random
from datetime import datetime
from itertools import pairwise
from pathlib import Path

import requests
import yaml
from pyproj import Transformer
from shapely import (
    LineString,
    Point,
    Polygon,
    STRtree,
    box,
    orient_polygons,
    set_precision,
    snap,
)

ROOT = Path(__file__).resolve().parents[1]
CFG = yaml.safe_load((ROOT / "scripts/config.yaml").read_text())
DATE = CFG["snapshot_date"]
WEST, SOUTH, EAST, NORTH = CFG["bbox_wgs84"]
RAW = ROOT / f"data/raw/osm-{DATE[:10]}-{WEST}-{SOUTH}-{EAST}-{NORTH}.json"
OUTPUT = ROOT / "data/processed/osm.json"
PROJECT = Transformer.from_crs(CFG["crs_source"], CFG["crs_work"], always_xy=True)
X0, Y0 = PROJECT.transform(*CFG["origin_wgs84"])
QUERY = f"""[out:json][timeout:90][date:"{DATE}"];
node({SOUTH},{WEST},{NORTH},{EAST})->.nodes;
way(bn.nodes)->.ways;
(
  node.nodes[~"^(historic|building|amenity|tourism|natural|man_made|place|leisure|waterway)$"~"."];
  .ways;
  rel(bw.ways)[type=multipolygon];
);
out meta geom;"""


def validate(data, query=QUERY):
    if DATE != "2015-04-01T00:00:00Z" or f'[date:"{DATE}"]' not in query or data.get("query") != query:
        raise ValueError("Unexpected date or map extent in snapshot")
    if not data.get("elements") or data.get("remark"):
        raise ValueError(data.get("remark") or "Empty Overpass response")
    cutoff = datetime.fromisoformat(DATE)
    seen = set()
    for el in data["elements"]:
        key = el["type"], el["id"]
        if key in seen or datetime.fromisoformat(el["timestamp"]) > cutoff:
            raise ValueError(f"Duplicate or late edit for {key}")
        seen.add(key)


def save(path, data):
    path.parent.mkdir(exist_ok=True, parents=True)
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":"), allow_nan=False))
    tmp.replace(path)


ENDPOINTS = (
    "https://overpass-api.de/api/interpreter",
    "https://maps.vk.com/osm/tools/overpass/api/interpreter",
)


def read(raw=RAW, query=QUERY, endpoints=ENDPOINTS):
    if raw.exists():
        try:
            cached = json.loads(raw.read_text())
            validate(cached, query)
        except (ValueError, KeyError, TypeError, AttributeError) as error:
            raise ValueError(f"Invalid historical cache {raw}: {error}") from error
        return cached["elements"]
    headers = {"User-Agent": "Kathmandu2071/0.1 (+https://github.com/milandahal1000/3d-map-final)"}
    for endpoint in endpoints:
        try:
            response = requests.get(endpoint, params={"data": query}, headers=headers, timeout=(10, 150))
            response.raise_for_status()
            data = response.json()
            data.update(query=query, endpoint=endpoint)
            validate(data, query)
        except (requests.RequestException, ValueError, KeyError) as error:
            print(f"{endpoint} failed: {error}")
            continue
        for element in data["elements"]:
            element.pop("user", None)
            element.pop("uid", None)
        save(raw, {key: data[key] for key in ("query", "endpoint", "elements")})
        return data["elements"]
    raise RuntimeError(f"No valid historical Overpass data for {raw.name}")


# Only retain tags used for display, placement, or classification. The survey also
# includes household and occupancy records that do not belong in the application.
TAGS = {
    "name",
    "name:ne",
    "name:en",
    "name:np",
    "name:new",
    "int_name",
    "building",
    "building:part",
    "building:levels",
    "building:structure",
    "building:colour",
    "height",
    "roof:shape",
    "roof:material",
    "roof:height",
    "roof:colour",
    "start_date",
    "amenity",
    "highway",
    "surface",
    "width",
    "area",
    "bridge",
    "layer",
    "water",
    "waterway",
    "natural",
    "landuse",
    "leisure",
    "historic",
    "tourism",
    "religion",
    "man_made",
    "place",
    "shop",
}
WIDTH = {
    "primary": 12,
    "secondary": 8,
    "tertiary": 6,
    "residential": 5,
    "unclassified": 5,
    "service": 4,
    "living_street": 4,
    "pedestrian": 3,
    "footway": 2.5,
    "cycleway": 2.5,
    "steps": 2,
}
FLOOR = {
    "newari_traditional": 2.4,
    "rcc_modern": 3.0,
    "rcc_mixed": 2.7,
    "rana_palace": 4.0,
    "shed_kiosk": 2.5,
    "temple_pagoda": 3.0,
    "stupa": 2.5,
    "tower": 3.5,
}
PROFILE_LEVELS = {"shed_kiosk": 1, "rana_palace": 3, "temple_pagoda": 4, "stupa": 2}
MAX_LEVELS = {"newari_traditional": 5, "rcc_mixed": 6}


def local(p):
    x, y = PROJECT.transform(p["lon"], p["lat"], errcheck=True)
    return round(x - X0, 3), round(y - Y0, 3)


def vertices(obj):
    return [local(pt) for pt in obj["geometry"]]


BOUNDS = Polygon([local({"lon": x, "lat": y}) for x, y in box(WEST, SOUTH, EAST, NORTH).exterior.coords])


def number(value):
    try:
        n = float(value.removesuffix("m").strip())
        if 0 < n < 200:
            return n
    except ValueError:
        pass


# Approximate the smaller house fronts along Indra Chowk, Ason and Thahity.
MARKET_ROUTE = LineString([(140, 145), (296, 232), (563, 392), (456, 642), (426, 715)])


def building_class(tags, shape):
    kind = tags.get("building")
    if tags.get("man_made") == "tower" or kind == "tower":
        return "tower"
    if kind == "Buddha_Stupa":
        return "stupa"
    if kind == "temple" or tags.get("amenity") == "place_of_worship":
        return "temple_pagoda"
    if tags.get("name") == "Gaddi Baithak":
        return "rana_palace"
    if tags.get("historic") or tags.get("amenity") == "shelter":
        return "newari_traditional"
    if kind == "roof" or shape.area < 12:
        return "shed_kiosk"
    structure = tags.get("building:structure", "")
    if "concrete" in structure and "brick" in structure:
        return "rcc_mixed"
    if "concrete" in structure or kind in ("school", "hospital", "office", "commercial"):
        return "rcc_modern"
    if "brick" in structure or shape.distance(Point(0, 0)) < 225:
        return "newari_traditional"
    if kind == "yes" and "name" not in tags and shape.area < 180 and shape.distance(MARKET_ROUTE) < 50:
        return "newari_traditional"
    return "rcc_modern"


def classify(record, shape, *, kind=None):
    seed = int(record["id"].split("/")[1].split("#")[0])
    tags = record["tags"]
    kind = kind or building_class(tags, shape)
    floor = FLOOR[kind]
    h = number(tags.get("height", ""))
    levels = number(tags.get("building:levels", ""))
    roof = 1.6 if kind == "newari_traditional" else 0
    if record["id"] == "way/183562980":
        # The Maju outline says 0.1 m, but its mapped top tier (248256020) reaches 21.5 m.
        h, source = 21.5, "override"
    elif h:
        source = "height_tag"
    elif levels:
        h, source = levels * floor + roof, "levels_tag"
    elif kind in PROFILE_LEVELS:
        levels = PROFILE_LEVELS[kind]
        h, source = levels * floor + roof, "profile_estimate"
    else:
        # Stable across downloads, tile order and split multipolygons.
        levels = random.Random(record["id"].split("#")[0]).randint(3, MAX_LEVELS.get(kind, 7))
        h, source = levels * floor + roof, "fallback"
    record.update(
        {
            "class": kind,
            "levels": int(levels or max(1, round((h - roof) / floor))),
            "height_m": round(h, 3),
            "height_source": source,
            "seed": seed,
            "damage_2015": "unknown",
        }
    )


def polygon(shape):
    shape = orient_polygons(shape)
    return {"outer": list(shape.exterior.coords), "holes": [list(r.coords) for r in shape.interiors]}


def prepare_buildings(records, shapes, roads):
    tree = STRtree(shapes)
    for i, shape in enumerate(shapes):
        for j in sorted(tree.query(shape, predicate="dwithin", distance=0.3)):
            if j >= i:
                continue
            other = shapes[j]
            candidate = snap(shapes[i], other, 0.3)
            if (
                candidate.is_valid
                and candidate.area >= 6
                and candidate.intersection(other).area <= shapes[i].intersection(other).area
            ):
                shapes[i] = candidate

    tree = STRtree(shapes)
    streets = STRtree([LineString(r["line"]).buffer(r["width_m"] / 2) for r in roads])
    for i, (record, shape) in enumerate(zip(records, shapes)):
        classify(record, shape)
        record.update(polygon(shape))
        party, facing = [], []
        outer = record["outer"]
        for index, (a, b) in enumerate(pairwise(outer)):
            edge = LineString([a, b])
            if any(
                j != i and shapes[j].boundary.intersection(edge).length > 0
                for j in tree.query(edge, predicate="intersects")
            ):
                party.append(index)
                continue
            # Cast six metres outwards (right of the CCW ring) to find street frontage.
            x, y = edge.centroid.coords[0]
            k = 6 / edge.length
            ray = LineString([(x, y), (x + (b[1] - a[1]) * k, y - (b[0] - a[0]) * k)])
            hits = streets.query(ray, predicate="intersects")
            if not len(hits):
                continue
            distance = min(edge.centroid.distance(streets.geometries[j].intersection(ray)) for j in hits)
            if not any(
                j != i and edge.centroid.distance(shapes[j].intersection(ray)) < distance
                for j in tree.query(ray, predicate="intersects")
            ):
                facing.append(index)
        record.update(party_wall_edges=party, street_facing_edges=facing)


def project(elements):
    ways = {obj["id"]: obj for obj in elements if obj["type"] == "way"}
    # The multipolygons in this snapshot each have one closed outer way.
    relations = {}
    for obj in elements:
        if obj["type"] == "relation":
            (outer,) = [m["ref"] for m in obj["members"] if m["role"] == "outer"]
            if outer not in ways:
                raise ValueError(f"Missing outer way {outer}")
            relations[outer] = obj

    shapes = []
    result = {k: [] for k in ("buildings", "roads", "areas", "points")}
    for obj in elements:
        if obj["type"] == "relation":
            continue
        rel = relations.get(obj["id"]) if obj["type"] == "way" else None
        source = rel or obj
        tags = obj.get("tags", {}) | source.get("tags", {})
        tags = {k: v for k, v in tags.items() if k in TAGS}
        record = {"id": f"{source['type']}/{source['id']}", "tags": tags}
        if obj["type"] == "node":
            result["points"].append(record | {"point": local(obj)})
            continue
        if not tags:
            continue
        points = vertices(obj)
        if "highway" in tags and tags.get("area") != "yes":
            line = LineString(points).intersection(BOUNDS)
            width = number(tags.get("width", "")) or WIDTH.get(tags["highway"], 4)
            for i, part in enumerate(getattr(line, "geoms", [line])):
                if part.length > 0:
                    key = record["id"] + (f"#{i}" if i else "")
                    result["roads"].append(
                        record
                        | {"id": key, "line": list(set_precision(part, 0.001).coords), "width_m": width}
                    )
            continue
        if points[0] != points[-1]:
            continue
        holes = [vertices(m) for m in rel["members"] if m["role"] == "inner"] if rel else []
        shape = Polygon(points, holes)
        if not shape.is_valid:
            raise ValueError(f"Invalid geometry {record['id']}")
        if tags.get("building", "no") != "no" or tags.get("man_made") == "tower":
            if shape.area < 6:
                continue
            shapes.append(shape)
            result["buildings"].append(record)
        elif "building:part" not in tags:
            clipped = set_precision(shape.intersection(BOUNDS), 0.001)
            if clipped.area > 0:
                result["areas"].append(record | polygon(clipped))
    prepare_buildings(result["buildings"], shapes, result["roads"])
    return result


if __name__ == "__main__":
    data = project(read())
    save(OUTPUT, data)
    print({key: len(array) for key, array in data.items()})
