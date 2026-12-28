# Exploring a streamed valley

The start screen opens without creating the world. After you choose a starting place, the game loads its shared resources and builds the area around that stop. You can also open `main.tscn` directly in Godot to begin above Durbar Square.

## What follows the player

- The walker or the camera supplies the world position. Movement projects a second loading point up to 240 metres ahead. A map jump opens the landing area synchronously so the player has solid ground on arrival.
- Terrain, core buildings, collision walls, street decorations and district building meshes load in spatial cells. Distant cells leave the scene. The graphics preset sets the detailed terrain radius between 950 and 2,450 metres.
- Each map mask keeps one small overview and at most nine full-resolution pages. Neighbouring pages share an eight-pixel border on both sides. The shader uses the overview until the requested page is available. The six source layers use at most 60 texture layers in total.
- The traffic and footpath graphs retain their original row IDs. A small page cache follows links across cells. Spawn records, markings, signals, trees and bridge decks use local spatial indexes. NPC positions and interactions advance in physics time. The game uploads vehicle poses and animates walking skeletons once per rendered frame.
- Sidewalks use 100 m cells and road markings use 112 m cells. Each keeps a five-by-five window. A jump loads the inner nine cells immediately. During a ride, overlapping cells stay in the scene and workers decompress the newly exposed outer cells. The sidewalk index stores the footpath row, first subdivision and total subdivision count for each strip. Adjacent strips share endpoint positions and texture coordinates.
- Shops, poles, cables and roadside planting use 80 m cells. Low keeps nine cells, Medium and High keep 25, and Ultra keeps 49. The game reads compressed records for those cells and batches repeated models by type. Each span of cable belongs to its starting pole. Moving away releases the tile, including its collision shapes.
- The [modern overlay](modern.md) opens only while Modern is selected. Landmark models load on approach and release when their date changes or they leave the surrounding area.

The game keeps shared materials, a coarse horizon, navigation and place indexes, building and water masks, and some fixed market and utility objects in memory. Opening the map uses a valley overview with street lines for the visible area. These shared resources and nearby collision meshes still take time to initialise.

## Building placement

The source maps retain the surveyed outlines. The playable map reserves the full road width plus 90 cm on each side, and the 1.3 m sidewalk plus 55 cm on each side. The bake includes the extended approaches to the bridges. Rounding corners and simplifying the new wall edges can use part of that margin. The district mesh test checks for at least 75 cm beyond the road and 40 cm beyond the sidewalk.

The hand-built Vatsala temple has steps outside its surveyed footprint. The [painted walk and pedestrian route](../screenshots/vatsala-path.png) bend west together around the steps. The narrow lane in Kathmandu Durbar Square leaves a margin around the Maju Dega and Narayan temple platforms. At Asan and Indra Chowk the shrine bases sit back from the paths.

When a street divides a lot, the largest connected piece supplies the new walls, collision geometry and roof. A trimmed lot needs at least 4 m² and room for a 1.3 m diameter circle. The city, north and Lalitpur catalogs record omitted IDs in `omitted_buildings`, with `omitted_details` for the detailed core. The historical map uses 133,069 footprints. The contemporary layer adds 24,322.

The bake checks terrain vertices within the lot and intersections with the edges and diagonals of terrain cells. The first floor is 6 cm above the highest point. The foundation extends 8 cm below the lowest point to close seams. Both the foundation and the facade use one wall surface. The game streams the finished geometry and does no polygon cutting during a ride.

## Street visibility and geometry

The engine streams wall occluders with the nearby building collisions. The bake takes large vertical triangles from the opaque render mesh. Collision walls can extend above the roofs, so their faces would hide visible scenery. The 371 blocks with eligible walls share the same index format as the other map tiles.

Traffic checks each distant vehicle's bounding sphere against all six camera planes before uploading wheel and body transforms. Nearby vehicles stay available for shadows. Drivers continue to simulate outside the view. The 48 bus stops share one sign batch that updates after 10 metres of travel.

Trees use three levels of detail. At 94 metres, the grove switches from 1,056 to 206 triangles per tree. At 268 metres, two camera-facing quads replace the branches and trunk. Tree positions and colour variations are packed once per grove for all three levels. The grass generator reuses tiles within a seven-by-seven window. Neither grass nor trees use bridge decks as planting surfaces.

Each bridge streams as one indexed mesh. Positions are quantized per span. Walkable surfaces keep the original precision and use a smooth collision plane over the steps. A single trim sheet supplies risers, treads, landing tiles and coping. Its alpha channel contains baked diffuse sky visibility for the stair profile. Sun, weather and power cuts still update at runtime.

Both desktop export presets omit 12 unused source maps and intermediate files. This removes 53,545,096 bytes of source inputs from the export list. Pack size also depends on import compression. Keep these inputs in the project for offline rebuilds.

## Shop interiors and distant terrain

The street loader assigns the shop type to the existing batch for tea, grocery and textile shops. On Medium and higher, the shader uses the viewing angle through each glazed door to show the floor, walls and stock. This effect fades from 13 to 22 metres. Low skips it. Shop windows painted on building facades use the same shader code and fade from 27 to 47 metres. Neither path loads a room or creates indoor collisions.

The ground shader places iron covers in some broad road repairs. It also uses elevation and slope to colour fields, wooded hills and exposed rock. These details use the existing geometry and leave the road network, navigation and terrain elevations unchanged. Buildings and terrain share a layer of haze that thins with elevation. Heavy rain replaces that layer with the environment's distance fog.

Auto resolution ignores one or two frames longer than 120 ms. Three in a row lower the scale by up to two steps, with a floor of 75%. Recovery takes five consecutive 24-frame windows averaging below 20 ms with no frames over the 30 FPS budget.

## Wheels and pedestrian motion

Each vehicle type keeps one MultiMesh. The GLB generator stores the wheel centre in the UV channel of rotating vertices. Body vertices have a zero first coordinate. Each driver accumulates turns from distance travelled divided by tyre circumference. Instance colour alpha carries the fraction of a turn, leaving the custom data channels available for paint and brake lights. The vertex shader rotates the wheel positions and normals about the axle. When changing a tyre size, update both the model generator and `WHEEL_RADIUS` in `godot/traffic.gd`.

Walkers adjust their stride for their scale along the direction of travel. During stance the ankle pivots from heel to toe. For nearby people the view direction of the head also depends on the angle to the player. The clothing shader reads rest coordinates in centimetres and the pattern number from the second UV channel. Checks, stripes and diamonds fade as they become too small to resolve.

## Nearby lighting

The Phase 19 bake selects 12,759 of the existing 44,069 pole positions for lamps. It skips roads marked unlit, checks for nearby buildings or mapped obstacles, and points each bracket towards the centreline. The seventh float in each utility record gives the side of the pole for the arm. Zero leaves the pole bare. The two three-float poses before it still give the cable endpoints.

Each 80 m street tile registers its lamps and shop tubes as it loads. The game removes the light records with the tile. Medium can cast light from four nearby fixtures at once, High from six and Ultra from seven. Shop tubes compete for these slots within 24 m and streetlights within 48 m. The game fades a light as it approaches the distance of the first excluded fixture. Warm reflections use these same positions and fade weights on rainy roads.

Low keeps the visible bulbs and halos but skips these spotlights and reflections. Load shedding switches off all three across the presets. The rider's headlamp and vehicle lights run independently.

The Compatibility renderer uses a separate depth pass to darken nearby surface junctions. It samples eight points per pixel on Medium, twelve on High and sixteen on Ultra. The effect fades from 15 to 36 metres of view depth and switches off on Low. It can only use surfaces visible to the camera.

## Street and sky assets

[Open the notebook in Colab](https://colab.research.google.com/github/milandahal1000/3d-map-final/blob/main/notebooks/Kathmandu_Colab.ipynb) or [read its source](../notebooks/Kathmandu_Colab.ipynb). Choose a GPU runtime and run the cells in order. The notebook checks out the public main branch in a temporary directory. It checks the downloaded Godot executable against the tested 4.8 build and installs the Blender Python module in that directory. It leaves your local checkout and Drive alone.

The tested runtime used a Tesla T4 with Python 3.13, PyTorch 2.14.1, Blender 5.2.6 and Godot 4.8. PyTorch uses the GPU for the material and cloud calculations. Blender exports the street kit and Godot builds and checks the crowd meshes on the CPU. The [ride benchmarks](VERIFICATION.md#motorbike-frame-times) run separately on a desktop or a GPU-backed virtual display.

- The street data stores two slopes, brightness and a fourth channel for rainwater retention or plaster. The shader maps brickwork in metres and masks out the doors and window frames. Keep these textures linear and preserve their alpha channels.
- The sky stores opacity and three lighting directions from a simulated cloud layer. The sun position and weather control the blend. The cloud shapes are fixed.
- The two Asan shrines use illustrative timber brackets, bell rows, carved doors and finials. Small fixtures load with the neighbourhood around the player. The original footprint supplies the collision boundary.
- The crowd uses one skinned mesh with two materials per outfit. The Phase 20 bake has 32 outfits and 228 additional index buffers for distance rendering. Curved surfaces share normals within each garment panel. The player still uses editable geometry, including the separate motorcycle helmet.
- The coarse skyline stays in memory as 35 sectors. Godot can skip drawing the ones outside the camera view. The Rani Pokhari surface switches between 320 × 240, 80 × 60 and 20 × 15 cells by distance.

Download the ZIP before ending the runtime. It contains five generated files under `godot/map` and `godot/models`. To use a new bake, extract it into a matching checkout, keeping the existing import settings, then run `godot --headless --path godot --import`. The notebook does not push changes.

To rebuild just these assets locally, use Python with PyTorch and Pillow, Blender 5.2.6 and the standard Godot 4.8 editor.

```sh
python3 scripts/bake_street_materials.py
python3 scripts/bake_valley_sky.py
.tools/blender --background -t 2 --python-exit-code 1 --python scripts/valley_kit.py
.tools/godot --headless --path godot --script ../scripts/bake_crowd.gd
.tools/godot --headless --path godot --import
python3 -m unittest discover -s tests -p test_material_bakes.py
.tools/godot --headless --path godot --script ../tests/avatar.gd
.tools/godot --headless --path godot --script ../tests/asan.gd
.tools/godot --headless --path godot --script ../tests/terrain.gd
```

## Street reflections

The [Kalimati capture](../godot/map/street_probe.png) supplies a shared approximation of the skyline for windows, the rider’s helmet, vehicles and puddles. Its transparent sky takes the current weather and daylight. The effect fades at higher elevations. The skyline stays fixed and excludes moving objects.

The vehicle lights use a separate batch of camera-facing quads. They follow the lenses on the nine vehicle models and the rider’s bike. The same distance fade as the road contact shadows removes NPC lights between 40 and 60 metres. The batch has room for four lamps per NPC vehicle and two for the rider.

To refresh the capture after changing buildings, run these commands from the repository root on a graphical desktop. Keep the checked-in `street_probe.png.import` settings so Godot reads six horizontal faces in the correct order. The last command compares 18 GPU samples with the source image.

```sh
.tools/godot --path godot --disable-vsync --script ../scripts/bake_street_probe.gd
.tools/godot --headless --path godot --import
.tools/godot --path godot --resolution 320x240 --script ../tests/street_probe.gd
```

## Rebuilding the offline cache

The repository includes the generated files. These commands are for changes to the underlying GIS products or asset generators. Run them from the repository root with the project's Python environment, Blender and Godot 4.8.

```sh
mkdir -p build
.tools/godot --headless --path godot --script ../scripts/bake_blocks.gd -- --paths "$PWD/build/bridge_paths.json"
.venv/bin/python scripts/building_sites.py
.venv/bin/python scripts/stream_map.py
.venv/bin/python scripts/shop_windows.py
.venv/bin/python scripts/street_details.py
.tools/blender --background -t 2 --python-exit-code 1 --python scripts/valley_kit.py
.tools/godot --headless --path godot --import
.tools/godot --headless --path godot --script ../scripts/bake_cover.gd
.tools/godot --headless --path godot --script ../scripts/bake_blocks.gd
.tools/godot --headless --path godot --script ../scripts/bake_occluders.gd
.venv/bin/python -m unittest tests.test_building_sites tests.test_footpaths
.venv/bin/python -m unittest discover -s tests -p test_stream.py
.venv/bin/python -m unittest discover -s tests -p test_street_details.py
.tools/godot --path godot --script ../tests/streetscape.gd
```

Close the game before replacing map tiles. The first two building commands export the actual bridge paths from Godot and prepare `build/playable_*.json` for the shop and mesh generators. Rebuild the [modern layer](modern.md) separately after a terrain change.

Regenerate the bridge trim with `.venv/bin/python scripts/bake_bridge_trim.py`. For the voice and footstep clips, install eSpeak NG with the US English voice (`en-us`) and run `.venv/bin/python scripts/people_sounds.py`. Run `.tools/godot --headless --path godot --import` after either change.

The street detail bake reads the processed building and road layers, the lane and footpath graphs, and the destinations, signals and transit stops. It produced 44,069 pole positions, 13,003 shopfront candidates and 137,682 candidates for planting, benches and bins. These are illustrative placements. At load time the game skips steep shop thresholds, bench sites and planter bases. Soft planting has no collider. Low removes some of this foliage while retaining the same physical obstacles.

The cover baker reads the original map masks from the source tree. It runs before export. Runtime players read the baked files. Each indexed file starts with `KTM1` and a little-endian 32-bit directory offset. Each directory row contains two coordinates, payload offset, compressed byte count and uncompressed byte count. The fixed-width signal stop table is a separate array.
