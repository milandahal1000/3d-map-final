"""Bake illustrative street furniture against the offline Valley map.

Geometry tests use GIS easting/northing. The 80 m tile records use Godot
easting/south and radians, as in shop_windows.py.
"""
from collections import defaultdict
from math import atan2, cos, floor, sin
from pathlib import Path
import json
import zlib

import numpy as np
import shapely as geo
from shapely import LineString, Polygon, STRtree

if __package__:
    from .stream_map import MAP, Tiles, read
else:
    from stream_map import MAP, Tiles, read

ROOT = Path(__file__).resolve().parents[1]
ROUTES = {"trunk", "primary", "secondary", "tertiary", "unclassified", "residential"}
CELL = 80


def save(name, groups):
    tiles = Tiles(name)
    for key, rows in sorted(groups.items()):
        tiles.put(key, np.asarray(rows, dtype="<f4").tobytes())
    tiles.finish()
    print(name, sum(map(len, groups.values())), "placements", flush=True)


def cell(x, north):
    return floor(float(np.float32(x)) / CELL), floor(float(np.float32(-north)) / CELL)


def streets(layers):
    for layer in layers:
        for row in layer["roads"]:
            tags = row["tags"]
            if tags["highway"] in ROUTES and "tunnel" not in tags and tags.get("area") != "yes":
                yield row


def walkways():
    paths = np.fromfile(MAP / "footpaths.bin", "<f4").reshape(-1, 4)
    xy = paths[:, :2] * [1, -1]
    segments = np.stack((xy[:-1], xy[1:]), axis=1)
    walks = list(geo.linestrings(segments[paths[:-1, 2] < paths[:-1, 3]]))
    # The first steps from a map pin can cross an open square without an
    # explicit footpath. Reserve the approach as well as the NPC routes.
    entrances = [(r["spawn"], r["target"]) for name in
                 ("districts", "bhaktapur_walks", "lalitpur_walks") for r in read(name)]
    entrances.extend((r["spawn"], (r["pin"][0], -r["pin"][1]))
                     for r in read("stream_city")["valley"].values())
    for spawn, target in entrances:
        start = np.array(spawn[:2]) * (1, -1)
        delta = np.array(target[:2]) * (1, -1) - start
        end = start + delta * (20. / max(20., np.linalg.norm(delta)))
        walks.append(LineString([start, end]).buffer(.6))
    return STRtree(walks)


def occupied(city, layers):
    objects = [Polygon(b["outer"], b["holes"]) for layer in [*layers, city, *city["valley"].values()]
               for b in layer["buildings"]]
    objects.extend(Polygon(ring) for ring in city["water"].values())
    for layer in layers:
        objects.extend(Polygon(a["outer"], a["holes"]) for a in layer["areas"]
                       if a["tags"].get("natural") == "water" or "waterway" in a["tags"])
        objects.extend(LineString(r["line"]).buffer(r["width_m"] / 2) for r in layer["rivers"])
    return STRtree(objects)


def utilities(city, roads, lines, walls, paths):
    # Preserve the old-city network and its lamp grid. Exclude existing poles,
    # transit stops, signals, trees and pedestrian routes before sampling.
    fixed = [*np.vstack(city["poles"]), *np.asarray(city["trees"])[:, :2]]
    fixed.extend((s["point"][0], -s["point"][1]) for s in read("transit_stops"))
    fixed.extend((a["point"][0], -a["point"][1]) for j in read("junctions") for a in j["arms"])
    fixtures = STRtree(geo.points(fixed))
    width = np.array([r["width_m"] / 2 for r in roads])
    streets = STRtree(geo.buffer(lines, width + .16, quad_segs=8))
    main = STRtree(geo.points(np.vstack(city["poles"])))
    lanes = np.fromfile(MAP / "traffic.bin", "<f4").reshape(-1, 4)
    xy = lanes[:, :2] * [1, -1]
    traffic = STRtree(geo.linestrings(np.stack((xy, xy[lanes[:, 3].astype(int)]), axis=1)))
    groups = defaultdict(list)
    placed = defaultdict(list)

    def clear(point):
        if streets.query(point, predicate="intersects").size:
            return False
        for tree, distance in [(paths, .735), (walls, .6), (fixtures, 1.9), (main, 18.), (traffic, 1.65)]:
            if tree.query(point, predicate="dwithin", distance=distance).size:
                return False
        x, y = floor(point.x / 9), floor(point.y / 9)
        return not any(point.distance(old) < 9 for i in range(x-1, x+2) for j in range(y-1, y+2)
                       for old in placed.get((i, j), ()))

    def write(run, centerline, lit):
        if len(run) < 2:
            return
        poles = []
        for i, p in enumerate(run):
            a, b = run[max(i-1, 0)], run[min(i+1, len(run)-1)]
            # Local X runs across the road. Shared endpoints use the same
            # bisector, including where a span leaves the pole's tile.
            poles.append((p.x, -p.y, atan2(b.x-a.x, a.y-b.y)))
            placed[floor(p.x/9), floor(p.y/9)].append(p)
        for point, p, other in zip(run, poles, poles[1:] + poles[-1:]):
            # A seventh field selects the street side of the crossarm. The
            # head projects 1.52 m over the carriageway, below the cables.
            lamp = 0
            if lit and walls.query(point, predicate="dwithin", distance=24.).size:
                road = centerline.interpolate(centerline.project(point))
                dot = (road.x-point.x)*cos(p[2]) + (road.y-point.y)*sin(p[2])
                if abs(dot) > .85 * point.distance(road):
                    lamp = 1 if dot > 0 else -1
            groups[cell(p[0], -p[1])].append((*p, *other, lamp))

    for i, road in enumerate(roads):
        tags = road["tags"]
        if width[i] < 2.25 or tags.get("bridge", "no") != "no" or tags.get("junction") == "roundabout":
            continue
        # Keep coverage sparse on small side streets.
        if tags["highway"] in {"residential", "unclassified"} and i % 3:
            continue
        line = lines[i]
        if line.length < 23:
            continue
        for side in ([1, -1] if width[i] >= 5.5 else [1]):
            # Light one side on ordinary streets and both sides of broad avenues.
            lit = (side == 1 or width[i] >= 7.) and tags.get("lit") != "no"
            for edge in geo.get_parts(line.offset_curve(side * (width[i] + .26), quad_segs=3)):
                run = []
                for distance in np.arange(6 if side == 1 else 12, edge.length-4, 22.):
                    point = edge.interpolate(distance)
                    if not clear(point):
                        continue
                    if run:
                        span = LineString([run[-1], point])
                        if not 12 < span.length < 37 or walls.query(span, predicate="dwithin", distance=.57).size:
                            write(run, line, lit)
                            run = []
                    run.append(point)
                write(run, line, lit)
    return groups


def fronts(city, layers, roads, lines, walls, paths, poles):
    # Find a real outward-facing wall, avoiding the hand-dressed core and
    # historic sites. Coordinates in the processed exterior rings run CCW.
    seen = {b["id"] for site in [city, *city["valley"].values()] for b in site["buildings"]}
    seen.update(b["id"] for b in city["district_details"])
    edges = []
    for layer in layers:
        for wall in layer["buildings"]:
            if wall["id"] in seen or wall["class"] != "rcc_modern" or wall["height_m"] < 3.2:
                continue
            seen.add(wall["id"])
            seed = int(wall["id"].split("/")[1].split("#")[0])
            ring = wall["outer"]
            for a, b in zip(ring, ring[1:]):
                dx, dy = b[0]-a[0], b[1]-a[1]
                if 3.55**2 < dx*dx+dy*dy < 26**2:
                    edges.append(((a[0]+b[0])*.5, (a[1]+b[1])*.5, dx, dy, seed))
    # Query all midpoints together before doing the more expensive sight
    # and clearance checks. Wide roads get denser rows of small shops.
    data = np.asarray(edges)
    mid = geo.points(data[:, :2])
    road = STRtree(lines)
    ids = road.nearest(mid)
    nearest = road.geometries[ids]
    foot = geo.line_interpolate_point(nearest, geo.line_locate_point(nearest, mid))
    delta = geo.get_coordinates(foot) - data[:, :2]
    distance = np.linalg.norm(delta, axis=1)
    lengths = np.linalg.norm(data[:, 2:4], axis=1)
    alignment = np.sum(delta * data[:, [3, 2]] * [1, -1], axis=1)
    width = np.array([r["width_m"] for r in roads])[ids]
    density = np.where(width >= 8., 8, np.where(width >= 5., 4, 1))
    keep = ((data[:, 4] % 10 < density) & (alignment > .83 * lengths * distance)
            & (distance > width*.5 + 1.95) & (distance < width*.5 + 16.))
    fixed = STRtree(geo.points([*np.asarray(city["trees"])[:, :2], *np.vstack(city["poles"]),
                                *((x, -z) for rows in poles.values() for x,z,*_ in rows)]))
    groups = defaultdict(list)
    chosen = set()
    for i in np.flatnonzero(keep)[np.argsort(distance[keep], kind="stable")]:
        x, y, dx, dy, seed = data[i]
        if seed in chosen or roads[ids[i]]["tags"].get("bridge", "no") != "no":
            continue
        at = data[i, :2]
        along = np.array([dx, dy]) / lengths[i]
        out = np.array([along[1], -along[0]])
        sight = LineString([at + out*.05, at + delta[i]])
        if walls.query(sight, predicate="intersects").size:
            continue
        scale = min(1.28, (lengths[i]-.26)/3.4)
        corners = [at + along*s*scale + out*t for s,t in
                   [(-1.7,.04), (1.7,.04), (1.7,.66), (-1.7,.66)]]
        space = Polygon(corners)
        if (walls.query(space, predicate="intersects").size
                or paths.query(space, predicate="dwithin", distance=.69).size
                or fixed.query(space, predicate="dwithin", distance=.47).size):
            continue
        chosen.add(seed)
        style = zlib.crc32(str(int(seed)).encode())
        groups[cell(x,y)].append((x, -y, atan2(dy,dx), scale, style % 3, (style // 3) % 3))
    return groups


def attached_fronts(groups):
    """Drop displays whose supporting wall was cut back or omitted."""
    boundaries = []
    for name in ("city", "lalitpur", "north"):
        for row in json.loads((ROOT / f"build/playable_{name}.json").read_text()):
            boundaries.append(LineString(row["outer"]))
    index = STRtree(boundaries)
    attached = defaultdict(list)
    for key, rows in groups.items():
        for row in rows:
            x, z, angle, scale = row[:4]
            span = np.array([cos(angle), sin(angle)]) * (1.7 * scale)
            middle = np.array([x, -z])
            wall = LineString([middle - span, middle + span])
            for i in index.query(wall, predicate="dwithin", distance=.02):
                if index.geometries[i].buffer(.02).covers(wall):
                    attached[key].append(row)
                    break
    return attached


def verges(city, layers, roads, lines, walls, paths, poles, shops):
    # Place the long axis parallel to the street beyond the raised footpath.
    # Keep gaps around entrances, side streets, trees and public transport.
    reserved = [*np.asarray(city["trees"])[:, :2], *np.vstack(city["poles"])]
    reserved.extend((x, -z) for rows in poles.values() for x, z, *_ in rows)
    reserved.extend((s["point"][0], -s["point"][1]) for s in read("transit_stops"))
    reserved.extend((a["point"][0], -a["point"][1]) for j in read("junctions") for a in j["arms"])
    fixtures = STRtree(geo.points(reserved))
    doors = STRtree(geo.points([(x, -z) for rows in shops.values() for x, z, *_ in rows]))
    others = [r for layer in layers for r in layer["roads"] if "tunnel" not in r["tags"]]
    clear = STRtree(geo.buffer([LineString(r["line"]) for r in others],
                               [r["width_m"]*.5 + .58 for r in others]))
    groups = defaultdict(list)
    nearby = defaultdict(list)
    for road, line in zip(roads, lines):
        width = road["width_m"]
        if width < 5. or line.length < 17 or road["tags"].get("bridge", "no") != "no":
            continue
        seed = zlib.crc32(road["id"].encode())
        for side in [-1, 1]:
            spacing = 17. if width >= 8. else 34.
            for i, station in enumerate(np.arange(6.+(seed+side*4)%12, line.length-4., spacing)):
                spot = line.interpolate(station)
                vector = geo.get_coordinates(line.interpolate([station-1.,station+1.]))
                direction = vector[1] - vector[0]
                if np.linalg.norm(direction) < 1.5:
                    continue
                along = direction / np.linalg.norm(direction) * side
                outward = np.array([-along[1], along[0]])
                p = np.array([spot.x, spot.y]) + outward * (width*.5 + 2.53)
                area = LineString([p-along*1.18, p+along*1.18])
                if any(tree.query(area, predicate="dwithin", distance=d).size for tree,d in
                       [(clear,.5), (paths,1.12), (walls,.62), (fixtures,1.23), (doors,2.7)]):
                    continue
                key = floor(p[0]/7), floor(p[1]/7)
                if any(np.linalg.norm(p-q) < 7. for a in range(key[0]-1,key[0]+2)
                       for b in range(key[1]-1,key[1]+2) for q in nearby.get((a,b), ())):
                    continue
                nearby[key].append(p)
                choice = (seed + i*7 + side) % 5
                # Keep benches and built planters close to settlements.
                if not walls.query(area, predicate="dwithin", distance=17.).size:
                    choice = 0
                kind = (0, 1, 0, 2, 1)[choice]
                groups[cell(*p)].append((p[0], -p[1], atan2(along[1], along[0]), kind,
                                         .8+.2*((seed+i)%7)/6., (seed+i)%2))
    return groups


def build():
    city = read("city")
    layers = [json.loads((ROOT / f"data/processed/{name}.json").read_text())
              for name in ("extension", "bhaktapur", "lalitpur", "north")]
    roads = list(streets(layers))
    lines = [LineString(r["line"]) for r in roads]
    walls = occupied(city, layers)
    paths = walkways()
    poles = utilities(city, roads, lines, walls, paths)
    save("utilities", poles)
    shops = attached_fronts(fronts(city, layers, roads, lines, walls, paths, poles))
    save("fronts", shops)
    save("verges", verges(city, layers, roads, lines, walls, paths, poles, shops))


if __name__ == "__main__":
    build()
