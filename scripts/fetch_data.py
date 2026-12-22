"""Fetch the April 2015 Kathmandu Valley roads, buildings and GLO-30 elevation tile."""

import argparse
import gzip
import time
from collections import Counter

from shapely import Polygon, box

if __package__:
    from . import city_data, osm
else:
    import city_data
    import osm

BBOX = (85.20, 27.58, 85.50, 27.82)
# Share dense central tiles with the historical district importer.
TILES = city_data.TILES[:5] + (
    (85.2, 27.58, 85.35, 27.66),
    (85.35, 27.58, 85.425, 27.66),
    (85.424, 27.58, 85.5, 27.66),
    (85.2, 27.75, 85.35, 27.82),
    (85.35, 27.75, 85.5, 27.82),
    (85.2, 27.66, 85.265, 27.75),
    (85.38, 27.66, 85.5, 27.75),
    (85.265, 27.66, 85.285, 27.69),
    (85.285, 27.66, 85.305, 27.69),
    (85.305, 27.66, 85.345, 27.69),
    (85.345, 27.66, 85.36, 27.69),
    (85.36, 27.66, 85.38, 27.69),
    (85.265, 27.725, 85.305, 27.75),
    (85.305, 27.743, 85.345, 27.75),
    (85.345, 27.725, 85.38, 27.75),
)
OUTPUT = osm.ROOT / f"data/raw/valley/{osm.DATE[:10]}.json"
ARCHIVE = osm.OUTPUT.with_name(f"valley-{osm.DATE[:10]}.json.gz")


def download(offline=False):
    available = []
    missing = []
    for bounds in TILES:
        path = city_data.tile_path(*bounds)
        if path.exists():
            available.append(bounds)
            continue
        if offline:
            missing.append(bounds)
            continue
        print(f"Requesting Overpass {bounds}", flush=True)
        time.sleep(2)
        try:
            osm.read(path, city_data.query(*bounds), city_data.ENDPOINTS)
            available.append(bounds)
        except RuntimeError as error:
            print(f"Unavailable {bounds}: {error}")
            missing.append(bounds)
    if not available:
        raise RuntimeError("No verified Overpass data for the valley")
    data = city_data.read(available)
    print(f"Verified {len(available)} of {len(TILES)} Overpass tiles. Missing {missing}", flush=True)
    return data, missing


def project(data, missing):
    border = box(*BBOX).segmentize(0.01).exterior.coords
    boundary = Polygon([osm.local({"lon": lon, "lat": lat}) for lon, lat in border])
    model = city_data.project(data, boundary, detailed=True, include_core=True)
    return {
        "date": osm.DATE,
        "attribution": "© OpenStreetMap contributors, ODbL 1.0, https://www.openstreetmap.org/copyright",
        "bbox_wgs84": BBOX,
        "missing_tiles_wgs84": missing,
        "crs": osm.CFG["crs_work"],
        "origin_utm": [osm.X0, osm.Y0],
        "buildings": model["buildings"],
        "roads": model["roads"],
    }


if __name__ == "__main__":
    import rasterio
    import terrain

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--offline", action="store_true", help="Use only cached source tiles")
    args = parser.parse_args()
    if args.offline and not terrain.DEM.exists():
        raise SystemExit("Missing Copernicus DEM in offline mode")
    terrain.fetch()
    with rasterio.open(terrain.DEM) as src:
        if src.crs != osm.CFG["crs_source"] or not box(*src.bounds).covers(box(*BBOX)):
            raise ValueError("The Copernicus DEM does not cover the requested valley extent")
        print(f"Verified Copernicus GLO-30 {terrain.DEM.name} for {BBOX}")
    data, missing = download(args.offline)
    result = project(data, missing)
    del data
    output = OUTPUT.with_suffix(".partial.json") if missing else OUTPUT
    osm.save(output, result)
    heights = Counter(b["height_source"] for b in result["buildings"])
    print(
        f"Cached {len(result['roads']):,} road segments and {len(result['buildings']):,} buildings in {output}"
    )
    print(
        f"{heights['height_tag']:,} OSM heights, {heights['levels_tag']:,} floor counts, "
        f"{heights['override']:,} height override, {heights['profile_estimate']:,} special profiles, "
        f"{heights['fallback']:,} seeded estimates"
    )
    if missing:
        raise SystemExit("Partial extract only. Run again online to retry the missing areas.")
    # Only publish a complete projection. Keep the raw Overpass responses local.
    ARCHIVE.parent.mkdir(parents=True, exist_ok=True)
    temp = ARCHIVE.with_suffix(".tmp")
    temp.write_bytes(gzip.compress(output.read_bytes(), compresslevel=6, mtime=0))
    temp.replace(ARCHIVE)
    print(f"Saved {ARCHIVE}")
