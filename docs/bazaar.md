# Kathmandu bazaar at dusk

This standalone art test runs along a 100 m section of an invented market street. Forty shopfronts line the route, twenty on each side. Short returns beyond the camera stops close the view. The layout borrows the narrow frontage and stone paving from the lane reference, the mix of shop light and dusk from the street and square, and the roof silhouettes, flags and gold accents from the two stupa views.

It leaves the city's startup scene, map and gameplay untouched. The test viewer follows a constrained route. It does not simulate the main game's traffic, theft or collision systems.

## Run from the repository root

Open `godot/bazaar/street.tscn` and press **F6** in Godot 4.8. Alternatively, run the following commands. The import step is needed on a fresh checkout.

```sh
godot --headless --path godot --import
godot --path godot res://bazaar/street.tscn
```

| Input | Scene viewer |
|---|---|
| W / S | Move along the street |
| A / D | Move sideways inside the route |
| Mouse | Look around |
| C | Switch between the bike and eye-level views |
| R | Start or stop the automatic ride |
| 1 / 2 / 3 / 4 | Rider, stalls, lane and chowk camera positions |
| Esc | Close the scene |

## What changed visually

The baseline is the existing New Baneshwor road at dusk. The bazaar is a different location with a dedicated art kit. These images are unedited captures from Godot.

| Main city | Bazaar |
|---|---|
| ![New Baneshwor](../screenshots/bazaar/before.png) | ![Riding through the market](../screenshots/bazaar/ride.png) |
| ![Tea counter and textiles](../screenshots/bazaar/stalls.png) | ![Pedestrian view](../screenshots/bazaar/lane.png) |

![The market opens into a small chowk](../screenshots/bazaar/chowk.png)

## Kit and lighting

![Six combinations of the modular kit](../screenshots/bazaar/kit.png)

The [kit inventory, sources and regeneration steps](../scripts/bazaar/README.md) cover all 54 reusable meshes. Change the frontage widths, recesses, floor counts and sign assignments in [rows.gd](../godot/bazaar/rows.gd). The baker and renderer share the same origins, so signs, shutters, balcony types, planters and roofs can be reused independently.

The scene uses GL Compatibility, filmic tonemapping, a low warm directional light with shadows, ambient occlusion, mild glow and distance fog. A shared shader shades shop recesses and simulates pendant light. Soft additive patches carry that light onto the street. The brickwork uses triplanar colour, normal and roughness maps. The road retains triplanar colour and roughness. Its normal map is disabled on Compatibility after testing showed white bands on Intel graphics. SDFGI requires Forward+, so this scene keeps the existing renderer. Repeated parts use MultiMesh, imported mesh LODs, solid-core building occluders and distance limits on parked bikes and pedestrians.

## Models worth sourcing

All six shops, six upper floors and four roofs are present. The following list covers the simplified close-up models and the optional subjects from the references that are absent. The stupa is a small original neighbourhood chaitya. The full Boudhanath and Swayambhunath complexes belong to the main map.

| Priority | Source or replace | Current treatment |
|---|---|---|
| 1 | Newar carved windows, projecting bay, carved roof struts, door surrounds and eaves | Framed wood, geometric brackets and patterned lattice. Fine relief carving is missing. |
| 1 | Vendor and customer characters in local dress, with serving and browsing animations | Existing pedestrians walk short paths. There are no dedicated shopkeepers. |
| 1 | Tea kettles, glazed cups, sweets, fruit, wicker baskets, sacks, brass vessels, rolled and draped cloth, product labels | Low-poly merchandise. Repeated forms are visible at arm's length. |
| 2 | Marigold garlands, hanging plants, fabric flags and awning folds | Faceted flowers, simple leaves and static patterned fabric. |
| 2 | Chaitya ornament, prayer wheels, finial, stone carving and gilded metalwork | Stylised silhouette and original painted motifs. No survey-grade religious detailing. |
| 2 | Weathered transformer, insulators, cable junctions, switch boxes, meters, rooftop water tanks and aerials | Simplified fixtures and static cable bundles. |
| 2 | Local commuter motorcycles and scooters with detailed spoked wheels, drive chains, engine and suspension | One existing motorcycle model is repeated. The rider uses the project's helmet and a fictional plate. |
| 3 | Rigged street dog, market umbrella, handcart, cycle rickshaw and mature square trees | Optional street life and square props, absent from the test scene. |
| 3 | Fully furnished shop interiors, staircases, side lanes, painted shutters and aged side or rear walls | Front-facing shells suit the route. Behind-counter rooms and traversable interiors are absent. |

For replacements, prefer CC0 meshes with named parts, metric scale, +Y up and individual pivots. Record the source URL and licence for each.

## Rendered performance

Each run used 36 warm-up frames followed by 180 explicitly drawn frames over 100 m. FPS uses elapsed wall time with VSync disabled. Screenshot writes are outside the timed run. The main-city comparison uses High at dusk with its normal city simulation. The standalone scene runs its own pedestrians and rider. The results describe two different scenes and workloads.

Godot 4.8 stable ran on Linux with Mesa Intel Iris Xe graphics and an i5-1135G7. Both runs used GL Compatibility, X11, 1280 × 720 and 100% render scale. CPU frequency readings were around 400 MHz. Results apply to this machine under the observed load.

| Dusk route | Average FPS | Median frame | 95th percentile | Mean draw calls | Mean primitives |
|---|---:|---:|---:|---:|---:|
| New Baneshwor baseline | 13.96 | 68.64 ms | 88.08 ms | 148 | 166,118 |
| Bazaar | 8.38 | 118.99 ms | 140.99 ms | 106 | 118,817 |

The bazaar does not reach the 30 FPS target on this computer. Short profiling runs on the same stretch showed little change when disabling occlusion or shadows alone. The delivered scene retains both.

## Reproduce the checks

Run graphical tests on a real display. The commands below use the Linux X11 driver. Omit that option on other platforms.

```sh
godot --headless --path godot -s ../tests/bazaar_layout.gd -- --test
godot --path godot --display-driver x11 --audio-driver Dummy --disable-vsync --resolution 1280x720 -s ../tests/bazaar.gd -- --test --before
godot --path godot --display-driver x11 --audio-driver Dummy --disable-vsync --resolution 1280x720 -s ../tests/bazaar.gd -- --test
godot --path godot --display-driver x11 --audio-driver Dummy --disable-vsync --resolution 1280x720 -s ../tests/bazaar.gd -- --test --photos --before
godot --path godot --display-driver x11 --audio-driver Dummy --disable-vsync --resolution 1280x720 -s ../tests/bazaar.gd -- --test --photos
godot --path godot --display-driver x11 --audio-driver Dummy --disable-vsync --resolution 1440x960 -s ../tests/bazaar_kit.gd -- --test
```
