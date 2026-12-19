# Kathmandu districts, 1 April 2015

[extension.json](../data/processed/extension.json) adds **65,196 building footprints** to the [4,216 detailed core records](osm.md). Together they cover the [60.476 km² combined boundary](boundary.md). The other layers span the full area, including the core. Coordinates are local east and north offsets in metres from 85.3066° E, 27.7039° N in UTM zone 45N.

| Layer | Records | Interpretation |
|---|---:|---|
| Buildings | 65,196 | 65,194 distinct source IDs. The model retains 98 courtyard holes. |
| Roads | 6,733 | 1,032.29 km of mapped roads, paths and steps. Only 30 widths come from tags. |
| Rivers | 35 | 24 source ways split at the boundary. The terrain omits two covered sections, a tunnel and a culvert. |
| Areas | 2,577 | Clipped land use, parks, ponds, riverbanks and other mapped surfaces. |
| Places | 205 | Named place nodes. Different nodes can share a name. |

The extractor joins multipolygon rings, repairs invalid closed ways and excludes building IDs already present in the core. It keeps whole footprints of at least 6 m² whose representative point falls inside the boundary. A suffix such as `#1` identifies another part of a source feature. IDs are unique within each layer.

Of the 65,196 footprints, 62 use tagged heights, 17 use the tops of mapped building parts, 10,293 use floor counts and 54,824 use estimates. The streamed mesh leaves at least 1 m above the highest ground vertex. Missing widths use road class or channel estimates of 28 m for the Bagmati, 20 m for the Bishnumati, 10 m for other rivers, 4 m for streams and 3 m for canals. Mapping gaps can leave developed areas empty.

## Rendering and walking

The [detailed visits](valley.md) replace 766 district footprints at Patan, Boudhanath and Swayambhunath. Another 28 structures use mapped parts or roof shapes. The database keeps both IDs for each of 31 pairs of identical outlines. The app draws and collides with only one building per pair, preferring a mapped floor count over a default. The remaining 64,371 distinct district footprints occupy 501 tiles. The tiles group footprints by the first vertex on a 360 m grid. Each compressed mesh contains wall and roof triangles. The app loads tiles within 2.3 km of the camera and releases them beyond 2.5 km. The detailed core and valley buildings also stop drawing at 2.5 km. The terrain continues to the horizon. The app adds district collision surfaces within 180 m and removes them beyond 360 m. The [13 district walks](../godot/map/districts.json) store east and **south** offsets for the Godot camera.

The ground mask follows mapped roads, bridges, parks and water features. Estimated cuts of up to 2.6 m follow open channels including the Bagmati, Bishnumati, Dhobi Khola and Tukucha. Mapped riverbanks constrain the water and walking masks. Elsewhere the masks use estimated channel widths. The line direction guides the water animation. Monsoon mode widens the visible channel. Kamal Pokhari and Nag Pokhari use levelled terrain. Roadside and park trees are illustrative.

## Buildings above mapped platforms

A 0.1 m height can describe the base of a temple. The model uses 23 separate wall and roof parts on five buildings near the Bagmati, including [Pashupatinath Temple](https://www.openstreetmap.org/way/263452419/history). The [lower roof](https://www.openstreetmap.org/way/263452424/history) reaches 17 m, the [upper roof](https://www.openstreetmap.org/way/263452426/history) 22 m and the [pinnacle](https://www.openstreetmap.org/way/263452423/history) 22.5 m in the dated map. Another 69 parts describe 14 structures in the detailed heritage areas. Twelve of those structures also appear in the district extract. Each is rendered once.

The district model also restores 21 pyramidal roofs around Pashupatinath and two domes at [Charumati Bihar](https://www.openstreetmap.org/way/112144558/history) and the [Northern Ashok Stupa](https://www.openstreetmap.org/way/185748284/history). Seventeen pyramidal structures have tagged heights of 8 m. The other four use the same proportions scaled to their smaller footprints. The domes use estimated heights. The map specifies the roof types but leaves the proportions uncertain.

The processed records retain the source way IDs, projected outlines and estimated vertical profiles. The profiles store height above the local base and a scale about the footprint centre. Roof taper, eaves, finishes and the supports between levels are illustrative. A small crossing on the west eave of way 256799894 was removed. These Grade D structures have no separate damage models.

## Rebuild

Run from the project root after generating `osm.json` and `boundary.json`, before running `scripts/valley.py` and `scripts/terrain.py`.

```sh
.venv/bin/python scripts/city_data.py
.venv/bin/python -m unittest tests.test_city_data -v
```

[VK Maps Overpass](https://maps.vk.com/osm/tools/overpass/) supplied 13 queries, [Overpass API](https://overpass-api.de/) supplied three and [Private.coffee](https://overpass.private.coffee/) supplied one, all dated **2015-04-01 00:00 UTC**. The extractor checks timestamps and rejects conflicting records across queries. Ways without a node in the 17 rectangles can be missed. Keep the raw cache in `data/raw/city/` local. The offline tests compare a full rebuild when all 17 responses are present.

Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright). The derived database is available under the [Open Database License 1.0](https://opendatacommons.org/licenses/odbl/1-0/).
