# Phase 2 desktop verification

Godot 4.8 Standard produced the Linux and Windows x64 releases. Both ZIPs passed CRC and SHA-256 checks. Both players launched from fresh extractions. Each archive contains 27 files, including the processed database, walking stops, map configuration, photographic credits and licenses. Relative links in the packaged Markdown resolve inside the ZIP.

## Coverage checks

- All 12 Python tests passed with the historical cache present. Rebuilding from the cache produced byte-identical OSM, terrain, ground masks, city data, landmark records and three new glTF files. The reference check covered 14 credited site panels and 191 distinct downloadable images. It counts two linked direct Sundhara views separately from the two setting views.
- A clean import of the tracked Godot files passed the scene checks. Tests covered all 19 street entries, map markers, the Thamel map jump, camera modes, tour progression, both languages, date changes, model picking and collision boundaries. Simulated keyboard movement followed Yogbir Singh Marg from Kasthamandap through Indra Chowk to Asan and crossed Rani Pokhari’s bridge from the temple approach to the west bank.
- The extracted Linux player rendered both Rani Pokhari dates, the split comparison, all five walks, Nepali information panels and the full map. The Windows player ran under Wine at 1280 × 720. It rendered the damaged Rani Pokhari temple and information panel, Sundhara street view, Asan and the Nepali map. Wine warned that it could not read the display’s SDR white level.

## Rendering sample

Linux, Intel Iris Xe, Mesa 26.3.1, OpenGL compatibility mode. The Godot project took 2.76 seconds to populate the scene. At 1920 × 1080 on Medium, each view rendered for 20 frames to warm up. The table gives the average over the next 1.8 seconds at rest, with the interface visible.

| View | FPS | Draw calls |
|---|---:|---:|
| Thamel edge | 54.8 | 408 |
| Asan | 65.5 | 167 |
| Indra Chowk | 64.9 | 199 |
| Ratna Park | 67.6 | 255 |
| Tundikhel | 70.6 | 268 |
| Rani Pokhari | 60.9 | 163 |
| Sundhara | 66.8 | 119 |

Thamel reached 107.9 FPS in a second pass on Low. Single startup samples were much more variable and sometimes below 30 FPS, particularly during concurrent imports and Wine checks. These are short measurements. They do not establish a minimum frame rate during travel or a memory budget.

Native Windows, a second computer and the target discrete GPU remain untested. Credits and some historical sources use English. The Nepali text and reconstruction still need independent language and historical review.
