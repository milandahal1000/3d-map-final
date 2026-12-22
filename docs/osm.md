# Kathmandu old city street map, 1 April 2015

Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright). The derived database in [osm.json](../data/processed/osm.json) is available under the [Open Database License 1.0](https://opendatacommons.org/licenses/odbl/1-0/).

This file covers the detailed core. See [the district extract](extension.md) for the wider map.

## Rebuild

Run the following commands from the repository root with the project Python environment.

```sh
.venv/bin/python scripts/osm.py
.venv/bin/python -m unittest discover -s tests -p test_osm.py -v
```

The first run requests the historical state at **2015-04-01 00:00 UTC**. [Overpass](https://overpass-api.de/api/interpreter) supplied the original snapshot. [VK Maps Overpass](https://maps.vk.com/osm/tools/overpass/) is the alternative endpoint. The script checks the dated query, duplicate identifiers and edit timestamps. It caches the response in `data/raw/osm-2015-04-01-85.303-27.698-85.319-27.715.json` without contributor names or user IDs. Keep the raw cache local. Only selected tags appear in the published database.

## Coordinates and coverage

The area spans 85.303–85.319° E and 27.698–27.715° N, approximately **2.97 km²**. The [configuration](../scripts/config.yaml) fixes the origin at 85.3066° E, 27.7039° N, equivalent to 333033.842 m E and 3065549.868 m N in UTM zone 45N (EPSG:32645). Coordinates are already local **[east, north] metres**. The millimetre rounding is for consistent computation. Survey precision varies.

| Layer | Records | Interpretation |
|---|---:|---|
| Buildings | 4,216 | Closed counterclockwise outlines with clockwise courtyard holes. The eleven building relations replace their outer ways. |
| Roads | 484 | 479 centreline ways, split where they leave and re-enter the area. A suffix such as `#1` identifies a second segment. Seven ways provide widths, the others use road type estimates. |
| Areas | 194 | Clipped plazas, parks, sites, courtyards and water. Four water polygons include the full extent of Rani Pokhari and Ikha Pokhari. Only a sliver of the riverbank falls inside the western edge. |
| Points | 323 | Selected historical nodes including named places and monuments. Some describe structures also recorded as outlines. |

The query selects ways with a node inside the boundary. Long lines and enclosing polygons without an interior vertex can be missing. The snapshot predates much of the earthquake response mapping. A gap in the map does not establish that a site was vacant.

## Reconstruction assumptions

- Retain the 93 buildings crossing the boundary in full. Drop 17 footprints under 6 m² and the open line for Durbar High School (`way/300634293`). The closed building `way/300634292` remains. No retained footprint is less than 0.5 m across its minimum rotated rectangle.
- Snap neighbouring outlines within 0.3 m where the result stays valid and does not increase overlap with the target. Eighteen pairs still overlap, including the Dharahara tower and its plinth. Different OSM IDs can represent parts of the same structure.
- Use eight tagged heights and 179 estimates from levels. The Maju Temple outline reports 0.1 m, so use its highest mapped roof part, [way 248256020](https://www.openstreetmap.org/way/248256020/history), at 21.5 m. Of the remaining 4,028 footprints, 184 use class profiles, including 161 single-storey sheds and kiosks. The other 3,844 use estimates seeded by OSM ID, with three to five floors for traditional houses and up to seven for concrete buildings. Class labels and floor heights are estimates based on tags, size and a 225 m neighbourhood around the origin. Small unnamed houses within 50 m of the estimated route through Indra Chowk, Asan and Thahity also use traditional façades where the material tags allow.
- Outer edge indices start at zero. Shared boundaries identify party walls. An outward ray of up to 6 m from an edge midpoint estimates whether it faces a road. These flags guide façade placement only.
- The building layer records damage as unknown. A separate historical source is required to infer an earthquake outcome.

## Old city locations

The street entries use the dated Ason, Indra Chowk and Thamel place nodes (31019262, 1803523644 and 724167289). Indra Chowk follows the market junction, despite a separate building of the same name near Sundhara. The Thamel walk starts on Tridevi Sadak near the mapped rickshaw stand. Ratna Park uses way 28523872 and the two parts of Tundikhel use ways 81148059 and 184884797. The walking simulation permits exploration even where public access was restricted.

Rani Pokhari follows way 21565774. The bridge runs along way 169116990 to the island temple at way 112448570. Sundhara is centred on way 70954208. The app uses the same local metre origin and April snapshot as the first release.
