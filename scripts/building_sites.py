"""Place the playable buildings without editing the dated survey layers.

All geometry here uses metres east/north. Only the game graphs use south-positive Z.
"""
import json
from pathlib import Path

import mapbox_earcut
import numpy as np
import shapely as geo

if __package__:
    from . import osm, region, stream_map
    from .stream_map import MAP, read
else:
    import osm
    import region
    import stream_map
    from stream_map import MAP, read

ROOT = MAP.parents[1]
DATA = ROOT / "data/processed"
BUILD = ROOT / "build"
LAYERS = ("osm", "extension", "bhaktapur", "lalitpur", "north")
ROAD_GAP = .9
PAVEMENT_HALF = .65  # crowd.gd
PAVEMENT_GAP = .55


def source(name):
    return json.loads((DATA / (name + ".json")).read_text())


def centerlines(bridges):
    """Include the detailed square masks, full lane widths and extended stairways."""
    lines, widths = [], []
    for name in (*LAYERS, "valley"):
        data = source(name)
        for layer in (data.values() if name == "valley" else [data]):
            for road in layer["roads"]:
                points = road["line"]
                # Short sections keep both spatial queries and local cuts cheap.
                for i in range(0, len(points) - 1, 6):
                    lines.append(points[i:i+7])
                    widths.append(road["width_m"] * .5 + ROAD_GAP)
    for points, half in bridges:
        lines.append(points)
        widths.append(half + ROAD_GAP)
    streets = geo.linestrings(np.vstack(lines), indices=np.repeat(np.arange(len(lines)), list(map(len, lines))))
    paths = np.fromfile(MAP / "footpaths.bin", "<f4").reshape(-1, 4)
    runs = np.cumsum(paths[:, 2] == 0) - 1
    walks = geo.linestrings(paths[:, :2] * [1, -1], indices=runs)
    radii = np.r_[widths, np.full(len(walks), PAVEMENT_HALF + PAVEMENT_GAP)]
    return np.r_[streets, walks], radii


def corridors(bridges):
    lines, radii = centerlines(bridges)
    # Circumscribe the desired clearance even between vertices on round bends.
    return geo.buffer(lines, radii / np.cos(np.pi / 32), quad_segs=8)


def outlines(rows):
    return np.array([geo.Polygon(b["outer"], b["holes"]) for b in rows])


def detailed(city):
    rows = city["buildings"] + city["district_details"] + [
        row for site in city["valley"].values() for row in site["buildings"]
    ]
    return [row.copy() for row in rows]


def terrain_range(shapes, grid):
    """Exact extremes of the piecewise planar terrain under each footprint.

    Extrema occur at footprint corners, terrain vertices inside the lot, or
    where the lot boundary crosses a grid edge (including cell diagonals).
    """
    east, south, y = grid
    shapes = np.asarray(shapes)
    coords, owner = geo.get_coordinates(shapes, return_index=True)
    p = coords * [1, -1]
    a, b = p[:-1], p[1:]
    # Avoid connecting a courtyard to its exterior or crossing to the next lot.
    rings = geo.get_rings(shapes)
    edges = np.ones(len(p), bool)
    edges[np.cumsum(geo.get_num_coordinates(rings)) - 1] = False
    edge = np.flatnonzero(edges)
    points, ids = [p], [owner]

    def repeat(count):
        selected = np.repeat(np.arange(len(count)), count)
        offset = np.arange(len(selected)) - (np.cumsum(count) - count)[selected]
        return selected, offset

    # Split each wall into segments that remain inside a single grid cell.
    cuts = [edge, edge]
    times = [np.zeros(len(edge)), np.ones(len(edge))]
    for axis, lines in enumerate([east, south]):
        u, v = a[edge, axis], b[edge, axis]
        start = np.searchsorted(lines, np.minimum(u, v), side="right")
        end = np.searchsorted(lines, np.maximum(u, v))
        i, k = repeat(np.maximum(0, end - start))
        cuts.append(edge[i])
        times.append((lines[start[i] + k] - u[i]) / (v[i] - u[i]))
    cuts, times = np.concatenate(cuts), np.concatenate(times)
    order = np.lexsort((times, cuts))
    cuts, times = cuts[order], times[order]
    xy = a[cuts] + (b[cuts] - a[cuts]) * times[:, None]
    points.append(xy)
    ids.append(owner[cuts])
    seg = np.flatnonzero(cuts[:-1] == cuts[1:])
    u, v = xy[seg], xy[seg + 1]
    center = (u + v) * .5
    i = np.searchsorted(east, center[:, 0]) - 1
    j = np.searchsorted(south, center[:, 1]) - 1

    def diagonal(q):
        return ((q[:, 0] - east[i]) / (east[i+1] - east[i])
                + (q[:, 1] - south[j]) / (south[j+1] - south[j]) - 1.)

    d, f = diagonal(u), diagonal(v)
    crossing = d * f < 0
    t = d[crossing] / (d[crossing] - f[crossing])
    points.append(u[crossing] + (v[crossing] - u[crossing]) * t[:, None])
    ids.append(owner[cuts[seg[crossing]]])
    heights = region.elevation(grid, np.vstack(points) * [1, -1])
    low = np.full(len(shapes), np.inf)
    high = -low
    idx = np.concatenate(ids)
    np.minimum.at(low, idx, heights)
    np.maximum.at(high, idx, heights)

    left, bottom, right, top = geo.bounds(shapes).T
    x, z = np.searchsorted(east, left), np.searchsorted(south, -top)
    width = np.searchsorted(east, right) - x
    depth = np.searchsorted(south, -bottom) - z
    idx, k = repeat(width * depth)
    i, j = x[idx] + k % width[idx], z[idx] + k // width[idx]
    inside = geo.contains_xy(shapes[idx], east[i], -south[j])
    np.minimum.at(low, idx[inside], y[j[inside], i[inside]])
    np.maximum.at(high, idx[inside], y[j[inside], i[inside]])
    return low, high


def largest_parts(shapes):
    """Select one component per lot, preserving empty parcels for the audit."""
    pieces, ids = geo.get_parts(shapes, return_index=True)
    order = np.argsort(geo.area(pieces), kind="stable")[::-1]
    lots, first = np.unique(ids[order], return_index=True)
    shapes[lots] = pieces[order[first]]
    return shapes


def cut_lots(shapes, index):
    """Cut only conflicting lots. Batch disjoint operations for the full valley."""
    lot, road = index.query(shapes, predicate="intersects")
    order = np.argsort(lot, kind="stable")
    lot, road = lot[order], road[order]
    result = shapes.copy()
    while lot.size:
        first = np.r_[True, lot[1:] != lot[:-1]]
        ids = lot[first]
        result[ids] = geo.difference(result[ids], index.geometries[road[first]])
        lot, road = lot[~first], road[~first]
    return largest_parts(result)


def districts(city):
    # Match the historical deduplication in terrain.export, including courtyards.
    detailed_ids = {b["id"] for b in city["district_details"]}
    detailed_ids.update(b["id"] for site in city["valley"].values() for b in site["buildings"])
    blocks = {}
    for name in ("extension", "bhaktapur"):
        for b in source(name)["buildings"]:
            if b["id"] in detailed_ids:
                continue
            outline = geo.Polygon(b["outer"], b["holes"]).normalize()
            if outline not in blocks or blocks[outline]["height_source"] in ("fallback", "profile_estimate"):
                blocks[outline] = b
    return {"city": list(blocks.values()), "lalitpur": source("lalitpur")["buildings"],
            "north": source("north")["buildings"]}


def prepare(rows, original, lots, grid, core=False):
    """Keep the largest connected remnant of a lot and reject unusable slivers."""
    changed = geo.area(original) - geo.area(lots) > 1e-8
    indices = np.flatnonzero(changed)
    # Remove sub-centimetre edges and simplify the curves left by rounded kerbs.
    clipped = geo.simplify(lots[indices], .065)
    clipped = largest_parts(geo.set_precision(clipped, .005))
    lots[indices] = geo.orient_polygons(clipped)
    keep = np.ones(len(rows), bool)
    keep[indices] = (geo.area(clipped) >= 4.) & ~geo.is_empty(geo.buffer(clipped, -.65))
    missing = [b["id"] for b, ok in zip(rows, keep) if not ok]
    for i in np.flatnonzero(changed & keep):
        b = rows[i]
        if core:
            remap_edges(b, lots[i])
        b.update(osm.polygon(lots[i]))
        if core:
            rings = [b["outer"], *b["holes"]]
            b["roof_faces"] = mapbox_earcut.triangulate_float64(
                np.vstack([r[:-1] for r in rings]), np.cumsum([len(r)-1 for r in rings], dtype="uint32")
            ).tolist()
            b.pop("tank", None)
            site = region.tank_site(b, b["seed"])
            if site:
                b["tank"] = site
    placed = [b for b, ok in zip(rows, keep) if ok]
    shapes = lots[keep]
    set_ground(placed, shapes, grid)
    print(len(rows), "surveyed,", changed.sum() - len(missing), "trimmed,", len(missing),
          "unusable,", len(placed), "placed", flush=True)
    return placed, missing


def set_ground(placed, shapes, grid):
    for start in range(0, len(placed), 8192):
        low, high = terrain_range(shapes[start:start+8192], grid)
        for b, lo, hi in zip(placed[start:start+8192], low, high):
            b["ground"] = [float(lo), float(hi)]


def remap_edges(row, lot):
    """Match dressed and shared walls after clipping changes the ring indices."""
    old = np.array(row["outer"])
    new = np.array(lot.exterior.coords)
    edges = np.diff(new, axis=0)
    width = np.linalg.norm(edges, axis=1)
    mid = (new[1:] + new[:-1]) * .5
    mapping = {}
    for key in ("street_facing_edges", "party_wall_edges"):
        matched = set()
        for i in row[key]:
            a, b = old[i:i+2]
            along = (b - a) / np.linalg.norm(b - a)
            distance = np.linalg.norm(mid - (a+b)*.5, axis=1)
            # Prefer a substantial parallel section over a tiny surviving corner.
            score = distance + (1. - edges @ along / width) * 5. - np.minimum(width, 4.) * .5
            j = int(np.argmin(score))
            if key == "party_wall_edges" and geo.LineString([a,b]).distance(geo.Point(mid[j])) > .03:
                continue
            matched.add(j)
            mapping[i] = j
        row[key] = sorted(matched)
    row["wall_map"] = {str(k): v for k, v in mapping.items()}


def bake():
    city = read("city")
    grid = stream_map.heights()
    streets = geo.STRtree(corridors(json.loads((BUILD / "bridge_paths.json").read_text())))
    for name, rows in {"core": detailed(city), **districts(city)}.items():
        print(name, flush=True)
        shapes = outlines(rows)
        placed, missing = prepare(rows, shapes, cut_lots(shapes, streets), grid, core=name == "core")
        osm.save(BUILD / f"playable_{name}.json", placed)
        if name == "core":
            city["omitted_details"] = missing
            continue
        data = city if name == "city" else read(name)
        prefix = "" if name == "city" else name + "_"
        data["tiles"] = region.blocks({"buildings": placed}, dict(zip(("east", "south", "y"), grid)),
                                      prefix=prefix)
        data["omitted_buildings"] = missing
        # The archived core outlines remain available for historical comparisons.
        osm.save(MAP / f"{name}.json", data)
    stream_map.catalog()


if __name__ == "__main__":
    bake()
