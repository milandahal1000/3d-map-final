# Kathmandu City

An offline Godot 4.8 exploration game. Walk up to a marked bicycle, motorcycle or car in New Baneshwor, press **E** and head west towards Maitighar. Use **C** to switch between the cockpit and the follow camera.

[Opening view](screenshots/opening.png) · [Street view](screenshots/walk.png) · [All six cameras and performance results](docs/verification.md)

### City map

The map covers 49.55 km² inside Kathmandu Metropolitan City, following the municipal polygon in OSM relation 12394677. The 3,853 streaming cells include terrain around the city limits. Visit Swayambhunath, Boudhanath, Dharahara and Kasthamandap to see individual landmark models. The surrounding streets use procedural buildings.

| City data | Count |
|---|---:|
| Building footprints in the game | 147,731 |
| Parking areas | 109 |
| Pedestrian path segments | 29,997 |
| Elevated pedestrian crossings | 45 |
| Searchable destinations | 196 |

The game opens over Swayambhunath. Intel graphics default to the Low preset with a baked ground shadow map. Press Enter to skip to the starting vehicles. Open **Esc → Graphics** to try longer viewing distances, detailed shops and real-time shadows on Auto or High.

### Play a desktop build

Extract the ZIP, keep the executable alongside its PCK file, and open `KathmanduCity.x86_64` on Linux or `KathmanduCity.exe` on Windows. The builds are unsigned. On Linux, use `chmod +x KathmanduCity.x86_64` if the archive tool dropped the executable bit.

### Play from source

Open `godot/project.godot` in Godot 4.8 and press F6 on the City scene or F5 to launch the game. From a terminal at the project root, run the following commands with the Godot 4.8 executable.

```sh
godot --headless --path godot --import
godot --path godot
```

### Controls

| Action | Input |
|---|---|
| Walk, pedal, accelerate or reverse | W A S D |
| Run on foot | Shift |
| Jump or brake | Space |
| Enter, exit at rest, pick up a fallen bike or talk | E |
| Steal a stopped or slow vehicle while on foot | F |
| First-person or third-person | C |
| Look around and change follow distance | Mouse and wheel |
| Horn or bell, headlights, mute | H, L, N |
| Explore map and clear destination | M, X |
| Time, rain, graphics, sound or quit | Esc |
| Fullscreen | F11 |

Open the map to find parking areas, indicated by P. Drag to pan and scroll to zoom. Click to set a destination or search for a place. The arrow points directly towards the marker. Vehicles stay where you leave them during the session. Other drivers keep left and respond to traffic lights. The player has manual control.

Walk up beside the driver of a vehicle in traffic. When the **F** prompt appears, press it to take over. A red light is a good opportunity. You can drive any of the nine traffic models, including the city bus and Safa tempo. Stop and press **E** to get out, then use **E** to get back in.

### Development

[Explore the 100 m evening bazaar](docs/bazaar.md) with six shop types, modular upper floors, tiled roofs and a guided ride. Run `godot --path godot res://bazaar/street.tscn` from a checked-out project. Press **R** to tour the street and **1–4** to inspect the four camera views.

The first playable route runs from New Baneshwor towards Maitighar. The [archived game](https://github.com/milandahal1000/3d-map-final/tree/legacy-kathmandu-2071) retains the historical reconstruction, its original survey data and previous releases.

The checked-in data runs offline. Rebuilding requires a Nepal OSM extract from [Geofabrik](https://download.geofabrik.de/asia/nepal.html) at `data/raw/modern.osm.pbf` and the [N27 E085 elevation tile](https://copernicus-dem-30m.s3.amazonaws.com/Copernicus_DSM_COG_10_N27_00_E085_00_DEM/Copernicus_DSM_COG_10_N27_00_E085_00_DEM.tif) at `data/raw/dem.tif`. Close the game before replacing the generated files.

```sh
python -m pip install -r scripts/requirements.txt
python scripts/extract.py
python scripts/bake.py --output build/pilot
python scripts/bake.py --city
python scripts/details.py
python scripts/riderless.py
python tests/check_map.py
godot --headless --path godot --import
godot --headless --fixed-fps 60 --path godot -s ../tests/play.gd -- --test
godot --path godot --disable-vsync --resolution 1280x720 -s ../tests/ride.gd -- --test --low
```

The data bake uses metres east and south of the UTM 45N projection of 85.3066° E, 27.7039° N. A compact index points to individually compressed 128 m cells with meshes, collision walls, sidewalk paths, traffic edges and street furniture. The central nine load on arrival. Worker threads decompress adjoining cells as you move. The overview and a coarse elevation grid stay in memory.

### Desktop exports

Install the Godot 4.8 Linux and Windows release templates, then run `python scripts/desktop.py` on Linux. Set the `GODOT` environment variable to the absolute engine path if necessary. It writes both verified ZIPs to `build/`. The production map, English voices, vehicle sounds and generated materials are bundled.

### Credits

Map database © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/), Nepal extract dated 26 December 2026. The derived database is distributed in `godot/map` with the extraction and processing code in `scripts`. Building heights, textures, street details, traffic and lighting are illustrative. The game is unsuitable for real-world navigation.

Terrain produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA. All rights reserved.

[Godot Engine notices](docs/Godot-COPYRIGHT.txt) · [Noto fonts license](godot/fonts/OFL.txt) · English pedestrian speech generated using eSpeak NG.
