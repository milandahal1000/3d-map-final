# Phase 4 desktop verification

Godot 4.8 Standard produced the Linux and Windows x64 releases. Both ZIPs passed CRC and SHA-256 checks. Each contains 38 files and all 30 relative links resolve within the archive. The four extracted map databases, configuration, walks, district stops and landmark records match the source files.

## Coverage checks

- All 25 Python tests passed with the historical cache present. They check the eight dated street queries, footprint IDs, height estimates, site coordinates, terrain sampling, collision masks and district meshes. The valley tests check for overlap with the existing districts and reproduce all four site extracts.
- A rebuild reproduced the four OSM extracts, terrain, metadata, plans, ground masks, tile archive, walk mask, app landmark records and eight new glTF models byte for byte. The reference check covered all 18 panels and 250 distinct downloadable photographs.
- A clean import from the staged Godot files passed the scene tests. They cover all 31 street entries, the three maps, tour order, both languages, model picking and date changes. The tests select the Bhaktapur pin, reopen the map immediately, walk towards Vatsala Durga and check the corner of the minimap. They also check collision in Chabahil, cross the Rani Pokhari bridge and follow Yogbir Singh Marg from Kasthamandap through Indra Chowk to Asan.

## Extracted players

The Linux release rendered the valley map, Bhaktapur comparison and Nepali panel, Patan walk, Swayambhunath orbit and Nepali map, Boudhanath damage view and Thamel walk. The Windows release ran under Wine at 1280 × 720. It rendered the Bhaktapur damage panel, Nepali valley map, Boudhanath walk and Patan comparison. Wine warned that it could not read the display’s SDR white level.

## Rendering sample

Linux, Intel Iris Xe, Mesa 26.3.1, OpenGL compatibility mode. The project populated the scene in 7.34 seconds. Peak process memory was 996 MiB resident. Godot reported 427 MiB of texture memory on Medium. These measurements cover this run on shared graphics memory.

At 1920 × 1080 each view warmed up for 20 frames with the interface visible. Each average covers the next 1.8 seconds at rest. The four landmarks used their default orbit views. Thamel used the street entry.

| View | Medium FPS | Medium draw calls | Low FPS |
|---|---:|---:|---:|
| Thamel | 53.6 | 537 | — |
| Patan Durbar Square | 62.7 | 134 | 119.9 |
| Bhaktapur Durbar Square | 65.6 | 139 | 119.9 |
| Swayambhunath | 56.1 | 165 | 119.9 |
| Boudhanath | 44.1 | 576 | 83.5 |

The tour samples cover the first 2.8 seconds of each move on Medium.

| Tour move | Average FPS | 95th percentile frame time | Longest frame |
|---|---:|---:|---:|
| New Baneshwor to Patan | 70.3 | 16.5 ms | 25.2 ms |
| Patan to Bhaktapur | 74.4 | 15.2 ms | 22.2 ms |
| Bhaktapur to Swayambhunath | 63.5 | 21.5 ms | 35.4 ms |
| Swayambhunath to Boudhanath | 58.9 | 23.2 ms | 40.7 ms |

The 60 FPS target is inconsistent on Medium. For smoother visits on Iris Xe, select Low in Settings. It improved all four landmark views. These short tests do not establish a minimum frame rate. Concurrent asset imports produced a frame of 341 ms during a separate flight to Swayambhunath.

Native Windows, a second computer and the target discrete GPU remain untested. The Nepali text and reconstruction still need independent language and historical review.
