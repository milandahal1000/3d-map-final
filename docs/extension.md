# Kathmandu districts, 1 April 2015

[extension.json](../data/processed/extension.json) adds **44,911 building footprints** to the [4,216 detailed core records](osm.md). Together they cover the [33.983 km² Phase 3 boundary](boundary.md). The other layers span the full area, including the core. Coordinates are local east and north offsets in metres from 85.3066° E, 27.7039° N in UTM zone 45N.

| Layer | Records | Interpretation |
|---|---:|---|
| Buildings | 44,911 | 44,909 distinct source IDs. The model retains 50 courtyard holes. |
| Roads | 4,523 | 647.83 km of mapped roads, paths and steps. Only 18 widths come from tags. |
| Rivers | 35 | 20 source ways split at the boundary. The terrain omits two covered sections, a tunnel and a culvert. |
| Areas | 1,615 | Clipped land use, parks, ponds, riverbanks and other mapped surfaces. |
| Places | 114 | Named place nodes. Different nodes can share a name. |

The extractor joins multipolygon rings, repairs invalid closed ways and excludes building IDs already present in the core. It keeps whole footprints of at least 6 m² whose representative point falls inside the boundary. A suffix such as `#1` identifies another part of a source feature. IDs are unique within each layer.

Ten footprints have explicit heights, including five questionable 0.1 m values. The mesh leaves at least 1 m above the highest ground vertex. The other heights use mapped floor counts (8,811) or [class defaults](osm.md) (36,090). Missing widths use road class or channel estimates of 28 m for the Bagmati, 20 m for the Bishnumati, 10 m for other rivers, 4 m for streams and 3 m for canals. Mapping gaps can leave developed areas empty.

## Rendering and walking

Phase 4 replaces 91 Swayambhunath footprints with their [more detailed versions](valley.md). The remaining 44,820 district footprints occupy 285 tiles. The tiles group footprints by the first vertex on a 360 m grid. Each compressed mesh contains wall and roof triangles. The app loads tiles within 2.3 km of the camera and releases them beyond 2.5 km. The detailed core and valley buildings also stop drawing at 2.5 km. The terrain continues to the horizon. The app adds district collision surfaces within 180 m and removes them beyond 360 m. The [eight walking stops](../godot/map/districts.json) store east and **south** offsets for the Godot camera.

The ground mask follows mapped roads, bridges, parks and water features. Estimated cuts of up to 2.6 m follow open channels including the Bagmati, Bishnumati, Dhobi Khola and Tukucha. The line direction guides the water animation. Monsoon mode widens the visible channel. Kamal Pokhari and Nag Pokhari use levelled terrain. Roadside and park trees are illustrative.

## Rebuild

Run from the project root after generating `osm.json` and `boundary.json`, before running `scripts/valley.py` and `scripts/terrain.py`.

```sh
.venv/bin/python scripts/city_data.py
.venv/bin/python -m unittest tests.test_city_data -v
```

[VK Maps Overpass](https://maps.vk.com/osm/tools/overpass/) supplied six queries and [Private.coffee](https://overpass.private.coffee/) supplied one, all dated **2015-04-01 00:00 UTC**. The extractor checks timestamps and rejects conflicting records across queries. Ways without a node in the seven rectangles can be missed. Keep the raw cache in `data/raw/city/` local. The offline tests compare a full rebuild when all seven responses are present.

Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright). The derived database is available under the [Open Database License 1.0](https://opendatacommons.org/licenses/odbl/1-0/).
