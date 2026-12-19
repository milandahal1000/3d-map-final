"""Combine the 2015 Kathmandu municipal boundary and the H16 Ring Road loop."""

from shapely import (
    LineString,
    orient_polygons,
    polygonize_full,
    set_precision,
    union_all,
)
from shapely.geometry import mapping

if __package__:
    from . import osm
else:
    import osm

RAW = osm.ROOT / f"data/raw/boundary-{osm.DATE[:10]}.json"
OUTPUT = osm.OUTPUT.with_name("boundary.json")
QUERY = f'[out:json][timeout:90][date:"{osm.DATE}"];rel(id:4583125,4659866);out meta geom;'


def build(elements):
    relations = {e["id"]: e for e in elements if e["type"] == "relation"}
    if len(elements) != 2 or relations.keys() != {4583125, 4659866}:
        raise ValueError("Expected both the Kathmandu municipality and H16 relations")
    regions = {}
    for name, key, version, count in (("ring", 4659866, 3, 68), ("kmc", 4583125, 4, 4)):
        relation = relations[key]
        members = relation["members"]
        if relation["version"] != version or len(members) != count:
            raise ValueError(f"Unexpected version or member count for {name}")
        lines = [LineString(osm.vertices(m)) for m in members]
        polygons, cuts, dangles, invalid = polygonize_full(lines)
        if not cuts.is_empty or not dangles.is_empty or not invalid.is_empty:
            raise ValueError(f"Incomplete or invalid linework for {name}")
        # The H16 ways enclose both the city and a small traffic circle. Keep both.
        regions[name] = union_all(polygons.geoms)
    regions["phase3"] = regions["kmc"].intersection(regions["ring"])
    regions["coverage"] = regions["kmc"].union(regions["ring"])
    features = []
    for name, polygon in regions.items():
        polygon = orient_polygons(set_precision(polygon, 0.001))
        if polygon.geom_type != "Polygon" or polygon.interiors or not polygon.covers(osm.BOUNDS):
            raise ValueError(f"Expected one continuous {name} polygon covering the old core")
        features.append({"type": "Feature", "properties": {"id": name}, "geometry": mapping(polygon)})
    return {"type": "FeatureCollection", "features": features}


if __name__ == "__main__":
    osm.save(OUTPUT, build(osm.read(RAW, QUERY)))
    print(f"Wrote {OUTPUT.name} for {osm.DATE}")
