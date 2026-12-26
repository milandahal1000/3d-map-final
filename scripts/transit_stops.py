"""Match April 2015 highway=bus_stop nodes to through lanes in the playable map."""

import json

import city_data
import numpy as np
import osm
from shapely import Point, STRtree, linestrings, points

MAP = osm.ROOT / "godot/map"


def match(nodes):
    lanes = np.fromfile(MAP / "traffic.bin", "<f4").reshape(-1, 4)
    decks = np.fromfile(MAP / "traffic_decks.bin", "u1")
    ends = lanes[lanes[:, 3].astype(int), :2]
    lengths = np.linalg.norm(ends - lanes[:, :2], axis=1)
    usable = np.flatnonzero((lanes[:, 2] >= 6) & (decks == 0) & (lengths >= 13))
    tree = STRtree(linestrings(np.stack((lanes[usable, :2], ends[usable]), axis=1)))
    junctions = json.loads((MAP / "junctions.json").read_text())
    bars = STRtree(points([a["point"] for j in junctions for a in j["arms"]]))
    stops = []
    for node in nodes:
        x, north = osm.local(node)
        source = Point(x, -north)
        candidates = []
        for k in tree.query(source, predicate="dwithin", distance=21.):
            lane = int(usable[k])
            line = tree.geometries[k]
            # Keep the full length of a city bus clear of both bends.
            along = np.clip(line.project(source), 6., line.length - 6.)
            spot = line.interpolate(along)
            if spot.distance(source) > 21 or len(bars.query(spot, predicate="dwithin", distance=12.)):
                continue
            if any(spot.distance(Point(s["point"])) < 32 for s in stops):
                continue
            # Prefer a kerb to the driver's left. Godot coordinates are south-positive.
            direction = (ends[lane] - lanes[lane, :2]) / lengths[lane]
            cross = direction[0] * (-north - spot.y) - direction[1] * (x - spot.x)
            score = spot.distance(source) + (6 if cross > 0 else 0)
            candidates.append((score, lane, spot, line.length - along))
        if candidates:
            _, lane, spot, back = min(candidates, key=lambda option: option[:2])
            stops.append({"node": node["id"], "name": node["tags"].get("name", ""),
                          "point": [round(spot.x, 3), round(spot.y, 3)], "lane": lane, "back": round(back, 3)})
    return stops


if __name__ == "__main__":
    query = f'[out:json][timeout:90][date:"{osm.DATE}"];node[highway=bus_stop](27.39,85.18,27.83,85.58);out meta;'
    nodes = osm.read(osm.ROOT / "data/raw/valley-bus-stops.json", query, city_data.ENDPOINTS)
    stops = match(nodes)
    assert stops
    osm.save(MAP / "transit_stops.json", stops)
    print(len(stops), "usable stops from", len(nodes), "historical nodes")
