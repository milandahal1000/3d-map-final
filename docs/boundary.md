# Kathmandu and Ring Road coverage

The continuous map covers **60.476 km²**. It includes the entire Kathmandu municipal polygon and the entire area enclosed by Ring Road on OpenStreetMap at 00:00 UTC on 1 April 2015. The older map covered their intersection. Patan lies inside the road loop and outside Kathmandu municipality. Boudha lies inside the municipality and beyond the loop. Both are now connected to the city. The [Bhaktapur visit](valley.md) remains separate.

| Feature in [boundary.json](../data/processed/boundary.json) | Source and interpretation | Area |
|---|---|---:|
| `ring` | [Kathmandu Ring Road, relation 4659866 v3](https://www.openstreetmap.org/relation/4659866/history/3). The 68 H16 ways form the main circuit and a small traffic circle. Joining the two enclosed polygons gives a 27.384 km outer perimeter. | 42.839 km² |
| `kmc` | [Kathmandu, relation 4583125 v4](https://www.openstreetmap.org/relation/4583125/history/4). Four outer ways form the level 8 administrative boundary. | 51.620 km² |
| `phase3` | Intersection of these two polygons. About 20.69 km of the perimeter follows the road and 5.66 km follows the administrative boundary. | 33.983 km² |
| `coverage` | Union of Kathmandu and the Ring Road interior, counting shared land once. | 60.476 km² |

[JICA’s 2011–12 road inventory, §2.3.1](https://openjicareport.jica.go.jp/pdf/12082459_06.pdf#page=3) identifies the Ring Road as H16. The [government’s earlier city profile, table 1](https://www.cen.org.np/public/uploads/doc/32-kathmandu-60bc337f475a1.pdf#page=3) lists 49.45 km² for the full municipality. The difference from the OSM polygon is unresolved. The model follows the dated OSM geometry throughout. Its outline is approximate and unsuitable for determining jurisdiction.

## How the areas add up

The [old city](osm.md) and the detailed streets at Patan, Swayambhunath and Boudhanath are inside the connected boundary. Bhaktapur adds a separate 4 × 2.6 km area east of the city. The combined area is **70.876 km²**. This excludes the terrain between the city and Bhaktapur.

| Area | Distinct building footprints |
|---|---:|
| Old city | 4,216 |
| Patan, Swayambhunath and Boudhanath | 766 |
| Remaining districts | 64,399 |
| **Connected city** | **69,381** |
| Bhaktapur, including Durbar Square | 2,770 |
| **All mapped areas** | **72,151** |

The [district extract](extension.md) contains 65,196 records. The three connected [heritage visits](valley.md) replace 766 of those records in the scene. The renderer also removes 31 duplicate outlines. Missing footprints in the April 2015 source remain gaps in the model.

## Rebuild

Run `.venv/bin/python scripts/boundary.py` from the repository root before extracting the surrounding districts. Run `.venv/bin/python -m unittest tests.test_boundary -v` to verify the result.

[VK Maps Overpass](https://maps.vk.com/osm/tools/overpass/) supplied the two dated relations and their member geometry. The script also supports [Overpass API](https://overpass-api.de/). The local cache is `data/raw/boundary-2015-04-01.json`. The generator checks the requested snapshot, timestamps, relation versions and completeness of the closed linework.

The file uses the GeoJSON FeatureCollection structure with **local east and north offsets in metres**. Recover UTM zone 45N coordinates (EPSG:32645) by adding the projected origin of 85.3066° E, 27.7039° N. Using unmodified coordinates as longitude and latitude would misplace the polygons. The millimetre grid stabilizes clipping calculations.

Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright). The derived boundary database is available under the [Open Database License 1.0](https://opendatacommons.org/licenses/odbl/1-0/).
