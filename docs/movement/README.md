# Walk mode tests

## 1. Jump diagnosis at 1992bb8

![Held jump, short tap and running jump across a gap](step-1.jpg)

[Watch the baseline test](step-1.mp4) · Flat floor and 1.8 m gap, 60 physics ticks per second.

| Location in the original build | Finding |
|---|---|
| [main.gd, lines 529–537](https://github.com/milandahal1000/3d-map-final/blob/1992bb8/godot/main.gd#L529-L537) | Walk mode accepts the initial Space press. The release never reaches the controller. |
| [main.gd, lines 627–676](https://github.com/milandahal1000/3d-map-final/blob/1992bb8/godot/main.gd#L627-L676) | Physics runs at the engine default of 60 Hz. Walking at 2 m/s and running at 5 m/s both use the camera heading. |
| [walker.gd, lines 14–23](https://github.com/milandahal1000/3d-map-final/blob/1992bb8/godot/walker.gd#L14-L23) | A 1.79 m capsule with a 32 cm radius uses 32 cm floor snap and constant floor speed. The sphere cast on lines 53–55 protects the camera. |
| [walker.gd, lines 28–43](https://github.com/milandahal1000/3d-map-final/blob/1992bb8/godot/walker.gd#L28-L43) | Placement from main.gd lines 335 and 471 resets velocity at terrain height + 2 cm. Previous floor status can persist until motion. Jump sets 5.8 m/s only if the previous slide reported contact. There is no input buffer, coyote time or early release. |
| [walker.gd, lines 64–78](https://github.com/milandahal1000/3d-map-final/blob/1992bb8/godot/walker.gd#L64-L78) | Horizontal velocity changes instantly. Airborne gravity correctly uses 18 m/s² times delta on both arcs. Falling has no speed limit. The grounded branch pushes down at 3 m/s, including when stepping off edges. Floor detection uses slide contacts, with no height equality check or separate foot probe. The camera stores the last grounded height. |
| [city.gd, lines 245–257](https://github.com/milandahal1000/3d-map-final/blob/1992bb8/godot/city.gd#L245-L257) | Terrain and bridge floor triangles use static collision (lines 316–323 and 394–405). Water, podium and district limits also reject movement separately. Restoring both horizontal axes can stop travel along an edge while retaining contacts from the rejected position. |
| [pedestrian.gd, lines 251–298](https://github.com/milandahal1000/3d-map-final/blob/1992bb8/godot/pedestrian.gd#L251-L298) | The avatar consumes the reported floor flag. Its existing impact bend peaked at 6.4 cm three ticks after contact, with no distinct landing state, minimum fall duration or planted feet. |

On level ground, a four-tick tap and a held jump both peaked at **0.887 m** and landed on tick 38 (**0.633 s**). The first tick reduced launch speed to 5.5 m/s. A second press 50 ms before contact was lost. Walking off the ledge produced no automatic jump. The first unsupported velocity was −3 m/s. A jump press three ticks later was ignored and the fall reached −33 m/s after 100 ticks.

### Frame rates

Walk mode on Intel Iris Xe, Linux, OpenGL Compatibility, 1280 × 720 Medium, 08:30, dry weather, VSync off. Short samples in the city, separate from the fixed-rate test recordings. Target 60 FPS.

| Step | Kasthamandap | Thamel | Swayambhunath |
|---|---:|---:|---:|
| 1 · Baseline | 91.1 | 67.5 | 45.0 |
| 2 · Controller | 93.9 | 68.5 | 47.7 |
| 3 · Rig and clothing | 94.9 | 69.0 | 49.9 |
| 4 · Animation | 95.9 | 69.9 | 49.8 |

## 2. Controller on a flat floor, ledge and gap

![Held and early-release jumps at the apex, followed by a gap crossing](step-2.jpg)

[Watch the controller test](step-2.mp4) · [Tuning values](../../godot/walker.gd)

| Input | Peak above takeoff | Time until contact |
|---|---:|---:|
| Hold Space | 1.101 m | 0.550 s |
| Release after four ticks | 0.556 m | 0.350 s |
| Press 50 or 100 ms before landing | 1.101 m | 0.550 s |
| Run across a 1.8 m gap | 1.100 m | 0.550 s |
| Press 50 ms after leaving the ledge | 1.100 m | 0.533 s |
| Press 100 ms after leaving the ledge | 1.100 m | 0.517 s |

A late takeoff starts below the opposite ledge so the feet meet the platform sooner. Both grace windows accept six ticks at 60 Hz. Seven and eight ticks are rejected. The test also checks the 22 m/s fall limit, sliding along a blocked edge, holding Space through contact and resetting a queued jump on teleport.

The headless course produced the same jump heights and airtimes at simulated frame rates of 30, 60 and 144 FPS with physics fixed at 60 Hz.

The foot sphere sweeps to 3.5 cm below the soles. A walkable surface and a slide contact must agree before the controller accepts a landing. Gravity is 24 m/s² on ascent and 39.6 m/s² on descent. Ground steering responds immediately on tight corners.

Run the physics test and sample the same three city views with Godot 4.8 after importing the project.

```sh
godot --headless --fixed-fps 60 --path godot --script ../tests/jump.gd
godot --disable-vsync --resolution 1280x720 --path godot --script ../tests/performance.gd -- --walk kasthamandap thamel swayambhunath
```

## 3. Character and wardrobe

![Shirt and trousers, kurta and shawl, jacket and patterned sweater](step-3.jpg)

[Watch the turntable](step-3.mp4) · [Model](../../godot/pedestrian_model.gd) · [Rig tests](../../tests/avatar.gd)

The four original characters share a 13-bone skeleton. Elbow and knee weights bend the sleeves and trousers, and the shawl follows the left thigh. The body, top, trousers and shoes are separate meshes. The design is a stylised interpretation of everyday Kathmandu clothing.

| Seed | Outfit | Rest height | Triangles including clothing |
|---:|---|---:|---:|
| 0 | Rolled-sleeve shirt and trousers | 1.75 m | 3,870 |
| 1 | Kurta and shawl | 1.75 m | 4,230 |
| 2 | Hooded jacket, default | 1.74 m | 4,198 |
| 3 | Patterned sweater | 1.75 m | 3,854 |

The previous model used 9,136 triangles. Each seed also selects the hairstyle and skin tone. Run `godot --path godot -- --outfit=1` and press **G** to see the kurta. In code, `rig.dress(1)` changes only the clothes.

## 4. Movement and landing

![Idle, walk, run, jump start, airborne, fall and land on the gap course](step-4.jpg)

[Watch the gap crossing and quarter-speed landing](step-4.mp4) · [Animation settings](../../godot/pedestrian.gd)

The rig blends poses over 0.14 seconds. The walk and run stride mix follows speed between 2 and 5 m/s. The forward foot leads takeoff. During descent, the legs extend and the arms open for balance.

Only a descent longer than 0.13 seconds triggers the 0.20-second landing. The test measures a 12 cm hip drop on a standing landing, with both heels and toes on the ground. A short step down returns directly to locomotion. A buffered jump can interrupt the landing immediately.

The final build cleared 60 FPS in two of the three measured views. Swayambhunath still averaged 49.8 FPS on the test laptop. Its view drew about 2.82 million primitives, including the character. All four comparisons used Medium. A separate run at Swayambhunath reached 150.8 FPS on the existing Low preset, which renders at 75% resolution and disables shadows.

### Checking contact on the map

![The walker in Thamel and Kasthamandap, a jump at Kamal Pokhari and a landing at Rani Pokhari](../walk.jpg)

At Rani Pokhari the rendered causeway sits 15 cm above the pond's underlying terrain collision. A matching deck collider with a sloped west approach now supports the walker. The city test checks the starting height, landing near the railing, and walking from the deck to the bank and back.
