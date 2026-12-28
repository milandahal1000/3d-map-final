# Kathmandu City verification

## Playthrough

| Vehicle | Third person | First person |
|---|---|---|
| Bicycle | [Rider](../screenshots/view1-0.png) | [Handlebars](../screenshots/view1-1.png) |
| Motorbike | [Rider](../screenshots/view2-0.png) | [Instruments](../screenshots/view2-1.png) |
| Car | [Follow camera](../screenshots/view3-0.png) | [Right-hand-drive cockpit](../screenshots/view3-1.png) |

Additional captures show the [Swayambhunath opening](../screenshots/opening.png), [starting area](../screenshots/walk.png), [night rain](../screenshots/rain.png) and [interactive map](../screenshots/map.png). The view test takes screenshots on Auto. Map search and graphics controls are independent of movement.

## Automated checks

- The map audit decoded all 3,853 pages and checked finite values, offsets and arrays. It found no intersections between 744,802 wall segments and the tested street reserves. These use the half width of each driving corridor plus 42 cm and 82 cm from the center of each sidewalk route.
- The district build generated 117,742 directed traffic segments, 1,410 signal approaches and 45 elevated pedestrian crossings. The scene test checks stair access, clearance, mounting, braking, six vehicle views, a motorcycle crash and recovery, pedestrians, traffic phases, rain, search, waypoints and unloading.
- All 58 checks passed on the source and on the Linux and Windows resource packs in Godot 4.8 on Linux. The Linux binary also passed a startup check. The Windows executable requires a separate native test. The packaging script verifies the CRC of each ZIP entry.

## Riding performance

The final New Baneshwor sample used a 1280 × 720 window on an Intel Iris Xe with VSync disabled. The Low preset renders the 3D view at 68% per axis. The motorbike traveled 96.5 m in a 125-frame sample after warmup. The benchmark simulates four 60 Hz movement steps per rendered frame. Traffic continues in real time. The test exercises a fixed travel distance at different rendering speeds.

| Average FPS | Median frame | 95th percentile | Average draw calls |
|---:|---:|---:|---:|
| 39.23 | 21.42 ms | 37.67 ms | 39 |

Some frames exceeded the 33.3 ms budget. This result covers one daylight route. Higher presets, rain, other neighborhoods, and startup frames can be substantially slower. The computer reported around 400 MHz on each CPU core. Google Colab returned HTTP 503 for the T4 request, so no cloud GPU results are claimed.

To repeat, run the commands in the [project guide](../README.md) and launch the additional graphical test with the command below. It writes images to the local build folder.

```sh
mkdir -p build
godot --path godot --resolution 1280x720 --disable-vsync -s ../tests/views.gd -- --test
```
