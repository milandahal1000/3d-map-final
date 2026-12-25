# Lalitpur District

Press **M → Lalitpur District**. The north-up relief map runs from the Bagmati at Patan to the southern hills. Click a point inside the outline, pick a southern shortcut or type a place name. A gold marker previews the search result. Press **G** after flying to look for walkable ground within 57 m. If the slope, buildings or water prevent a landing, the map opens again.

The left column offers Patan Durbar Square and twelve walks. Try **Lubhu** for the eastern valley, **Khokana** for the western streets, **Dalchoki** for a ridge walk, or **Gotikhel** for a hill road. Search for **Gimdi** or **Chirdada** to explore terrain beyond the last streets in the historical data.

[![The district map with twelve walks and a place finder](map-lalitpur.png)](../godot/map/lalitpur_plan.png)

| [Northern streets](../screenshots/lalitpur-streets.png) | [Dalchoki ridge](../screenshots/dalchoki.png) |
|---|---|
| ![Buildings and traffic in northern Lalitpur](../screenshots/lalitpur-streets.png) | ![Trees and roads around Dalchoki](../screenshots/dalchoki.png) |

## Coverage and limitations

The district follows [OpenStreetMap relation 4583253, version 13](https://www.openstreetmap.org/relation/4583253/history/13) as of 1 April 2015 at 00:00 UTC. It covers 394.43 km² in the project's UTM 45N coordinates. The previous map already covered 8.86 km², including Patan Durbar Square. The new layer adds 385.58 km² after clipping along that existing boundary.

Seven dated Overpass extracts supply 13,766 additional building footprints, 1,539 road sections and 74 waterway sections. The finder includes 444 named place records across both layers. Some places occur more than once in the source. Spellings follow the source, including older transliterations.

The terrain extends throughout the district, including rural areas where the 2015 map recorded few buildings and no streets. Missing features remain gaps. The coverage boundary predates the current local government system. The map does not draw modern municipality boundaries.

The terrain uses the project's [Copernicus GLO-30 elevation source](https://copernicus-dem-30m.s3.amazonaws.com/Copernicus_DSM_COG_10_N27_00_E085_00_DEM/Copernicus_DSM_COG_10_N27_00_E085_00_DEM.tif), resampled at 20 m across the new playable area. The original city heights are preserved. Terrain, vegetation colours, building heights without tags, bridge arches, traffic controls and road widths without tags are approximations. A road in steep terrain follows the elevation grid. Individual cuttings and embankments are not surveyed.

## Rebuilding

The checked-in game assets work offline. Follow the [build order in the README](../README.md) to regenerate them. Run `scripts/lalitpur.py --extract` to refresh the boundary and map data, then `scripts/lalitpur.py` after the existing city terrain bake. The street graph, signals, bridge decks, markings and pedestrian routes use all three areas.

The district shader uses a coarse ground atlas for distant roads, vegetation and waterways. It loads one detailed 1 m road mask at a time with a 128 m margin. Building tiles and terrain collisions load around the player. Both city and district surfaces use the same triangular interpolation as the height queries.

Tree positions are illustrative. The generator gives mapped woodland denser cover and uses seeded clusters elsewhere, leaving space around mapped roads, waterways and buildings. An 8 m planting grid drives 128 m tiles of trees near the camera.

Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), available under the ODbL. The processed boundary and layers are in `data/processed/lalitpur_boundary.json` and `data/processed/lalitpur.json`.
