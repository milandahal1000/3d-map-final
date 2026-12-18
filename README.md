# Kathmandu 2071

Explore Kathmandu at full scale on **1 April 2015**. Walk from Durbar Square to Asan, cross the bridge to Rani Pokhari or fly to the stupas at Swayambhunath and Boudhanath. The map covers 33.98 km² of the city and includes four heritage visits across the valley. There are now **18 landmarks, 13 street walks and 49,907 building footprints**. The app runs offline. Selecting a source link opens a browser.

![Clockwise from top left, Krishna Mandir in Patan, Vatsala Durga in Bhaktapur, Boudhanath and Swayambhunath](docs/valley.jpg)

[View Kamal Pokhari](docs/districts.png) · [Rani Pokhari and its west bridge](docs/old-core.png) · [Compare Durbar Square before and after the earthquakes](docs/comparison.png)

## Start the app

Extract the entire ZIP. Keep the executable beside Kathmandu2071.pck. Open **Kathmandu2071.exe** on Windows x64 or **Kathmandu2071.x86_64** on Linux x64. On Linux, use `chmod +x Kathmandu2071.x86_64` if your archive manager removed the executable bit. The Windows executable is unsigned.

From the project root on this laptop, run `./build/linux/Kathmandu2071.x86_64`. For the guided visit press **T**. For a quick comparison press **C** and drag the divider. Start a walk at Kasthamandap with **Home**, then **G**.

| Action | Controls |
|---|---|
| Fly / walk / orbit / tour | F / G / O / T |
| Move / move faster | WASD / hold Shift |
| Look around | Drag with either mouse button or use arrow keys |
| Fly down / up / change speed | Q / E / mouse wheel |
| Orbit around a site / zoom | Drag or A and D / wheel or W and S |
| Choose a site | Click a model or label, open the map with M, or use [ and ] |
| Stop details and sources | I |
| Switch dates / compare side by side | B / C, then drag or use the arrow keys |
| Hide interface / fullscreen | H / F11 |
| Close a panel / return to the square | Esc / Home |

Press **M** for the map. Choose a landmark on the left to orbit it, or a walk on the right to start at street level in Ratna Park, Tundikhel, Indra Chowk, Asan or Thamel. The blue dot marks the camera. Use **G** at Rani Pokhari to stand on the bridge or at Sundhara to look down into the stepped courtyard. The 31-stop tour starts at the selected destination and ends at Boudhanath.

On the old city map, choose **Explore inside Ring Road**. Click land inside the outline for an aerial view, or select one of eight street walks in Chamati, Chabahil, Sinamangal, Kalimati, Swayambhu, Maharajgunj, Kamal Pokhari and New Baneshwor. Use **O** for an orbit. Choose **Old city and landmarks** on the city map to return to the detailed plan.

Choose **Valley heritage** on either map. Select Patan Durbar Square, Bhaktapur Durbar Square, Swayambhunath Stupa or Boudhanath Stupa. Press **G** for a street view, **C** to compare dates or **I** for a dated photo and sources. The Swayambhu street walk on the Ring Road map is a separate stop.

Use the language button for Nepali. Open **Settings** for the time of day, dry or monsoon appearance, graphics, labels and credits.

### Phase 5 graphics controls

Choose **Settings → Adjust graphics** to see the frame rate while changing the current view. Select a preset to reset all four options. The app starts each session on Medium.

| Preset | 3D resolution | Edge smoothing | Shadows | Model detail |
|---|---:|---|---|---|
| Low | 75% | Off | Off | Low |
| Medium | 100% | Fast | 175 m | Medium |
| High | 100% | 4× MSAA | 310 m | High |

Fast smooths edges before the map and text are drawn. For sharper thin details, try **2×** or **4×**. For a smoother walk, reduce **3D resolution** to 90% or 85%. The interface stays at the window resolution. Model detail controls how quickly imported meshes simplify with distance.

## Historical limits

The 2015 map has gaps. Empty areas may have contained buildings. The 2.97 km² old city has the most detail. The surrounding districts use simple blocks. Each [valley visit](docs/valley.md) covers a 480 m square with one detailed landmark. Outside the mapped areas you can fly over the terrain. Walking is limited to mapped areas. Most heights, façades and street details are estimates. Sixteen landmarks show reported damage through May 2015. Kal Bhairav and Sundhara retain their original appearance because their condition is unverified. Compare the model with the dated photographs in each site panel. See [accuracy notes](docs/ACCURACY_LOG.md), [map coverage](docs/boundary.md), [building data](docs/extension.md) and [sources](docs/SOURCES.md).

## Run from source

Open the godot folder with Godot 4.8 Standard. The project includes the processed map, models and photographs. No account or online service is required.

```sh
godot --headless --path godot --import
godot --path godot
godot --headless --fixed-fps 60 --path godot --script ../tests/scene.gd
```

Use `.tools/godot` in place of `godot` on the development machine. The renderer uses OpenGL compatibility mode. See [desktop checks and performance](docs/VERIFICATION.md) for the benchmark commands and results. Engine coordinates are metres, with X east, Y up and Z south. The reference origin is 85.3066° E, 27.7039° N at 1302.22 m in the processed terrain.

## Reproduce the map and models

The optional pipeline runs on Python 3.12. Map and terrain fetches cache downloads under data/raw. Keep those local. The included reference logs list 250 distinct downloadable photographs. Two additional Sundhara photographs are linked for research only. Add `--fetch` to the references check to restore missing reference thumbnails.

```sh
uv venv --python 3.12
uv pip install -r scripts/requirements.txt
.venv/bin/python scripts/osm.py
.venv/bin/python scripts/boundary.py
.venv/bin/python scripts/city_data.py
.venv/bin/python scripts/valley.py
.venv/bin/python scripts/terrain.py
.venv/bin/python scripts/references.py
.venv/bin/python scripts/landmark_models.py
.venv/bin/python scripts/palace.py
.venv/bin/python scripts/old_core_models.py
.venv/bin/python scripts/squares.py
.venv/bin/python scripts/stupas.py
.venv/bin/python -m unittest discover -s tests -v
```

Terrain generation also updates the app copy of the landmark records. Python builds the landmark studies directly as textured glTF assets. Import the project again after regeneration. The source includes no Blender scenes. See [the original specification](Kathmandu_Pre2015_3D_Spec.md) for the broader project.

## Desktop exports

Install matching Godot 4.8 export templates. The local setup uses `export XDG_DATA_HOME="$PWD/.tools/share"` in a Bash shell for exports only. Run these commands from the project root.

```sh
mkdir -p build/linux build/windows
godot --headless --path godot --export-release Linux
godot --headless --path godot --export-release "Windows Desktop"
.venv/bin/python scripts/package.py
```

Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The releases include the underlying processed database, imagery credits and software notices.
