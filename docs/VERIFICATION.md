# Phase 3 desktop verification

Godot 4.8 Standard produced the Linux and Windows x64 releases. Both ZIPs passed CRC and SHA-256 checks. Each contains 32 files, including the three map databases, the district and old city walks, configuration, photographic credits and licenses. All 21 relative links in each archive resolve inside it.

## Coverage checks

- All 23 Python tests passed with the historical cache present. They check the municipal and Ring Road intersection, coverage of the seven dated queries, building identifiers, heights, street entries, terrain samples, collision masks and all 286 mesh tiles.
- A rebuild from the cache reproduced the three OSM extracts, terrain and metadata, city data, plan images, ground masks, tile archive, walk mask, landmark records and three old city glTF models byte for byte. The reference check covered 14 credited panels and 191 distinct downloadable images.
- A clean import from the staged Godot files passed the scene tests. These cover all 27 street entries, both map views, map flight, tour order, both languages, model picking and date changes. The test walked into a mapped wall in Chabahil after the distant tiles unloaded. It also crossed the Rani Pokhari bridge and followed Yogbir Singh Marg from Kasthamandap through Indra Chowk to Asan.

## Extracted players

The Linux release rendered both maps, the Chabahil walk, Kamal Pokhari orbit, Nepali Maharajgunj panel, Sinamangal in monsoon mode, New Baneshwor, Thamel and the Rani Pokhari comparison. The Windows release ran under Wine at 1280 × 720. It rendered the Nepali district map, Swayambhu walk, Kamal Pokhari orbit and Rani Pokhari damage panel. Wine warned that it could not read the display’s SDR white level.

## Rendering sample

Linux, Intel Iris Xe, Mesa 26.3.1, OpenGL compatibility mode. The project populated the scene in 4.92 seconds. At 1920 × 1080 on Medium, each street view rendered for 20 frames to warm up. The table gives the average over the next 1.8 seconds at rest with the interface visible.

| Street view | FPS | Draw calls |
|---|---:|---:|
| Thamel | 55.8 | 497 |
| Chamati | 72.6 | 142 |
| Chabahil | 50.5 | 567 |
| Sinamangal | 53.5 | 564 |
| Kalimati | 50.4 | 530 |
| Swayambhu | 71.4 | 150 |
| Maharajgunj | 78.8 | 122 |
| Kamal Pokhari | 58.8 | 514 |
| New Baneshwor | 76.0 | 165 |

Chabahil averaged 96.6 FPS in a second pass on Low. Four of the eight district views fell below the 60 FPS target on Medium.

Three guided camera moves tested streaming at the same resolution and quality. Each sampled the first 2.8 seconds of the move.

| Tour move | Average FPS | 95th percentile frame time | Longest frame |
|---|---:|---:|---:|
| Chamati to Chabahil | 62.8 | 20.8 ms | 26.8 ms |
| Chabahil to Sinamangal | 70.0 | 16.0 ms | 22.0 ms |
| Sinamangal to Kalimati | 65.9 | 19.1 ms | 30.6 ms |

These short samples do not establish a minimum frame rate or a memory budget. Single readings during startup varied widely and sometimes fell below 30 FPS, particularly with Linux and Wine running together.

Native Windows, a second computer and the target discrete GPU remain untested. The Nepali text and the reconstruction still need independent language and historical review.
