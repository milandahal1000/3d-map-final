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
