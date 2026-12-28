# Kathmandu bazaar kit

The kit uses metres. Each bay is 5 m wide. Its local origin is at the threshold, +Y points up and +Z faces the street. Scale the parent along local X for a narrower or wider shop. Place the first residential floor at 3.5 m and subsequent floors at 3 m intervals. The roof sits on the final floor datum. Wire, flag and bulb strings have a 1 m span along X, with sockets at 0 and 1.

The 54 named meshes in `godot/bazaar/kit.glb` are laid out separately for inspection. Use the mesh names and local coordinates to assemble a building. The library's display transforms are discarded. The six upper-floor modules are facade details. Each takes a brick or plaster wall, separate window inserts and optional balcony. The shop signs share one atlas with the decorative patterns and fittings. The GLB stores display-space colour in the vertex colour channel and atlas coordinates in UV0. Apply `trim.gdshader` with `trim.png` in Godot.

| Part family | Variants |
|---|---|
| Ground floor | Tea house, cloth, fruit, sweets, metalware, spices |
| Upper floor | Bahal, ochre, jade, rose, timber, lime |
| Roof | Parapet, tiled gable, tiled hip, tank and aerial |
| Fittings | Four window inserts, iron and timber balcony, two awnings, 16 facade signs, six projecting signs |
| Street | Utility pole, wire bundle, flags, bulb string, planter, toran, paper notices, chaitya |

## Rebuild

The checked-in resources run offline. To generate a fresh copy from the repository root, install the dependencies in `scripts/requirements.txt`. Pillow needs libraqm to shape the Devanagari labels.

```sh
python scripts/bazaar/atlas.py
python scripts/bazaar/kit.py
godot --headless --path godot --import
```

## Sources

- [Poly Haven Stone Pavers](https://polyhaven.com/a/stone_pavers) supplies the street material.
- [Poly Haven Red Brick 03](https://polyhaven.com/a/red_brick_03) supplies the masonry material.
- Both sets use the original 1K JPEG diffuse, OpenGL normal and roughness maps under [CC0](https://polyhaven.com/license). The source URL pattern is `https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/{id}/{id}_{map}_1k.jpg` with `diff`, `nor_gl` and `rough`.
- All kit geometry, ornament, lettering and patterns were authored for this scene. Lettering uses the repository's [OFL fonts](../../godot/fonts/OFL.txt). The rider, pedestrians, motorbikes and sky use existing project assets. The five supplied screenshots guided the visual design and are excluded from the game files.
