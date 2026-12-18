# Kathmandu Before 2015 — 3D Desktop Application Spec

> Working title: **Kathmandu 2071** (Nepali year of the pre-quake period, BS 2071 = 2014/15)
> Goal: an explorable, historically grounded 3D recreation of Kathmandu as it stood **before 25 April 2015**, with a before/after mode.
> Target: Windows PC, mid-range laptop GPU (e.g. GTX 1650 / RTX 3050 class, 8–16 GB RAM).

---

## 0. Table of Contents

1. Scope & Phases
2. Tech Stack
3. Coordinate System & Map Rules
4. Data Sources (what to download)
5. Terrain Data
6. Imagery / Ground Texture Data
7. Building (Structure) Data
8. Heritage Landmark Data
9. Water Data
10. Roads, Streets & Courtyards
11. Vegetation & Open Spaces
12. 3D Modelling Rules (geometry, LOD, scale)
13. Texture & Material Rules
14. Lighting, Sky & Atmosphere
15. Before/After (2015 Damage) Layer
16. App Features & UI
17. Project Folder Structure
18. Data Schemas (JSON)
19. Processing Pipeline (step by step)
20. Performance Budget
21. Licensing & Attribution
22. Historical Accuracy Rules
23. Milestones
24. Checklists

---

## 1. Scope & Phases

Don't try to build the whole valley at once. Grow outward in rings.

| Phase | Area | Detail level |
|---|---|---|
| **P1 (MVP)** | Kathmandu Durbar Square + Basantapur + Dharahara/Sundhara | High (hand-modelled landmarks) |
| P2 | Old core: Asan, Indra Chowk, Thamel edge, Rani Pokhari, Ratna Park, Tundikhel | Medium (procedural + some hand work) |
| P3 | Rest of Kathmandu Metropolitan City inside Ring Road | Low (extruded OSM blocks) |
| P4 (stretch) | Patan Durbar Square, Bhaktapur Durbar Square, Swayambhu, Boudha | Mixed |

**MVP bounding box (approx., WGS84 — adjust after checking in QGIS):**
```
min_lon: 85.3030  min_lat: 27.6980
max_lon: 85.3170  max_lat: 27.7080
```

**Not in scope at first:** people/traffic simulation, multiplayer, VR, interiors (except maybe one courtyard).

---

## 2. Tech Stack

### Recommended (balanced for a laptop + a student skillset)

| Layer | Tool | Why |
|---|---|---|
| Engine | **Unity 6 (URP)** + **Cesium for Unity** | C#, light on a laptop, Cesium handles geo-coordinates/terrain |
| Alt engine | Unreal Engine 5 + Cesium for Unreal | Prettier (Lumen/Nanite) but heavy on a laptop |
| Alt engine (FOSS) | Godot 4 | Free, light, less geo tooling |
| GIS | **QGIS** (free) | Clip, reproject, inspect all map data |
| 3D modelling | **Blender** + **BlenderGIS** addon | Import DEM/OSM, model landmarks |
| Photogrammetry | Meshroom (free) / RealityScan | Landmarks from old photos |
| Data scripts | **Python** (geopandas, rasterio, shapely, osmium, requests) | You already know Python |
| Texture tools | GIMP / Krita, Materialize (free PBR maps), Substance (optional) | |
| Version control | Git + **Git LFS** | Large binary assets |
| AI helper | ChatGPT Plus | Scripts, debugging, boilerplate — not a source of historical facts |

### Web export (optional portfolio version)
glTF/3D Tiles → **CesiumJS** or **Three.js** page.

---

## 3. Coordinate System & Map Rules

- **Source CRS:** WGS84 (EPSG:4326) — what OSM and most downloads use.
- **Working CRS (meters):** **UTM Zone 45N (EPSG:32645)**. Kathmandu sits in zone 45.
- **Engine origin:** pick one fixed origin point (e.g. centre of Basantapur) and store all positions as **meters offset (east, north, up)** from it. Avoids float precision jitter far from (0,0,0).
- **Axis mapping (Unity):** `x = east`, `y = up`, `z = north`. Write it down once and never mix.
- **Units:** 1 Unity unit = **1 meter**. Always.
- **Heights:** store **orthometric (above sea level)** in data, convert to engine Y = `height - origin_height`.
- Kathmandu valley floor ≈ **1,300–1,400 m** ASL — sanity check your DEM against this.
- Every dataset gets reprojected to EPSG:32645 **before** it enters Blender/engine. No exceptions.

```python
# reprojection helper
import geopandas as gpd
gdf = gpd.read_file("buildings_2015.geojson").to_crs(32645)
ORIGIN = (332000.0, 3066000.0)  # replace with your real UTM origin
gdf["x"] = gdf.geometry.centroid.x - ORIGIN[0]
gdf["z"] = gdf.geometry.centroid.y - ORIGIN[1]
```

---

## 4. Data Sources (download list)

> Key rule: **date-filter everything to ≤ April 2015.** Anything newer shows the post-quake city.

| Data | Source | Pre-2015? | License | Notes |
|---|---|---|---|---|
| Elevation (DEM) | ALOS AW3D30, Copernicus GLO-30, SRTM 30 m (OpenTopography / USGS EarthExplorer) | Terrain barely changed — fine | Free (check each) | Use as base terrain |
| Building footprints | **OpenStreetMap history** (Overpass "attic" date or ohsome API) | ✅ via date filter | ODbL | Main structure source |
| Roads, rivers, ponds | OSM history (same query) | ✅ | ODbL | |
| Satellite imagery (reference) | Google Earth Pro historical slider (2013–2014) | ✅ | ❌ **not redistributable** | Use only to *look at*, trace, check — don't ship it |
| Satellite imagery (shippable) | Landsat 8 (2013–2015), USGS | ✅ | Public domain | Only 15–30 m resolution — far zoom only |
| Hi-res drone/aerial | Kathmandu Living Labs, Humanitarian OpenStreetMap Team (HOT) archives, OpenAerialMap | Partly — check capture dates | Varies (often CC-BY) | Some imagery right after the quake was published openly |
| Landmark photos | Wikimedia Commons, Flickr (filter dates ≤ 2015, CC licenses) | ✅ | CC-BY / CC-BY-SA | For modelling + photogrammetry |
| Heritage docs/drawings | UNESCO Kathmandu Valley WHS reports, Kathmandu Valley Preservation Trust, Dept. of Archaeology Nepal | ✅ | Ask/cite | Measurements, plans |
| Crowdsourced reconstructions | Rekrei (formerly Project Mosul) Nepal section | ✅ | Check per model | May save you modelling time |
| Damage data (after layer) | UNOSAT / Copernicus EMS damage assessments (Apr–May 2015) | — | Open with attribution | For "after" mode |

### Overpass query — OSM as of 1 April 2015 (MVP bbox)

```
[out:json][timeout:180][date:"2015-04-01T00:00:00Z"];
(
  way["building"](27.6980,85.3030,27.7080,85.3170);
  relation["building"](27.6980,85.3030,27.7080,85.3170);
  way["highway"](27.6980,85.3030,27.7080,85.3170);
  way["waterway"](27.6980,85.3030,27.7080,85.3170);
  way["natural"="water"](27.6980,85.3030,27.7080,85.3170);
  way["leisure"](27.6980,85.3030,27.7080,85.3170);
  way["landuse"](27.6980,85.3030,27.7080,85.3170);
  node["historic"](27.6980,85.3030,27.7080,85.3170);
  node["amenity"="place_of_worship"](27.6980,85.3030,27.7080,85.3170);
);
out body; >; out skel qt;
```
Run at overpass-turbo.eu → Export → GeoJSON → save as `data/raw/osm_2015-04-01.geojson`.

> ⚠️ OSM in early 2015 was **less complete** than today — a lot of the valley was mapped *during* the earthquake response. Expect gaps; fill them by tracing from the historical imagery (for reference only) and photos.

---

## 5. Terrain Data

| Spec | Value |
|---|---|
| Source | Copernicus GLO-30 or ALOS AW3D30 (30 m) |
| Clip area | bbox + 2 km buffer (horizon hills) |
| Far horizon | Wider clip (whole valley rim, Shivapuri, Chandragiri, Phulchowki) at lower res |
| Output | 16-bit GeoTIFF → 16-bit RAW/PNG heightmap |
| Heightmap size | 1025×1025 or 2049×2049 (Unity terrain needs 2ⁿ+1) |
| Smoothing | Light Gaussian blur — 30 m DEM includes building heights as noise in dense core |
| Flatten rule | Flatten under squares/courtyards/plazas (Durbar Sq., Basantapur, Tundikhel) using OSM polygons as masks |

**Terrain rules**
- DEM is a "surface" model in places — **subtract** or flatten under building footprints so buildings don't float/sink.
- Snap every building base to the terrain **min height under its footprint**; add a plinth to hide gaps.
- River channels: carve down 2–4 m along river centrelines (see §9).

```bash
# clip + reproject
gdalwarp -t_srs EPSG:32645 -te <xmin> <ymin> <xmax> <ymax> -tr 10 10 -r cubic glo30.tif terrain_utm.tif
gdal_translate -ot UInt16 -of ENVI -scale <minH> <maxH> 0 65535 terrain_utm.tif terrain.raw
```
Record `minH`/`maxH` in `terrain_meta.json` so the engine can rescale.

---

## 6. Imagery / Ground Texture Data

Hi-res pre-2015 imagery you can legally ship is rare. So:

| Zoom level | Ground texture approach |
|---|---|
| Far (valley overview) | Landsat 8 true-colour, colour-graded |
| Mid | **Procedural splat map** from OSM landuse: road asphalt, brick paving, grass, dirt, water |
| Near (MVP area) | Hand-painted splat masks + tiling PBR materials (brick paving, stone slabs, dusty asphalt) |

**Splat layers (max 4–8 per terrain chunk):**
1. Dusty asphalt
2. Brick paving (traditional herringbone/stretcher)
3. Stone slab (Durbar Square plinths & paths)
4. Packed dirt
5. Grass (Tundikhel, Ratna Park)
6. Wet mud/riverbank
7. Concrete

---

## 7. Building (Structure) Data

### 7.1 Building classes

Each OSM footprint gets a `class`. Use tags + location + manual overrides.

| Class | Description | Typical floors | Floor height | Roof |
|---|---|---|---|---|
| `newari_traditional` | Brick + carved wood, old core | 3–5 | ~2.2–2.6 m | Sloped tile (jhingati) or later tin/flat |
| `rcc_modern` | Reinforced concrete frame, 1980s–2010s | 3–7 | ~2.9–3.2 m | Flat with water tank, rebar stubs |
| `rcc_mixed` | Old brick base + concrete storeys added | 3–6 | mixed | Flat |
| `rana_palace` | Neoclassical (stucco, columns) | 2–4 | ~4 m | Flat/parapet |
| `temple_pagoda` | Multi-tiered pagoda | — | hand-modelled | Tiered |
| `temple_shikhara` | Stone/brick shikhara tower | — | hand-modelled | Spire |
| `stupa` / `chaitya` | Dome forms | — | hand-modelled | — |
| `shed_kiosk` | Market stalls, small shops | 1 | 2.5 m | Tin |

> Floor heights here are working assumptions — check them against photos/drawings for anything in the MVP area.

### 7.2 Height rules (in priority order)
1. `height` tag in OSM → use it.
2. `building:levels` → `levels × floor_height(class) + roof_height`.
3. Manual override from `overrides/buildings.csv`.
4. Fallback by class + zone:
   - Old core (inside historic boundary): 4 floors
   - Ring-road inner area: 4 floors
   - Outer: 3 floors
5. Add **±1 floor random jitter** (seeded by OSM ID so it's stable) on procedural buildings to avoid a flat skyline.

### 7.3 Procedural facade rules (for non-landmark buildings)
- Ground floor: shopfront (shutter) **70%** on main streets, door + window elsewhere.
- Windows per floor: `floor(facade_length / 2.5 m)`.
- `newari_traditional`: small lattice windows (ankhi jhyal) on upper floors, wide windows (sanjhyal) on 2nd/3rd floor, brick exterior, carved wooden lintels.
- `rcc_modern`: painted plaster (pastel colours), balconies with steel railing, visible column grid, roof water tank + rebar stubs (very typical Kathmandu).
- Shared walls: don't generate windows on facades touching another building (party walls).

### 7.4 Footprint cleaning rules
- Remove footprints < 6 m².
- Merge slivers < 0.5 m wide.
- Snap shared edges (tolerance 0.3 m).
- Fix polygon winding (CCW outer).
- Drop anything tagged `construction` with start date > 2015.

---

## 8. Heritage Landmark Data

Hand-modelled, highest detail. One JSON entry per landmark (schema in §18).

### MVP landmark list (Kathmandu Durbar Square + surroundings)

| Landmark | Type | 2015 status | Priority |
|---|---|---|---|
| **Dharahara (Bhimsen Tower)** | Tower | Collapsed | ⭐ P1 |
| **Kasthamandap** | Pagoda pavilion | Collapsed | ⭐ P1 |
| Maju Dega (Shiva temple) | Tiered pagoda on plinth | Damaged | P1 |
| Trailokya Mohan Narayan | Pagoda | Collapsed | P1 |
| Narayan temple (Durbar Sq.) | Pagoda | Collapsed | P1 |
| Hanuman Dhoka palace complex | Palace | Damaged | P1 |
| Basantapur Tower (9-storey) | Palace tower | Damaged | P1 |
| Gaddi Baithak | Neoclassical palace wing | Damaged | P1 |
| Kumari Ghar | Newari palace/house | Mostly survived | P1 |
| Taleju temple | Pagoda on high plinth | Survived (mostly) | P1 |
| Jagannath temple | Pagoda | Damaged | P1 |
| Kal Bhairav | Stone sculpture | Survived | P1 |
| Sundhara (stone spout) | Water structure | — | P2 |
| Rani Pokhari + central temple | Pond + shrine | Temple collapsed | P2 |

> ⚠️ Check each "2015 status" against UNESCO / Dept. of Archaeology damage reports before shipping. This table is a starting point, not a final source.

### Landmark modelling rules
- **Minimum 10 reference photos** from ≥ 3 angles before modelling. Save them in `refs/<landmark_id>/` with a `sources.txt` (URL, author, license, date).
- Use **known measurements** first (plinth width, number of tiers/storeys), then scale from photos using a known object (door ≈ 1.8 m, person ≈ 1.6–1.7 m, plinth step ≈ 0.2–0.3 m).
- Pagoda tiers: model **one tier**, then duplicate/scale, then hand-tweak — real tiers are not perfect copies.
- Carved roof struts (tundal) and windows: model **one** high-detail version → bake to normal map → reuse on low-poly versions.
- Each landmark gets an `accuracy` rating (§22).

---

## 9. Water Data

### 9.1 Features

| Feature | Type | Source | Notes |
|---|---|---|---|
| Bagmati River | River | OSM waterway | Southern/eastern boundary of core |
| Bishnumati River | River | OSM waterway | Western side |
| Dhobi Khola | Stream | OSM | |
| Tukucha Khola | Stream (partly culverted) | OSM | Often hidden/covered |
| **Rani Pokhari** | Pond | OSM natural=water | Central shrine + causeway |
| Kamal Pokhari | Pond | OSM | |
| Nag Pokhari | Pond | OSM | |
| Sundhara / Durbar Sq. dhunge dhara | Stone spouts | OSM/photos | Sunken stepped pits |

### 9.2 Water data fields
- Centreline (rivers) or polygon (ponds)
- `width_dry_m`, `width_monsoon_m` (rivers — estimate from imagery)
- `bed_depth_m` (carve depth into terrain)
- `water_level_m` (relative to banks)
- `flow_dir` (from line direction, downstream)
- `color` and `turbidity` (Bagmati in 2014 = murky, grey-brown — be honest, not crystal blue)
- `bank_type`: `concrete`, `mud`, `ghats_stone`, `garbage_dump` (realism)

### 9.3 Water rendering rules
- Rivers: spline mesh along centreline + flow-map shader (scrolling normals in flow direction).
- Ponds: flat plane, calmer normal map, light reflection.
- **Season toggle:** dry season = narrow channel + exposed sandy/garbage banks; monsoon = full width, faster flow.
- Stone spouts (dhunge dhara): small particle stream + splash decal.
- Carve terrain: `bed_depth_m` along river, smooth banks with 3–8 m falloff.

---

## 10. Roads, Streets & Courtyards

| OSM highway | Width (m) | Surface | Notes |
|---|---|---|---|
| primary / trunk | 10–14 | asphalt | Kanti Path, Ring Road |
| secondary | 7–10 | asphalt | |
| tertiary / residential | 4–7 | asphalt/brick | |
| footway / pedestrian | 2–4 | brick / stone | Old core alleys |
| `living_street` | 3–5 | brick | |
| courtyard (bahal/bahil) | polygon | brick/stone | Model as open polygon inside building blocks |

**Rules**
- Generate road mesh from centreline + width; Durbar Square is a plaza polygon, not a road.
- Old core streets are narrow and irregular — **don't snap them straight**.
- Street props (density per 100 m): 4–8 electric poles with **messy hanging wires** (iconic), 1–3 shrines/chaitya, 2–6 shop signs, parked motorbikes.

---

## 11. Vegetation & Open Spaces

- Trees: Peepal & Bar (sacred figs, often on chautaras), Ashoka, Jacaranda (purple blooms around Mar–May), bamboo.
- Open spaces: Tundikhel (big grass field), Ratna Park, Basantapur Square (brick plaza).
- Placement: OSM `natural=tree`, `leisure=park`, plus manual placement from photos.
- Use 3 LODs + billboard impostor for distant trees.

---

## 12. 3D Modelling Rules

### 12.1 Scale & orientation
- 1 unit = 1 m. Model in Blender with **Metric, scale 1.0**.
- Blender is Z-up; Unity is Y-up → export FBX with "Apply Transform" (or glTF, which handles it).
- Pivot at **base centre** of each building/landmark.
- Name objects: `bld_<osmid>`, `lm_<landmark_id>`, `prop_<type>_<n>`.

### 12.2 LOD budget

| Asset | LOD0 (near) | LOD1 | LOD2 | LOD3 (far) |
|---|---|---|---|---|
| Landmark (Dharahara, Kasthamandap) | 50k–150k tris | 20k | 5k | 500 (impostor) |
| Newari house (hand) | 5k–15k | 3k | 800 | 100 (box) |
| Procedural building | 1k–4k | 500 | 100 | merged block |
| Tree | 5k | 1.5k | 300 | billboard |
| Prop | 200–2k | 100 | culled | culled |

LOD switch distances (start here, tune later): 0–60 m / 60–200 m / 200–600 m / 600 m+.

### 12.3 Geometry rules
- No n-gons in export; triangulate on export.
- No overlapping UVs on unique assets (needed for lightmaps); a second UV channel for lightmaps.
- Avoid z-fighting: wall decals offset 1–2 cm.
- Ground contact: every building has a **0.3–0.6 m plinth** skirt below terrain.
- Combine small static buildings per city block into **one mesh per block** (fewer draw calls).

---

## 13. Texture & Material Rules

### 13.1 Format
- **PBR Metallic/Roughness** workflow.
- Maps per material: `_BaseColor`, `_Normal` (OpenGL vs DirectX — pick one, Unity = OpenGL), `_ORM` (Occlusion/Roughness/Metallic packed), optional `_Height`.
- Source files: PNG 16-bit for normals/height, PNG 8-bit for colour.
- In-engine compression: BC7 (colour), BC5 (normals).

### 13.2 Resolution
| Use | Size |
|---|---|
| Hero landmarks | 4K (or 2K × several UDIM-style atlases) |
| Hand-made houses | 2K |
| Tiling materials (brick, plaster, wood) | 2K tiling |
| Props | 512–1K atlas |
| Texel density target (near) | ~512 px/m for hero, ~256 px/m general |

### 13.3 Material library (core set)
| Material | Notes |
|---|---|
| `brick_newari_old` | Weathered red-orange, dark mortar lines |
| `brick_dachi_apa` | Glazed/fine wedge brick on facades — slightly glossy |
| `wood_carved_dark` | Dark, oiled, near-black sal wood |
| `wood_lattice_window` | Alpha-tested ankhi jhyal lattice |
| `tile_jhingati_roof` | Clay roof tiles, moss in gaps |
| `copper_gilded` | Pagoda top (gajur), metallic |
| `plaster_pastel_*` | Several pastel colours for modern buildings |
| `concrete_raw` | Unfinished upper floors, rebar |
| `stone_slab_plinth` | Temple plinths |
| `tin_roof_rusty` | Sheds |
| `asphalt_dusty` | Kathmandu dust overlay |
| `water_river_murky` | |

### 13.4 Texture rules
- **Dust layer:** world-space dust overlay on everything at street level (Kathmandu is dusty — skipping this makes it look fake/clean).
- **Grime/rain streaks:** decals under windows and roof edges.
- **Decals:** posters, shop signs (fictional shop names to avoid trademark issues, unless recreating a specific documented sign), tika/red powder on shrines, pigeon droppings on temple plinths (realism!).
- Photo-sourced textures: only from CC-licensed or own photos; log source in `textures/SOURCES.md`.
- No AI-generated textures for **historical specifics** (carvings, inscriptions). Generic tiling (plaster, dirt) is fine.

---

## 14. Lighting, Sky & Atmosphere

- Location: ~27.70° N, 85.31° E, timezone UTC+5:45.
- Sun position: calculate from date/time (use a solar position algorithm — NOAA SPA or a C# port).
- Default scene: **morning, late March–April 2015** (pre-quake spring, jacaranda bloom, hazy).
- Haze: valley smog/dust → exponential height fog, warm grey-brown tint.
- Mountains on horizon: Himalaya only visible on clear days → optional "clear winter morning" preset with distant range on a skybox layer.
- Lighting: baked GI for static city + realtime directional sun; light probes for moving camera.
- Night mode (optional): sparse warm streetlights, butter lamps at temples, **load-shedding** mode (power cuts were common in 2014–15 — a fun historical touch).

---

## 15. Before/After (2015 Damage) Layer

- Each landmark/building has `damage_2015`: `none | minor | major | collapsed`.
- "After" mode swaps meshes:
  - `collapsed` → rubble mesh / bare plinth (Dharahara stump, empty Kasthamandap plinth)
  - `major` → wooden supports/props, cracked decals, tarps
- Slider UI: smooth blend or instant toggle + side-by-side split screen.
- Damage source: UNOSAT / Copernicus EMS / Dept. of Archaeology. Cite per object.
- Optional third state: **"Today"** (rebuilt Dharahara, rebuilt Kasthamandap) — great storytelling.

---

## 16. App Features & UI

### Core
- Free-fly camera (WASD + mouse), speed control.
- Walk mode (first-person at 1.65 m eye height, collision).
- Orbit mode around landmarks.
- Minimap (top-down, from OSM).
- Clickable landmarks → info panel (name, Nepali name, year built, builder, photo, status 2015, sources).
- Before / After / Today toggle.
- Time of day + season (dry/monsoon) sliders.
- Guided tour: camera path through Durbar Square with narration text.

### Settings
- Graphics presets (Low/Med/High), LOD bias, shadow quality, render scale.
- Language: English / Nepali (नेपाली) — use a font with Devanagari support (e.g. Noto Sans Devanagari).
- Units: metric only.

### Nice-to-have
- Photo mode (hide UI, FOV, DOF).
- Screenshot compare: user photo vs in-app view.
- Export current view coordinates (for comparing with Google Street View).

---

## 17. Project Folder Structure

```
kathmandu-2071/
├── README.md
├── docs/
│   ├── SPEC.md                    # this file
│   ├── SOURCES.md                 # every data/photo source + license
│   └── ACCURACY_LOG.md            # what's verified vs guessed
├── data/
│   ├── raw/                       # untouched downloads (gitignored, LFS or external)
│   │   ├── dem/
│   │   ├── osm/osm_2015-04-01.geojson
│   │   ├── imagery/
│   │   └── damage/
│   ├── processed/                 # reprojected + cleaned (EPSG:32645)
│   │   ├── terrain.raw
│   │   ├── terrain_meta.json
│   │   ├── buildings.geojson
│   │   ├── roads.geojson
│   │   ├── water.geojson
│   │   └── vegetation.geojson
│   ├── landmarks/
│   │   └── landmarks.json
│   └── overrides/
│       ├── buildings.csv          # manual height/class fixes
│       └── water.csv
├── refs/                          # reference photos per landmark
│   └── dharahara/
│       ├── 001.jpg
│       └── sources.txt
├── scripts/                       # Python pipeline
│   ├── 01_fetch_osm.py
│   ├── 02_clip_dem.py
│   ├── 03_clean_buildings.py
│   ├── 04_classify_buildings.py
│   ├── 05_build_water.py
│   ├── 06_export_engine_json.py
│   └── config.yaml                # bbox, origin, CRS, date
├── blender/
│   ├── landmarks/dharahara.blend
│   ├── kits/newari_facade_kit.blend
│   └── props/
├── textures/
│   ├── materials/<material_name>/
│   └── SOURCES.md
└── unity/                         # Unity project
    └── Assets/
        ├── Scenes/
        ├── Scripts/
        │   ├── Geo/               # coordinate conversion
        │   ├── Generation/        # procedural buildings/roads
        │   ├── Water/
        │   ├── UI/
        │   └── Timeline/          # before/after logic
        ├── Models/
        ├── Materials/
        ├── Shaders/
        └── StreamingAssets/data/  # processed JSON/GeoJSON
```

`.gitignore` → `data/raw/`, `unity/Library/`, `unity/Temp/`.
`.gitattributes` (LFS) → `*.blend *.fbx *.png *.tif *.raw *.psd`.

---

## 18. Data Schemas (JSON)

### 18.1 `config.yaml`
```yaml
project: kathmandu-2071
snapshot_date: "2015-04-01T00:00:00Z"
crs_source: EPSG:4326
crs_work: EPSG:32645
bbox_wgs84: [85.3030, 27.6980, 85.3170, 27.7080]   # minLon, minLat, maxLon, maxLat
origin_utm: [0.0, 0.0]          # fill in after picking Basantapur centre
origin_height_m: 0.0
terrain_resolution_m: 10
```

### 18.2 Building (processed GeoJSON feature properties)
```json
{
  "id": "osm_w123456789",
  "class": "newari_traditional",
  "levels": 4,
  "height_m": 10.4,
  "roof": "sloped_tile",
  "base_height_m": 1336.2,
  "facade_style": "newari_A",
  "street_facing_edges": [0, 2],
  "party_wall_edges": [1, 3],
  "damage_2015": "unknown",
  "height_source": "levels_tag | height_tag | override | fallback",
  "seed": 123456789
}
```

### 18.3 Landmark (`landmarks.json`)
```json
{
  "id": "dharahara",
  "name_en": "Dharahara (Bhimsen Tower)",
  "name_ne": "धरहरा",
  "type": "tower",
  "lon": 85.3122,
  "lat": 27.7006,
  "built": "1832",
  "built_by": "Bhimsen Thapa",
  "storeys": 9,
  "height_m": null,
  "damage_2015": "collapsed",
  "rebuilt": true,
  "model_before": "Models/Landmarks/dharahara_lod0.fbx",
  "model_after": "Models/Landmarks/dharahara_ruin.fbx",
  "model_today": "Models/Landmarks/dharahara_new.fbx",
  "accuracy": "B",
  "description_en": "",
  "sources": [
    { "type": "photo", "url": "", "license": "CC-BY-SA", "date": "2012" }
  ]
}
```
> Fill coordinates/height from a verified source and confirm the pin position in QGIS against the OSM 2015 node.

### 18.4 Water
```json
{
  "id": "bagmati_seg_01",
  "kind": "river",
  "name": "Bagmati",
  "width_dry_m": 15,
  "width_monsoon_m": 40,
  "bed_depth_m": 3,
  "water_level_m": 0.8,
  "turbidity": 0.8,
  "color_hex": "#5d5a48",
  "bank_type": "mud",
  "source": "osm + imagery estimate"
}
```

### 18.5 Building overrides (`overrides/buildings.csv`)
```
id,class,levels,height_m,facade_style,note
osm_w123456789,rcc_modern,6,,rcc_B,"verified from 2013 Flickr photo"
```

---

## 19. Processing Pipeline (step by step)

1. **Config** — set bbox, origin, snapshot date in `config.yaml`.
2. **Fetch OSM** (`01_fetch_osm.py`) — Overpass with `[date:...]`, save raw GeoJSON.
3. **DEM** (`02_clip_dem.py`) — clip, reproject to 32645, resample, flatten plazas, export RAW + meta.
4. **Clean buildings** (`03`) — fix geometry, drop tiny/invalid, snap edges.
5. **Classify** (`04`) — assign class/levels/height using rules in §7 + overrides.
6. **Water** (`05`) — rivers → centrelines + widths; ponds → polygons; create terrain carve mask.
7. **Export** (`06`) — convert to local meters, write engine JSON to `unity/Assets/StreamingAssets/data/`.
8. **Blender** — model landmarks + facade kit, bake normals, export FBX/glTF with LODs.
9. **Unity** — import terrain, run the generator script (buildings → meshes per block, roads, water splines), place landmarks from `landmarks.json`.
10. **Lighting** — bake GI, place probes, set fog/sky.
11. **QA** — compare screenshots vs reference photos from the same spot; log differences in `ACCURACY_LOG.md`.
12. **Build** — Windows x64 standalone.

---

## 20. Performance Budget (mid-range laptop @1080p, 60 fps target, 30 fps minimum)

| Metric | Budget |
|---|---|
| Draw calls (SetPass) | < 1,500 |
| Triangles on screen | < 3–5 M |
| VRAM textures | < 2.5 GB |
| RAM | < 6 GB |
| Shadow cascades | 2–3 |
| Load time | < 30 s |

**Techniques:** GPU instancing for props/trees, mesh combining per block, occlusion culling (old core alleys are perfect for it), texture streaming, impostors for far landmarks, addressables/scene streaming for P3+.

---

## 21. Licensing & Attribution

| Data | Requirement |
|---|---|
| OSM | "© OpenStreetMap contributors", ODbL — derived database must stay ODbL |
| Copernicus DEM | Attribution per ESA/Copernicus terms |
| SRTM / Landsat | USGS — public domain, credit appreciated |
| Wikimedia/Flickr CC photos | Credit author + license per image; CC-BY-SA = share-alike for derived textures |
| Google Earth imagery | **Reference only** — do not include in app, textures or screenshots for distribution |
| UNOSAT / Copernicus EMS | Attribution required |

Put an in-app **Credits** screen generated from `SOURCES.md`.

---

## 22. Historical Accuracy Rules

- Every landmark gets an **accuracy grade**:
  - **A** — measured drawings/photogrammetry, verified dimensions
  - **B** — multiple photos, proportions estimated
  - **C** — few photos, general form only
  - **D** — procedural/placeholder
- Show grade in the info panel. Honesty > looking perfect.
- **AI-generated content is never a historical source.** Use ChatGPT for code and scripts, not for "what did this temple look like".
- When sources disagree (dates, heights), record both in `ACCURACY_LOG.md` and pick one with a note.
- Keep a "known inaccuracies" list in the app's About page.

---

## 23. Milestones

| # | Milestone | Done when |
|---|---|---|
| M1 | Data pipeline | Terrain + 2015 OSM buildings visible as grey boxes in Unity at correct positions |
| M2 | Procedural city | Buildings have classes, heights, basic facades; roads + water in place |
| M3 | First landmark | Dharahara modelled, textured, placed, clickable |
| M4 | Durbar Square MVP | All P1 landmarks at grade C or better, lighting + fog done |
| M5 | Before/After | Damage layer + toggle working for P1 landmarks |
| M6 | Polish & build | UI, tour, settings, credits, Windows build < 60 fps issues fixed |
| M7 | Expansion | P2 area |

---

## 24. Checklists

### Data checklist
- [ ] DEM downloaded, clipped, reprojected (EPSG:32645)
- [ ] OSM snapshot ≤ 2015-04-01 downloaded
- [ ] Buildings cleaned + classified
- [ ] Rivers/ponds extracted with widths
- [ ] Landmarks list + coordinates verified in QGIS
- [ ] Reference photos ≥ 10 per P1 landmark, sources logged
- [ ] Damage data (2015) collected + cited

### 3D checklist
- [ ] Blender scene units = meters, scale 1.0
- [ ] Facade kit (Newari + RCC) built
- [ ] LODs for every landmark
- [ ] Lightmap UVs on static assets
- [ ] Ruin versions for collapsed landmarks

### Texture checklist
- [ ] Core material library (§13.3) done
- [ ] Dust + grime overlays
- [ ] Decals (signs, posters, wires)
- [ ] All texture sources logged

### Engine checklist
- [ ] Geo origin + coordinate converter script
- [ ] Terrain import with correct height scale
- [ ] Procedural building generator
- [ ] Road + water spline generators
- [ ] Landmark loader from JSON
- [ ] Before/After system
- [ ] Performance within budget on target laptop

### Release checklist
- [ ] Credits screen complete
- [ ] Accuracy grades shown
- [ ] Known inaccuracies listed
- [ ] Windows build tested on a second PC
