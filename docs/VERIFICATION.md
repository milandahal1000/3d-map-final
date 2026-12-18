# Phase 5 desktop verification

All 31 default views averaged above 60 FPS on Medium in a 1920 × 1080 Linux run. Kalimati had the lowest average at 65.8 FPS. The median was 81.2 FPS. These short samples measure a stationary camera. Frame times vary during travel and startup.

## Reproduce the measurements

Use Godot 4.8 Standard. Keep the window focused and leave the controls untouched. The first benchmark repeats the Phase 4 sample, including four guided moves. The second measures all 31 stops on Medium. To check a subset, replace `all` with space-separated stop IDs such as `thamel boudha`.

```sh
godot --headless --path godot --import
godot --path godot --resolution 1920x1080 --fullscreen --script ../tests/performance.gd
godot --path godot --resolution 1920x1080 --fullscreen --script ../tests/performance.gd -- all
```

## Rendering results

Hardware and software for both phases were Intel Iris Xe, Mesa 26.3.1 and the OpenGL compatibility renderer on Linux. Each view warmed up for 20 frames with the interface visible. The next 1.8 seconds provided the average. Thamel used the street entry. The four landmarks used their orbit views. The comparison and 31-stop runs were separate.

| View | Phase 4 Medium FPS | Phase 5 Medium FPS | Phase 5 Low FPS | Medium draws, Phase 4 → 5 |
|---|---:|---:|---:|---:|
| Thamel | 53.6 | 76.1 | — | 537 → 508 |
| Patan Durbar Square | 62.7 | 94.6 | 119.9 | 134 → 135 |
| Bhaktapur Durbar Square | 65.6 | 103.7 | 119.4 | 139 → 140 |
| Swayambhunath | 56.1 | 83.6 | 120.0 | 165 → 166 |
| Boudhanath | 44.1 | 79.0 | 108.3 | 576 → 205 |

Medium keeps the 3D scene at full resolution. A screen filter smooths edges before the interface is drawn. It replaces the previous 2× multisampling on this preset. Fine wires and flags can look different. Select 2× in **Settings → Adjust graphics** to compare. Buildings and landmarks stop drawing beyond 2.5 km, which reduces work at Boudhanath when looking towards the old city. The surrounding terrain remains visible.

The 31-stop run took 7.20 seconds to populate the scene. Peak resident process memory was 994 MiB. Godot reported 406 MiB of texture memory on shared graphics hardware. The highest sampled draw count was 558 in Kalimati. The highest primitive count was 1.46 million at Swayambhunath.

Each tour sample covers the 2.8-second flight between two stops on Medium.

| Tour move | Phase 4 FPS | Phase 5 FPS | Phase 5 frame time, 95th percentile | Longest Phase 5 frame |
|---|---:|---:|---:|---:|
| New Baneshwor to Patan | 70.3 | 106.3 | 17.8 ms | 20.2 ms |
| Patan to Bhaktapur | 74.4 | 112.0 | 11.9 ms | 20.3 ms |
| Bhaktapur to Swayambhunath | 63.5 | 94.5 | 18.3 ms | 27.6 ms |
| Swayambhunath to Boudhanath | 58.9 | 87.3 | 18.6 ms | 21.5 ms |

## Coverage and release checks

- All 25 Python tests passed with the historical cache present, covering the eight dated street queries, footprints, elevations, collisions, tile meshes and valley data.
- A clean import of the staged Godot files passed the scene tests. These click through custom graphics controls and restore the presets, verify the landmark draw distances on both dates, and check all 31 entries, the three maps, tour order, both languages, model picking and date changes. The route checks cover Bhaktapur, Chabahil, the Rani Pokhari bridge and Yogbir Singh Marg from Kasthamandap to Asan.
- Both ZIPs passed CRC and SHA-256 checks. Each contains 38 files with 30 working relative links. The four extracted map databases, configuration, walks, district stops and landmark records match the source files.

The extracted Linux player rendered the graphics panel at Boudhanath, the Nepali High preset in Patan, Thamel on Low, the Swayambhunath orbit, Bhaktapur comparison, Rani Pokhari damage view and valley map. The Windows player ran under Wine at 1280 × 720 and rendered the Nepali graphics panel, Thamel, Swayambhunath after the earthquake and the Boudhanath comparison. Wine warned that it could not read the display’s SDR white level.

### Windows rendering under Wine

The exported player ignored the external benchmark script. A separate test pack started the benchmark from a temporary scene, using the same Windows executable and the staged app code. The distributed pack starts the normal application. The table shows Medium averages for six stops under Wine on the same laptop.

| View | Windowed, 1920 × 1043 | Fullscreen, 1920 × 1080 |
|---|---:|---:|
| Thamel | 52.2 FPS | 67.4 FPS |
| Patan Durbar Square | 59.8 FPS | 81.0 FPS |
| Bhaktapur Durbar Square | 66.8 FPS | 87.1 FPS |
| Swayambhunath | 56.4 FPS | 71.4 FPS |
| Boudhanath | 58.0 FPS | 68.6 FPS |
| Kalimati | 48.7 FPS | 60.0 FPS |

Fullscreen performed better in this sample. Press **F11** to switch display modes. Native Windows, a second computer and the target discrete GPU remain untested. The Nepali text and reconstruction still need independent language and historical review.
