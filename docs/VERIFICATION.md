# Desktop and Google Colab verification

## Motorbike frame times

### Phase 22 skybridges and crash recovery

Godot 4.8 ran the [game code](https://github.com/milandahal1000/3d-map-final/commit/2f0678cce9af938358f1a62919f3164ff90ffba8) on Intel Iris Xe. The [test summaries](phase22-results.txt) include the failed ride benchmark. Three Colab T4 allocation attempts returned HTTP 503, so there is no Phase 22 Colab result.

| Medium Auto at 1280 × 720 | Average FPS | Distance | 95th percentile frame time |
|---|---:|---:|---:|
| Kalimati | 6.1 | 59.1 m | 192.5 ms |
| Tundikhel | 6.9 | 66.5 m | 183.7 ms |
| New Baneshwor | 6.9 | 68.7 m | 177.3 ms |

All three rides fell short of the 70 metre minimum. All 130 measured frames took longer than 33.3 ms. The laptop reported about 400 MHz on each logical CPU before and after the benchmark. VSync was off and Auto held the 3D scale at 75%.

The following comparison uses Medium at native 960 × 540 with fixed camera positions and the simulation paused. Each view warmed up for 35 frames before timing 14 frames. The baseline already had the new stair geometry. The final capture adds compressed bridge meshes, trim lighting, culling, batching and vegetation changes. Streaming continued during these short samples. Results vary with the view and the number of loaded blocks.

| View | Draw calls before → after | Mean frame time before → after |
|---|---:|---:|
| [Stair entrance](../screenshots/phase22-stairs.png) | 327 → 318 | 84.1 → 80.7 ms |
| Stairs from the side | 342 → 206 | 91.5 → 82.5 ms |
| Underpass | 273 → 268 | 82.5 → 67.6 ms |
| Kalimati street | 515 → 513 | 95.5 → 97.6 ms |
| Overlook | 65 → 65 | 49.3 → 59.4 ms |

The bridge checks sampled the rendered underside at 33 positions along each of 28 mapped road crossings and three offsets across each deck. The smallest measured gap was 6.92 metres. The tests also checked 28 stair approaches and moved a capsule up and down one complete bridge. A separate [bus check](../screenshots/phase22-bus.png) sampled a 20 metre section of the lower lane every 25 centimetres, using the game's bus bounds plus one metre above the roof. The picture is a staged frame from that check.

The impact test covers all nine vehicle classes, refusal to mount during a fall or from a distance, and recovery beside the dropped bike. Audio checks cover step timing, speaker positions, voice selection, muting and pool reuse. They exercise playback through the dummy audio driver.

To reproduce the bridge and sound checks, run these commands from the repository root. The last command uses a graphical display.

```sh
.tools/godot --headless --fixed-fps 60 --path godot --script ../tests/skybridges.gd
.tools/godot --headless --fixed-fps 60 --path godot --script ../tests/skybridge_bus.gd
.tools/godot --headless --fixed-fps 60 --path godot --script ../tests/impacts.gd
.tools/godot --headless --fixed-fps 60 --path godot --script ../tests/people_audio.gd
.tools/godot --path godot --script ../tests/render_budget.gd
```

### Phase 21 shopfronts and valley views

The [Phase 21 build](https://github.com/milandahal1000/3d-map-final/commit/edf9306399f475171575e530287f9e48af06295a) missed the 30 FPS target on Intel Iris Xe. Godot 4.8 ran the standard ride test at 1280 × 720 with Medium, Auto resolution and VSync off. All eight logical CPUs reported about 400 MHz before and after the ride. Auto reached its 75% floor. The [test output](phase21-results.txt) includes the clock readings and a separate run before the final haze adjustment.

| Route | Average FPS | Distance | 95th percentile frame time |
|---|---:|---:|---:|
| Kalimati | 6.5 | 64.9 m | 201.5 ms |
| Tundikhel | 7.1 | 70.5 m | 191.5 ms |
| New Baneshwor | 6.8 | 68.4 m | 192.3 ms |

All 135 measured frames took longer than 33.3 ms. The test failed because two routes fell short of 70 metres. The rider stayed on the bike in all three runs. Colab returned HTTP 503 on four T4 allocation attempts. The GPU results below under Phase 20 apply only to that older build.

**Visual and streaming checks** passed on the laptop. The shop test compared two viewing angles and two lighting states. Visits to Kalimati, Patan, Jagati and New Baneshwor checked 78 shops across the four neighbourhoods. Each visit retained 25 nearby street tiles on Medium and released the previous set. Lighting, terrain and Auto resolution checks also passed.

At 960 × 540, the same shop and street views took 214 and 608 draw calls respectively, both before and after adding shop interiors and utility covers. This comparison predates the haze changes and does not measure shader execution time. The [shop](../screenshots/phase21-shop.png), [road](../screenshots/phase21-road.png) and [sunset](../screenshots/phase21-valley.png) images are staged 1280 × 720 Godot captures.

### Phase 20 pedestrians and traffic

The [Colab build](https://github.com/milandahal1000/3d-map-final/commit/8a6ecb07276712d033710565d8bccb8d0a9283e0) ran on an NVIDIA Tesla T4 through VirtualGL and EGL. The [laptop build](https://github.com/milandahal1000/3d-map-final/commit/17a1764b13ed71dfdc2aa4e8f1cfd04f1d68ed26) also includes the final waistband and backpack adjustments and an extra signal test. The Colab runtime expired before the full repeat results could be retrieved. Colab returned HTTP 503 when allocating a replacement T4.

Godot 4.8 rendered each ride on Medium at 1280 × 720 with VSync off. These are average FPS over 6.5 seconds per route after warm-up. The standard routes use afternoon rain in Kalimati, midday sun at Tundikhel and a dry afternoon in New Baneshwor. The night test uses full rain at 20:00 with the power on. [Recorded output](phase20-results.txt) includes frame times and actual rendering scales.

| GPU | Route | Standard native | Standard Auto | Rainy night native |
|---|---|---:|---:|---:|
| Colab T4 | Kalimati | 98.8 | 95.6 | 112.4 |
| Colab T4 | Tundikhel | 109.8 | 110.6 | 96.0 |
| Colab T4 | New Baneshwor | 85.6 | 84.8 | 105.0 |
| Intel Iris Xe | Kalimati | 52.8 | 54.9 | 64.6 |
| Intel Iris Xe | Tundikhel | 55.4 | 54.7 | 63.8 |
| Intel Iris Xe | New Baneshwor | 57.2 | 59.0 | 73.7 |

All 5,844 T4 frames and all 2,392 native Intel frames in these rides finished within the 33.3 ms budget for 30 FPS. The Intel Auto pass overlapped a separate preview recording. On that pass 20 of 1,098 frames took longer than 33.3 ms, with a maximum of 45.5 ms.

**Laptop repeat under reduced CPU speed.** A later Auto run without the preview recording measured only 5.9–7.0 FPS. All eight logical CPUs reported about 400 MHz under load on the Core i5-1135G7. Indexing the buildings took 22.8 seconds, up from 2.4 seconds. Kalimati and Tundikhel fell short of the required 70 metres. The repeat failed and is recorded separately in the output. The cause of the low clock speed is unknown.

The T4 also rendered all 54 destinations in walk mode at night in full rain with Auto resolution. Stationary samples ran for 1.8 seconds after 20 warm-up frames. The median of the 54 averages was 136.65 FPS, ranging from 72.3 at Maitri Nagar to 197.2 at Lele. These samples exclude travel and loading.

The [taxi](../screenshots/phase20-taxi.png) was captured on the T4. The [pedestrian group](../screenshots/phase20-crowd.png) and [four-second animation](../screenshots/phase20-walk.webp) were staged in Godot on Intel with the final clothing revision. The animation uses a fixed 24 FPS for playback.

The wheel test checks all nine meshes, then compares rendered frames of a hatchback as the spokes turn and stop. The scene test follows braking at red and departure on green. The avatar test covers the 32 baked outfits, eyelids, gaze and foot placement. Run the first command on a graphical display.

```sh
.tools/godot --path godot --disable-vsync --resolution 1280x720 --script ../tests/traffic_wheels.gd
.tools/godot --headless --fixed-fps 60 --path godot --script ../tests/avatar.gd
.tools/godot --headless --fixed-fps 60 --path godot --script ../tests/scene.gd
```

### Phase 19 street lighting

Google Colab and the local laptop ran [the Phase 19 build](https://github.com/milandahal1000/3d-map-final/commit/9a2d6fee1cef5cb201e1d9fe3e6a9d4eb8002e4d) on Medium at 1280 × 720 with VSync disabled. Godot 4.8 reported the NVIDIA Tesla T4 through VirtualGL and EGL on Colab and Intel Iris Xe through Mesa locally. The [raw output](phase19-results.txt) includes frame times, distances and resolution changes.

Each number below is the average FPS over a 6.5-second ride, starting from rest after warm-up. The standard rides use late afternoon rain in Kalimati, midday sun at Tundikhel and dry afternoon light in New Baneshwor. The new night test sets 20:00, full rain and power on for all three routes. Four nearby street or shop spotlights were active at the start in Kalimati and New Baneshwor. Tundikhel started with none of the new spotlights in range.

| GPU | Route | Native | Auto | Native at night |
|---|---|---:|---:|---:|
| Colab T4 | Kalimati | 81.5 | 88.0 | 86.7 |
| Colab T4 | Tundikhel | 107.5 | 107.9 | 117.0 |
| Colab T4 | New Baneshwor | 107.2 | 103.4 | 105.2 |
| Intel Iris Xe | Kalimati | 57.3 | 56.6 | 69.8 |
| Intel Iris Xe | Tundikhel | 59.8 | 59.4 | 67.6 |
| Intel Iris Xe | New Baneshwor | 63.3 | 63.8 | 80.5 |

In the standard test, all 1,927 native T4 frames finished within 33.3 ms. One of 1,947 Auto frames took 34.6 ms. All 2,344 standard frames on the laptop stayed within budget. Short runs exclude startup and jumps between stops. Laptop clock speeds and shared GPU runtime conditions can vary.

The first night run had two frames over budget on the T4 and one on the laptop. At the same point in New Baneshwor, about 29 metres into the ride, one frame took 107.8 ms on the T4 and 90.0 ms on the laptop. A local shader cache file appeared at the time of the hitch. This suggests a first-use compilation cost, though the timing alone cannot establish the cause.

The repeat night rides passed the same spot without a hitch. The longest New Baneshwor frame took 18.3 ms on the T4 and 19.0 ms on Intel. Across all three repeat routes, two of 2,126 T4 frames exceeded 33.3 ms, both at Tundikhel, and none of 1,444 Intel frames did.

At 20:00 in full rain, the T4 also rendered all 54 destinations in walk mode on Medium with Auto resolution. The median of the stationary averages was 135.6 FPS. Chamati had the lowest average at 70.1 FPS and Lele the highest at 193.9 FPS. Each sample lasted 1.8 seconds after 20 warm-up frames, excluding travel and loading.

The [Kalimati street](../screenshots/phase19-rain.png) and [power cut](../screenshots/phase19-outage.png) use the same camera position. The [shop counter](../screenshots/phase19-shop.png) and [New Baneshwor in rain](../screenshots/phase19-road.png) show the tube lighting and reflected lamp streaks. Godot rendered these on the T4 with the HUD hidden, separately from the benchmarks.

For the night rides, run the following command on a graphical desktop. The two smaller tests compare rendered frames with and without contact shading, nearby lighting and wet reflections. They also check the lighting limits and power controls. On a configured Colab runtime, use the VirtualGL prefix and display options described below.

```sh
.tools/godot --path godot --disable-vsync --resolution 1280x720 --script ../tests/ride_performance.gd -- --native --monsoon-night
.tools/godot --path godot --disable-vsync --resolution 1280x720 --script ../tests/contact_shade.gd
.tools/godot --path godot --disable-vsync --resolution 1280x720 --script ../tests/street_lighting.gd
.tools/godot --path godot --disable-vsync --resolution 1280x720 --script ../tests/performance.gd -- night rain --walk all
```

### Phase 18 on Google Colab and Intel Iris Xe

Both machines ran [the same game build](https://github.com/milandahal1000/3d-map-final/commit/d605caae3e1c177b5df8dfecffef6f4ee766a46a) in Godot 4.8 at 1280 × 720 on Medium with VSync disabled. Each ride lasts 6.5 seconds after warm-up and covers 78–79 metres with traffic, collisions, weather, HUD and streaming active. Native locks 3D resolution at 100%. Auto allows it to change. The p95 column gives the time within which 95% of native frames finished.

| Renderer | Ride | Native FPS | Native p95 | Auto FPS | Auto 3D scale |
|---|---|---:|---:|---:|---:|
| Colab Tesla T4 | Kalimati in rain | 75.8 | 19.9 ms | 67.8 | 90–100% |
| Colab Tesla T4 | Tundikhel at midday | 122.3 | 12.6 ms | 127.7 | 100% |
| Colab Tesla T4 | New Baneshwor in late afternoon | 101.4 | 16.9 ms | 89.5 | 90–100% |
| Intel Iris Xe | Kalimati in rain | 69.4 | 15.8 ms | 69.3 | 100% |
| Intel Iris Xe | Tundikhel at midday | 72.4 | 15.7 ms | 72.8 | 100% |
| Intel Iris Xe | New Baneshwor in late afternoon | 78.5 | 16.7 ms | 79.8 | 100% |

On the T4, one of 1,949 native frames and three of 1,853 Auto frames took longer than 33.3 ms. All four occurred in rainy Kalimati. The longest took 40.9 ms. On Intel, all 1,433 native frames and 1,444 Auto frames finished within 33.3 ms. These samples exclude startup and teleport time. Other routes, clock speeds and machines can produce different results.

The Colab test ran separately from the asset notebook. Xvfb provided the window, and VirtualGL 3.1.4 sent the OpenGL work to the Tesla T4 through EGL. Godot reported NVIDIA driver 580.82.07. The test used dummy audio and let the mixer release its loops after timing. On a GPU runtime with the display, NVIDIA EGL libraries and VirtualGL configured, run the following from the imported checkout. Confirm the NVIDIA device in Godot's log.

```sh
vglrun -d egl0 -c proxy godot --display-driver x11 --rendering-driver opengl3 --audio-driver Dummy --disable-vsync --resolution 1280x720 --path godot --script ../tests/ride_performance.gd -- --native
```

Omit `-- --native` for Auto. The [test output](phase18-results.txt) includes the renderer, frame counts and timings. The [street test](../tests/streetscape.gd) checked the loaded cells, collisions and instance positions at Kalimati, Patan, Jagati and New Baneshwor. Both GPUs passed that test and the vehicle lights, traffic signals and street reflection checks.

The T4 also rendered all 54 destinations in walk mode on Medium with Auto resolution. After 20 warm-up frames, the test sampled each stationary view for 1.8 seconds at 08:30 in dry weather. The median of the 54 averages was 127.1 FPS. New Baneshwor had the lowest average at 71.4 FPS and Gotikhel the highest at 195.8 FPS. This separate check measures rendering after each map jump and excludes the wait for the destination to load.

```sh
vglrun -d egl0 -c proxy godot --display-driver x11 --rendering-driver opengl3 --audio-driver Dummy --disable-vsync --resolution 1280x720 --path godot --script ../tests/performance.gd -- --walk all
```

The T4 captured [Kalimati in rain](../screenshots/phase18-dusk.png), [a grocery counter](../screenshots/phase18-shop.png), [the footpath](../screenshots/phase18-seat.png) and [New Baneshwor](../screenshots/phase18-road.png) using the in-game camera repositioned with the HUD hidden. These captures were separate from the timed rides.

### Phase 17 on Intel Iris Xe

Two local Phase 17 passes at 1280 × 720 used Godot 4.8, OpenGL compatibility mode, Mesa 26.3.2 and Intel Iris Xe graphics. Each ride starts from rest and uses the regular acceleration and boost controls for 6.5 seconds. The HUD, traffic, collisions and map streaming stay active. The rides covered 72–79 metres. The test excludes startup, teleporting and the warm-up before each ride.

| Ride | Native FPS | Auto FPS | Auto 3D scale | Auto p95 | Auto worst frame | Auto frames over 33.3 ms |
|---|---:|---:|---:|---:|---:|---:|
| Kalimati in rain | 42.4 | 42.8 | 100% | 26.6 ms | 33.9 ms | 1 / 278 |
| Tundikhel at midday | 44.1 | 42.4 | 100% | 28.2 ms | 33.9 ms | 3 / 276 |
| New Baneshwor in late afternoon | 51.7 | 48.0 | 90–100% | 27.5 ms | 47.4 ms | 1 / 313 |

At 30 FPS each frame has 33.3 ms. For each route, 95% of frames finished within the time shown in the p95 column. The native pass exceeded that budget on 3 of 899 frames, and Auto exceeded it on 5 of 867. A baseline Auto run immediately before Phase 17 averaged 42.4, 42.1 and 48.5 FPS respectively, with 2 of 866 frames over budget. These short runs measure three streets on one laptop. They do not establish a minimum frame rate across the valley.

An [earlier ride test](https://github.com/milandahal1000/3d-map-final/commit/2996c54adb427015da12bd71b09753b99ad03293) at 100% scale averaged 33.6, 38.5 and 39.8 FPS, with 80 of 729 frames taking over 33.3 ms. Use those numbers as context only. That test warmed up by rendered frame count, so traffic could reach different positions before each ride. The [updated test](https://github.com/milandahal1000/3d-map-final/commit/91333fdaedde9ffd8404b60b0b51a0cd0decaece) fixes the starting traffic seed, signal clock and number of warm-up physics ticks. Laptop clock speeds also varied between runs.

Run each command separately on a graphical desktop. Keep the game visible at the requested window size. The first run locks Medium at native resolution and the second lets Medium adjust 3D resolution.

```sh
.tools/godot --path godot --disable-vsync --resolution 1280x720 --script ../tests/ride_performance.gd -- --native
.tools/godot --path godot --disable-vsync --resolution 1280x720 --script ../tests/ride_performance.gd
```

## Phase 17 visual checks

The [rider close-up](../screenshots/rider-visor.png), [Kalimati windows](../screenshots/kalimati-windows.png) and Safa tempo close-up use a repositioned game camera. The visor samples the existing Kalimati skyline and the current sky. It omits moving traffic. The room effect fades between 26 and 48 metres. Driver and front-seat details fade between 18 and 34 metres. The scene still streams nearby map blocks.

In the fixed 960 × 540 window view at dusk, the warm lights disappeared during load shedding and returned when power resumed. Sampling alternate rows and columns gave 2,892 warm pixels before the outage, zero during it and 2,892 afterward. The check counted pixels with red above 0.7 and more than 1.8 times the blue channel.

The avatar test compares the normals on each of the 32 baked outfits with the source model. The vehicle light test checks all nine vehicle types, fills the batch with 64 buses and a rider and samples the rendered lamps from the front, behind and through an opaque barrier. Run the light and reflection checks on a graphical desktop.

```sh
.tools/godot --headless --path godot --script ../tests/avatar.gd
.tools/godot --path godot --script ../tests/vehicle_lights.gd
.tools/godot --path godot --script ../tests/street_probe.gd
```

![Motorbike and oncoming headlight on a wet road in Kalimati](../screenshots/kalimati-ride.png)

![A Safa tempo with the driver, wipers and buildings reflected in the windscreen](../screenshots/tempo-rain.png)

## Street and weather comparison

Run the five-stop weather pass in a desktop session with the following command.

```sh
.tools/godot --path godot --disable-vsync --resolution 1280x720 --script ../tests/streaming_performance.gd -- --weather --screenshots
```

The test uses Medium, hides the HUD and waits 25 frames after each jump. It measures 32 stationary frames and records the primitive count on the last one. Asan, Patan and Kasthamandap use midday light. Bhaktapur and Kalimati use late afternoon light, with rain at Kalimati. A comparison on the same Intel Iris Xe computer with Godot 4.8 in OpenGL compatibility mode gave the following results.

| View | [Before](https://github.com/milandahal1000/3d-map-final/commit/865903421cb8e644327d346128777e12d377fa11) FPS | [After](https://github.com/milandahal1000/3d-map-final/commit/8cef5d9c230c0820c051b8e544e40e3e651c2277) FPS | Primitives before | Primitives after |
|---|---:|---:|---:|---:|
| Asan | 7.15 | 9.86 | 935,203 | 669,349 |
| Patan | 8.89 | 12.09 | 782,659 | 527,743 |
| Bhaktapur | 7.53 | 11.79 | 743,748 | 565,756 |
| Kalimati | 6.08 | 8.63 | 1,084,977 | 828,501 |
| Kasthamandap | 9.05 | 12.38 | 560,521 | 451,037 |

The scene entered the tree in 21.29 seconds, down from 24.50 seconds. Godot reported 264 MB of static memory at that point, down from 312 MB. These figures describe one run per build. They exclude menu selection and the wait for the first usable frame. Moving traffic and background loading can change the results. A repeat with a headless test running alongside the game ranged from 5.87 FPS at rainy Kalimati to 12.90 FPS at Patan. The laptop still fell short of 30 FPS at all five stops.

![Street view of the carved eaves and bell rows at Asan](../screenshots/asan-shrine.png)

![Rain collecting on asphalt at Kalimati](../screenshots/kalimati-monsoon.png)

![The cloud layer under evening light above Kathmandu](../screenshots/valley-dusk.png)

## Streaming build

Run this test from the repository root on a desktop display.

```sh
/usr/bin/time -v .tools/godot --path godot --disable-vsync --resolution 1280x720 --script ../tests/streaming_performance.gd -- --screenshots
```

One comparison on Intel Iris Xe graphics with Godot 4.8, OpenGL compatibility and Medium graphics gave these results. The timer starts with the engine and ends when the main scene enters the tree. It excludes the menu, time spent choosing settings and the wait for the first usable frame. The test moves to each location, lets 30 frames render, records a screenshot, then measures 60 frames while standing still. The draw count comes from the last frame.

| Measure | Earlier build | Streamed build |
|---|---:|---:|
| Scene initialisation | 130.25 s | 25.24 s |
| Godot static memory at scene initialisation | 856 MB | 312 MB |
| Peak resident memory during the run | 1,313,540 KiB | 792,432 KiB |

| Place | Earlier FPS | Streamed FPS | Earlier draws | Streamed draws |
|---|---:|---:|---:|---:|
| Asan | 4.00 | 6.12 | 801 | 525 |
| Patan | 6.35 | 8.33 | 415 | 313 |
| Bhaktapur | 5.89 | 7.17 | 496 | 403 |
| Kalimati | 3.97 | 5.90 | 915 | 675 |
| Kasthamandap | 6.75 | 8.62 | 478 | 390 |

These are single development runs. Background load and cache state differed. A final cosmetic adjustment reduced the saturation of the cloth highlights after this measurement. Medium still runs slowly on this machine. Try Low first. The frame rate during travel and the delay after a long map jump can differ from the stationary readings.

The [cache guide](streaming.md) covers regeneration and tests. The district test also checks the ground texture budget, destination markers and photo grid. Run `godot --headless --fixed-fps 60 --path godot --script ../tests/eras.gd` to exercise Modern and historic landings.

### Test coverage

The district and street run passed, including rural landings and clearance for the 259 bridge spans. A separate run visited all 54 walking starts. The era, rider, jump, impact, engine and public transport checks passed. In the impact test, a pedestrian travelled 0.74 m at a contact speed of 3 m/s and 10.63 m at 16 m/s. The transit check covered 48 stops.

The Python suite passed 55 of 59 tests. Four comparisons were skipped because the local checkout lacked the historical source caches. The streaming tests can run independently with the checked-in map data.

### Implementation commits

| Area | GitHub changes |
|---|---|
| Map streaming | [Local geometry and navigation](https://github.com/milandahal1000/3d-map-final/commit/e5cd9016e95404d66f89c03f497852bbfa6cbcfc) · [Release headers](https://github.com/milandahal1000/3d-map-final/commit/323ba6f29234c5fb45b2b9813d661e71a7e076c6) · [Ground textures and stones](https://github.com/milandahal1000/3d-map-final/commit/f36ec41a459da674c5ec56f495a218131f7b3dd3) · [Modern buildings](https://github.com/milandahal1000/3d-map-final/commit/1a13e98eb51907162e4c57be29539690957b24b3) |
| Environment | [Blender models](https://github.com/milandahal1000/3d-map-final/commit/b146f15e61b7a82a415a932b1561b2a5f6ac8bef) · [Paving and shops](https://github.com/milandahal1000/3d-map-final/commit/00c1ef976d86fd725f315a808bad2b5038510517) · [Lighting and presets](https://github.com/milandahal1000/3d-map-final/commit/ade6e9b07ac947402c5953cbb5ad43568e84ff89) · [Clothing and shadows](https://github.com/milandahal1000/3d-map-final/commit/a74314ed4035358a04b85a24e9cb76e598ebc31a) |
| Riding | [Cockpit and handling](https://github.com/milandahal1000/3d-map-final/commit/71bac5e94fc07fd36a80fb6dec363563aacceb4d) · [Braking test](https://github.com/milandahal1000/3d-map-final/commit/6b533cb5fd642affc4195433e33f0cf177a8036e) · [Parked bike contacts](https://github.com/milandahal1000/3d-map-final/commit/960270074c1d343cf8a923d51f484a15cbae817d) |
| Street activity | [Pedestrians and animals](https://github.com/milandahal1000/3d-map-final/commit/bc0310e0387cb2d33049972b0c818a7743a1f209) · [Boarding](https://github.com/milandahal1000/3d-map-final/commit/4bd906445a25bd5d4a932edd1b63fef2a61023e9) · [Frame updates](https://github.com/milandahal1000/3d-map-final/commit/db055444605c0a22123a1ffcb1eb4303b20f53eb) |
| Controls | [Start menu](https://github.com/milandahal1000/3d-map-final/commit/b7918eefd63a3d12ad4a54d9e089e1bee480b2cc) · [Scene loading](https://github.com/milandahal1000/3d-map-final/commit/64063ff7dfa9dc6c9d2da905f4a8034a4f8064e8) · [Waypoints and grid](https://github.com/milandahal1000/3d-map-final/commit/302002db22c714159e478d160b188ab6996acc55) |
| Distribution | [Map attribution and package contents](https://github.com/milandahal1000/3d-map-final/commit/b34d06c03be0cb62f66ad4bafe92d59629184a10) |
| Earlier traffic work | [Lamp tests](https://github.com/milandahal1000/3d-map-final/commit/d3de23d018a156f012700b694ad887f267c7cf27) · [Impacts](https://github.com/milandahal1000/3d-map-final/commit/7fbf8ca95fd43b7ac7523d358abe2e89a18ab1f5) · [Outfits](https://github.com/milandahal1000/3d-map-final/commit/160b0e73724b3b0a47f9e8225055cbe4c5ead6b7) · [Vehicles](https://github.com/milandahal1000/3d-map-final/commit/89b8ae93746f8e3037ea3543ab8160d974d7f5a1) · [Public transport](https://github.com/milandahal1000/3d-map-final/commit/25a0817ee592fa9aa6eb4ed9fa6993cadc1b4779) |

## Continuous valley map

The project includes 133,246 building footprints and 18 landmarks. The Python suite checks the three district polygons, playable land near Sundarijal, Changu Narayan and Nagarkot, the original terrain samples, street tile ranges and bilingual place index. The 57-test run passed 53 checks. Four comparisons require older local OpenStreetMap download caches.

Use `godot --headless --fixed-fps 60 --path godot --script ../tests/scene.gd -- --lalitpur --streets` for the integrated district, traffic and bridge checks. The district check exercises zooming around the pointer, dragging without flying, returning to full extent, map flights into the new districts, the Gimdi search and landing, and the existing southern walks.

## Previous Lalitpur District build

Godot 4.8 loaded 85,917 building footprints and 18 landmarks. The district and street checks passed together. They opened the district map, searched for Gimdi, landed there, visited all 12 new walks and returned to the old city. They checked floor contact, camera clearance, pedestrian activity, detailed road tiles, unloading of distant buildings and flight above 650 m relative to the old city origin. The street checks covered all 175 additional bridge decks, traffic signals and motorbike controls.

Run these commands from the project root after import.

```sh
godot --headless --fixed-fps 60 --path godot --script ../tests/scene.gd -- --lalitpur --streets
.venv/bin/python -m unittest tests.test_lalitpur tests.test_footpaths tests.test_bridges tests.test_markings tests.test_traffic
```

The 15 offline Python checks passed. The district checks compare the original city heights to the expanded grid, check the boundary, street joins and building IDs, and sample the walking, road and tree masks at each new start. The combined map contains 25,264 paths for pedestrians and 149,290 directed lane segments. Counts in earlier verification reports below describe those builds.

## Arched bridges, tyre sounds and traffic lights

The Godot 4.8 street checks loaded the full city. They tested both ends and the midpoint of all 142 additional decks, checked the walking collision height, and sampled 21 points along each route. All four vehicle types stopped before a red light and moved on green with a motorcycle queued behind them. The separate `tests/rider.gd` check covers independent throttle and manual braking. The audio test covered the engine and tyre loops, including rain, idling, mute and photo mode.

Run `godot --headless --fixed-fps 60 --path godot --script ../tests/scene.gd -- --streets` for those street checks and `godot --headless --path godot --script ../tests/engines.gd` for sound. With a graphical display, `godot --path godot --script ../tests/signals.gd` samples the three lamp colours at Jagati through a complete cycle and compares them to driver decisions. It passed in OpenGL compatibility mode on Intel Iris Xe.

## Street traffic and the Walk mode motorbike

A clean Godot 4.8 import loaded 72,151 buildings and 18 landmarks. The avatar, jump and city tests passed, along with 44 Python tests and Ruff. The scene tests cover traffic braking and resuming, photo mode, mounting, steering, accelerating, braking, reversing, switching cameras and jumping after dismounting.

The rider mounted at all 42 walk starts. All 42 had pedestrians nearby and 41 had vehicles. At Pashupatinath the closest eligible lane is 288 m from the start, outside the 235 m loading radius. The two maps contain 20,115 pedestrian paths and 105,915 directed lane segments. The simulation loads up to 22 pedestrians and 64 vehicles near the visitor.

These short samples used Intel Iris Xe on Linux with a 1280 × 720 window, VSync off and the 08:30 dry setting. Each ride started from rest after 20 warm-up frames and covered about 15 m in 2.5 seconds. Low uses 75% 3D resolution and disables shadows. Thamel and Kalimati averaged below 60 FPS even on Low.

| Ride | Medium FPS | Low FPS |
|---|---:|---:|
| Jagati | 57.0 | 96.9 |
| New Baneshwor | 43.8 | 70.5 |
| Thamel | 44.1 | 58.3 |
| Kalimati | 32.0 | 45.6 |
| Suryabinayak | 63.2 | 112.1 |

Both ZIPs passed CRC, checksum, file comparison and relative link checks. The extracted Linux player rendered Jagati. Under Wine the extracted Windows player rendered New Baneshwor at night and the standalone EXE rendered Kalimati. Wine warned about the SDR white level. Native Windows remains untested.

## Phase 16 windows, balconies and water tanks

- A fresh Godot 4.8 import loaded 69,494 buildings and 18 landmarks. The scene checks passed, including the height of the parapet above a terrace, the tank base and the street selected for projecting balconies. All 35 Python tests and Ruff passed.
- The build placed 1,349 tanks on detailed terraces and 19,742 in the outer districts. Roof clearance tests used an 80 cm radius, including around courtyard openings. A separate check matched all 19,742 district positions to horizontal roof triangles at the same height. The streamed building meshes retained their earlier checksum.
- The [new Swayambhunath view](../screenshots/step2.png) used the [earlier camera position](../screenshots/step1.png) and settings. The sample averaged 55.4 FPS on Medium at 1280 × 720. The 3.2 second samples are too short to infer a speed improvement. Street views covered timber screens, plaster and exposed brick, balconies, tanks and night lighting in rain.
- Both ZIPs passed CRC, SHA-256, file comparison and relative link checks. The extracted Linux player rendered Thamel and Swayambhunath on High. Under Wine, the Windows ZIP rendered Bhaktapur on High and the standalone EXE rendered Asan in rain at night. The EXE checksum passed. Wine reported an SDR white level warning. Native Windows remains untested.

On Linux with Intel Iris Xe, Medium at 1920 × 1043 averaged 59.2 FPS at Kasthamandap, 42.8 at Ratna Park, 47.6 at Thamel, 39.1 at Rani Pokhari and 35.8 at Swayambhunath. These 08:30 walking samples lasted 1.8 seconds after 20 warm-up frames. None reached the 60 FPS target.

## Valley data and building heights

The [Swayambhunath view](../screenshots/step1.png) uses Medium at 1280 × 720 on Intel Iris Xe with vertical sync disabled. A 3.2 second sample after 25 warm-up frames averaged 52.2 FPS, below the 60 FPS target. The terrain at the summit platform is 95.08 m above the map origin.

The app build logged 68 tagged heights, 10,503 tagged floor counts, 58,336 seeded estimates, 19 buildings with mapped parts, 567 special profiles and one height override across 69,494 distinct footprints. These counts describe the playable map. The [wider valley extract](../data/processed/valley-2015-04-01.json.gz) was built offline from 20 verified Overpass tiles for 1 April 2015. All 134,161 building records and 13,522 road segments have distinct IDs within their respective layers. This includes the Dharahara tower above its plinth. All 4,216 core and 65,196 district building IDs are present. The compressed archive expands to the same JSON as the local projection.

## Phase 15 roof tiles and masonry

- Godot 4.8 imported a fresh copy of the staged project and completed the scene tests with zero failures. All 30 Python tests and Ruff passed. The scene tests check roof scale across courtyards, shared wall and roof palettes, landmark textures across periods and the water at Sundhara.
- An audit of 5,123 detailed footprints found one consistent colour seed per building. The 501 streamed blocks contain 64,371 additional buildings. The new data preserved their positions, normals, wall coordinates and base colours. The compressed blocks grew by 2.75 MB.
- Compared 12 views from the same cameras before and after the change. Additional High views covered roofs, brickwork, lime and stone in sunlight and rain. On Low, a trip to Bhaktapur unloaded 146 blocks. Five sampled rooftop areas were pixel-identical on returning to the original viewpoint.
- Both ZIPs passed CRC and SHA-256 checks. The extracted Linux build rendered Kasthamandap on High and Thamel in rain. Under Wine, the Windows ZIP rendered Bhaktapur on High and the standalone EXE rendered Asan in rain at night. Wine reported an SDR white level warning. Native Windows remains untested.

Short Medium samples in Walk mode at 08:30 on Linux with Intel Iris Xe and a 1920 × 1043 viewport averaged 50.8 FPS at Kasthamandap, 44.5 at Ratna Park, 50.8 at Thamel, 42.0 at Rani Pokhari and 36.8 at Swayambhunath. Each sample lasted 1.8 seconds after 20 warm-up frames.

## Phase 14 light, wind and water

- Godot 4.8 imported a fresh copy of the staged project and ran the scene checks without warnings or errors. All 30 Python tests passed. Scene checks cover the lighting presets, the direction of the sun, rain and height fog, bank currents and the Bagmati bend. Click waves on Rani Pokhari stayed in place.
- In OpenGL, paired 1152 × 648 captures held the camera and animation time fixed. Switching ambient occlusion, shadow filtering, bloom and sunbeams independently changed the rendered pixels. The comparison views used Ratna Park for occlusion and sunbeams, Kasthamandap for shadows and Asan for bloom.
- Separate tests checked wind and rain in OpenGL and Vulkan. In OpenGL, pausing the wind produced identical frames. Rain softened against an opaque test wall and kept the same appearance against the sky. A 1600 × 900 run also covered the photo lens and split comparison with the sun behind a tree.
- Both ZIPs passed CRC and SHA-256 checks. The Linux ZIP rendered Ratna Park on High and Pashupatinath in rain. Under Wine, the Windows ZIP rendered the Nepali bridge walk in rain and the standalone EXE rendered Asan at night in rain. Wine reported an SDR white level warning. Native Windows remains untested.
- The project uses [Godot’s Compatibility renderer](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html). Sunbeams use a screen-space approximation of volumetric light scattering. The shader samples depth 14 times per pixel on Medium and 28 on High where shafts are visible. Shadows outside the frame are missing from this estimate.

These measurements used the follow camera on Medium at 08:30 with Intel Iris Xe on Linux. Godot reported a 1920 × 1043 viewport. Each average covers 1.8 seconds after 20 warm-up frames. These short samples exclude travel and loading.

| Walk | Average FPS |
|---|---:|
| Kasthamandap | 59.9 |
| Ratna Park | 43.8 |
| Thamel | 50.1 |
| Rani Pokhari | 39.7 |
| Swayambhunath | 38.4 |

A separate High preset run at 1280 × 720 averaged 48.6 FPS at Ratna Park, 64.5 FPS at Kasthamandap and 39.4 FPS at Rani Pokhari. The lower resolution limits direct comparisons with the Medium results.

## Phase 13 character and Walk controls

- All 30 Python tests passed. A clean Godot 4.8 import passed the scene checks. Each of the 36 stops showed the character with at least 3 m of camera clearance and retained the 1.65 m first-person view. The Swayambhunath start moved 3 m toward the stupa to clear the wall behind the character.
- The movement tests covered steering during a jump, landing at the Rani Pokhari bridge edge, holding Space, trying to jump again in midair and turning next to a wall. The existing walking routes, landmark selection and water clicks also passed.
- On an isolated Linux X11 display, keyboard and mouse events verified capture with G, mouse look, dragging, jumping with Space and both Alt states. The map, photo mode and window focus changes released and restored the cursor. Switching to Fly released it and hid the character.
- Both ZIPs passed integrity and SHA-256 checks. The extracted Linux player rendered Kasthamandap and Swayambhunath. Under Wine, the Windows ZIP rendered the Nepali bridge walk and the standalone EXE rendered Thamel. Wine logged an SDR white level warning. Native Windows input remains untested.

The following Linux measurements used the follow camera on Medium at 08:30 with Intel Iris Xe and a 1920 × 1043 viewport. Each sample covers 1.8 seconds after 20 warm-up frames at the start of the walk.

| Walk | Average FPS |
|---|---:|
| Kasthamandap | 71.5 |
| Ratna Park | 49.0 |
| Thamel | 57.5 |
| Rani Pokhari | 45.6 |
| Swayambhunath | 40.4 |

## Phase 12 parks, stone and water

The 36 morning stops on Medium had a median of **64.5 FPS** on Linux with Intel Iris Xe. The slowest average was 41.3 FPS at Swayambhunath. Godot 4.8 reported a 1920 × 1043 viewport for the 1920 × 1080 window request. Each measurement covers 1.8 seconds after 20 warm-up frames. Travel and loading are excluded. The scene loaded in 9.38 seconds. The highest counts were 596 draws, 2,682,596 primitives and 586 MiB of texture memory.

| View | Average FPS |
|---|---:|
| Rani Pokhari | 41.5 |
| Ratna Park | 47.2 |
| Tundikhel | 61.0 |
| Kamal Pokhari | 49.6 |
| Pashupatinath | 55.3 |
| Sundhara | 64.9 |

- All 30 Python tests passed. Rebuilding the foliage atlas, grass mask, stone clusters, relief texture and water index in a separate directory gave byte-identical results. All 12,038 stone clusters start on a dry cell adjacent to permanent water.
- A fresh import from the staged files passed the scene checks. The tests include clicks from the Rani Pokhari bridge, wave propagation and decay, downstream movement, bank boundaries, dry land, Bhaktapur ponds, Sundhara and the photo pause.
- In a fixed view of Rani Pokhari, switching off the reflection removed the reflected temple and bridge. Follow-up frames showed rings moving across the reflected trees. Day, night, monsoon and close ground views were inspected for texture and shadow artifacts.
- The extracted Linux player rendered the bridge walk, Kamal Pokhari, Tundikhel, Pashupatinath and Ratna Park. The extracted Windows player rendered the Rani Pokhari orbit, Ratna Park and a rainy Kamal Pokhari under Wine. Wine warned that it could not read the monitor's SDR white level. Native Windows and other GPUs remain untested.
- Both ZIPs passed CRC and checksum checks. They contain matching game packs, the map data and 35 working relative documentation links each.

A separate 1280 × 720 check from the Rani Pokhari bridge measured active click ripples over 2.3 seconds on Linux. Medium averaged 65.1 FPS dry and 59.1 FPS with full rain. Low averaged 98.2 FPS in rain. High averaged 47.9 FPS dry. The mirror widths were 368, 640 and 960 pixels on Low, Medium and High.

A first Linux bridge capture during simultaneous checks reported 16 FPS. The same packaged view alone reported 69 FPS. The Windows capture at rainy Kamal Pokhari reported 12 FPS during simultaneous checks and 22 FPS alone. These capture counters include startup. A follow-up used the same Windows executable under Wine with a temporary benchmark scene, 60 warm-up frames and 3.2 seconds per view. In full rain on Medium at 1280 × 720, Kamal Pokhari averaged 67.0 FPS, Rani Pokhari 67.0 FPS and Ratna Park 72.2 FPS.

## Phase 11 city coverage

The expanded map joins the Kathmandu municipal area and the Ring Road interior. The queries span the entire 60.476 km² outline. The 2015 source still has unmapped streets and buildings.

- The previous 49,907 records contained 49,877 distinct outlines. All of those outlines remain. The new map adds 19,618 records and 19,617 distinct outlines. The database contains 69,525 records across all visits. Removing 31 exact duplicates from the streamed geometry leaves 69,494 distinct footprints, including 113 in Bhaktapur.
- All 29 Python tests passed, including full comparisons against the cached dated extracts. A fresh Godot 4.8 import loaded 69,494 footprints and 18 landmarks. The scene checks verified the maximum height of 19 buildings assembled from 92 mapped parts, 21 pyramidal roofs, two domes, a low platform and an irregular temple. All 36 walk entries reached the ground. The simulated walker crossed the old Boudha map edge from Tusal and reached the riverside bridge approach at Pashupatinath.
- The regional walking mask measures 8,192 × 7,955 pixels, about 1.35 m per pixel. After blocking the exterior building outlines, the 13 district starts and the entries at Patan, Swayambhunath and Boudhanath shared the same connected area as Kasthamandap. This checks broad connectivity. It cannot establish access through every narrow alley or any real-world right of way.
- Graphical checks at the edges of the three connected heritage areas showed the regional minimap continuing across each boundary. The separate Bhaktapur map still clips at its edges.
- An independent run of `scripts/terrain.py` reproduced all 12 map files and both terrain files byte for byte. The Linux and Windows players had identical data packs. Both ZIPs passed CRC and SHA-256 checks. Each contained 38 files and 35 working relative links.
- At 1280 × 720, the extracted Linux player rendered all five new destinations. The Windows player rendered the Nepali information panel at Pashupatinath, the Kot Devi walk, the damage view at Boudhanath and the Nepali district map at Pulchowk. Wine reported an SDR white level warning. Native Windows remains untested.

On Linux with Intel Iris Xe, the 36 morning views on Medium had a median of 68.6 FPS. Kalimati had the lowest average at 58.7 FPS. The largest samples were 585 draws, 1,535,678 primitives and 573 MiB of texture memory. Godot reported a 1920 × 1043 viewport in a window requested at 1920 × 1080. Every stationary sample ran for 1.8 seconds after 20 warm-up frames. These figures exclude loading and travel.

| New walk | Average FPS |
|---|---:|
| Pulchowk | 76.6 |
| Tusal | 79.6 |
| Maitri Nagar | 88.6 |
| Kot Devi | 69.0 |
| Pashupatinath | 72.1 |

## Phase 10 market streets

The three market walks were sampled on Linux at 1920 × 1080 with Medium graphics and Intel Iris Xe. Each figure is the average over 1.8 seconds after 20 warm-up frames at the walk entrance. These measurements exclude loading and travel.

| Walk | Dry morning at 08:30 | Full rain at 20:00 |
|---|---:|---:|
| Asan | 89.3 FPS | 109.6 FPS |
| Indra Chowk | 90.1 FPS | 120.4 FPS |
| Thamel edge | 77.7 FPS | 92.8 FPS |

- A clean Godot import passed the scene checks. Each of the 24 signs has a single location. All 15 selected building edges face a street and avoid mapped shared walls. Both generators reproduced the sign texture and 3,778-triangle motorcycle byte for byte. All 27 Python tests passed with the cached map data.
- The scene checks verified 15 bike positions and headings. All 30 tyre contact points were within 1 cm of the modelled terrain. In Thamel, a walker stopped at the first bike’s collision box and walked down the lane past the rickshaw. The existing route from Durbar Square through Indra Chowk to Asan also passed.
- Both ZIPs passed CRC and SHA-256 checks. Each contained 38 files and 33 working relative links. At 1280 × 720, the extracted players rendered all three markets, English and Nepali information panels, rain, night lighting and the damage view. Shop lights dimmed during load shedding. The Windows player ran under Wine with an SDR white level warning. Native Windows remains untested.
- At 1280 × 720, the Linux player reported 19 FPS in Thamel while other rendering jobs were running. An isolated repeat gave 33 FPS with the same image. Both readings came 1.5 seconds after the scene loaded. To measure sustained performance, a temporary test pack opened the same scene at Thamel using the Linux release executable. After 20 warm-up frames, four consecutive 1.8-second samples averaged 86.5, 89.2, 86.2 and 86.8 FPS. The ZIP excludes the test pack.

## Phase 9 monsoon weather

With Rain at 100%, the 31 stops had a median average of 86.2 FPS at 08:30 on Medium. The lowest average was 68.3 FPS in Kalimati. The largest samples were 563 draws and 1,496,751 primitives. These are 1.8-second stationary samples after 20 warm-up frames on Linux at 1920 × 1080 with Intel Iris Xe. They exclude travel and loading.

- A clean Godot import passed the scene checks. These cover both presets, partial rain, sunlight, drop counts, surface wetness, retaining intensity through period and language changes, pausing for photos and metadata. All 27 Python tests passed with cached data.
- In the Linux player at 1280 × 720, a dry Kasthamandap walk produced a PNG identical to the Phase 8 release view. Separate OpenGL checks at Kal Bhairav and Asan showed the new ripples changing with the rain clock and holding steady when paused.
- At 1920 × 1080 on Linux, a mouse click selected 50% and the right arrow selected 55%. The Nepali shortcuts selected 0% and 100%. The rain clock paused during the split comparison and photo mode. During a night outage at 75%, F12 saved the exact captured frame with lens blur. The JSON recorded 75%, monsoon enabled, 20:00 and the outage.
- Both ZIPs passed CRC and SHA-256 checks. Each contained 38 files and 31 working relative links. At 1280 × 720, the extracted Linux player rendered the rain controls, the night walk at Asan, a split view at Dharahara and the Rani Pokhari bridge. The Windows player rendered Nepali controls, Kal Bhairav at night, photo mode at Dharahara and Bhaktapur on Low. Wine reported an SDR white level warning. Native Windows remains untested.

## Phase 8 rebuilt landmarks

- The clean Godot 4.8 import passed the scene checks. These cover the three views, model picking at both tower locations, the map marker, ground contact, the new podium and safe walking after a switch in photo mode. The historical walk along Yogbir Singh Marg and the Maju Dega wall check passed.
- All 27 Python tests passed with the cached map data. The checks include mesh bounds, finite geometry, triangle budgets and the projected separation of the towers. Regenerating the three new models and both historical Dharahara models reproduced the committed GLBs byte for byte. The reference check covered 250 distinct historical photos and two rebuilt photos.
- At 1920 × 1080 on Linux, mouse and keyboard checks selected both rebuilt landmarks, compared Kasthamandap with Before and Dharahara with After, and restored the camera. F12 saved a PNG identical to the captured frame. The JSON identified both rebuilt sites and the April map date. Pressing R in a local photo comparison rotated the reference and kept the selected period.
- Both ZIPs passed CRC and SHA-256 checks. Each contained 38 files and 31 working relative links. The extracted players rendered the new information panels, comparisons, Nepali controls and photo mode at 1280 × 720. Linux also rendered both Kasthamandap walk entries. Windows ran under Wine, which warned about the SDR white level. Native Windows remains untested.

At 1920 × 1080 on Linux with Medium graphics and Intel Iris Xe, the rebuilt morning views averaged 94.7 FPS at Kasthamandap and 76.6 FPS at Dharahara. As in Phase 7, each stationary sample covered 1.8 seconds after 20 warm-up frames.

## Phase 7 night lighting

The Linux benchmark ran all 31 default views on Medium at 1920 × 1080, once in the morning and once at night with electricity on. These are short stationary samples on Intel Iris Xe with the OpenGL compatibility renderer. Each average covers 1.8 seconds after 20 warm-up frames. Travel and startup can take longer.

| Local time | Slowest stop | Lowest average FPS | Median FPS | Max sampled draws | Max sampled primitives |
|---|---|---:|---:|---:|---:|
| 08:30 | Kalimati | 68.6 | 84.6 | 560 | 1,463,665 |
| 20:00 | Kalimati | 82.3 | 112.7 | 548 | 1,171,854 |

- A clean Godot import passed the scene checks, including morning and evening sun direction, partial lighting at dusk, both clock endpoints, English and Nepali controls, power restoration and both historical views. All 25 Python tests passed with the cached data.
- At Kal Bhairav on Linux, the windows went dark during load shedding and the butter lamps stayed on. A 1920 × 1080 photo with lens blur matched the clean preview byte for byte. The JSON recorded 20:00, the outage and the damage view. Closing the date comparison preserved the selected time and power setting.
- The extracted ZIPs passed CRC and SHA-256 checks. Each had 38 files and 30 working relative links. Both players rendered Asan, Kal Bhairav and photo mode at 1280 × 720. The Windows checks used Wine, which reported a warning about the SDR white level. Native Windows remains untested.

## Phase 6 photo mode

Both desktop ZIPs passed CRC and SHA-256 checks. Each contains the new guide, 38 files and 30 working relative links. The extracted Linux and Windows players rendered photo mode in English and Nepali. The Windows checks used Wine, which reported an SDR white level warning.

- A clean Godot 4.8 import passed the scene checks, including opening photo mode, pausing and resuming a tour, switching dates, restoring the camera, checking geographic coordinates and writing two independent PNG and JSON pairs. All 25 Python tests passed with the historical cache.
- Graphical checks ran at 1920 × 1080 on Linux and 1280 × 720 under Wine. The Wine interaction test used the release executable with a temporary test pack. The distributed pack starts the normal app. On both systems, F12 saved a PNG identical byte for byte to the hidden-interface view. The JSON dimensions and lens settings matched the shot. Reprojecting the saved Patan coordinates placed the camera within 0.22 m of its position in the model.
- The tests opened the file picker, supplied a local JPEG, moved the comparison divider, rotated the reference, returned to framing and reused the rotation. A PNG was supplied through the file drop event. The photo folder still contained only the original saved pair. Leaving photo mode restored the normal before/after comparison.
- A separate depth test used targets at 5, 30 and 150 m with Fast smoothing and 4× MSAA. The focused areas retained their original pixels and the other targets lost contrast. A zero blur setting left the image unchanged.

The coordinate check measures conversion within this model. It cannot verify historical building placement or ground elevations. Native Windows, clipboard integration and opening the system file manager remain unverified.

## Phase 5 performance baseline

All 31 default views averaged above 60 FPS on Medium in a 1920 × 1080 Linux run. Kalimati had the lowest average at 65.8 FPS. The median was 81.2 FPS. These short samples measure a stationary camera. Frame times vary during travel and startup.

## Reproduce the measurements

Use Godot 4.8 Standard. Keep the window focused and leave the controls untouched. The first benchmark repeats the Phase 4 sample, including four guided moves. The second and third measure all 36 stops on Medium at 08:30 and 20:00. The fourth measures the two rebuilt landmarks. The fifth measures all stops in full rain. The last two commands repeat the market samples. To check a subset, replace `all` with space-separated stop IDs such as `thamel boudha`.

```sh
godot --headless --path godot --import
godot --path godot --resolution 1920x1080 --fullscreen --script ../tests/performance.gd
godot --path godot --resolution 1920x1080 --fullscreen --script ../tests/performance.gd -- all
godot --path godot --resolution 1920x1080 --fullscreen --script ../tests/performance.gd -- night all
godot --path godot --resolution 1920x1080 --fullscreen --script ../tests/performance.gd -- rebuilt kasthamandap dharahara
godot --path godot --resolution 1920x1080 --fullscreen --script ../tests/performance.gd -- rain all
godot --path godot --resolution 1920x1080 --fullscreen --script ../tests/performance.gd -- asan indra_chowk thamel
godot --path godot --resolution 1920x1080 --fullscreen --script ../tests/performance.gd -- night rain asan indra_chowk thamel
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
