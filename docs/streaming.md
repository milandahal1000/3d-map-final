# Exploring a streamed valley

The start screen opens without creating the world. After you choose a starting place, the game loads its shared resources and builds the area around that stop. You can also open `main.tscn` directly in Godot to begin above Durbar Square.

## What follows the player

- The walker or the camera supplies the world position. Movement projects a second loading point up to 240 metres ahead. A map jump opens the landing area synchronously so the player has solid ground on arrival.
- Terrain, core buildings, collision walls, street decorations and district building meshes load in spatial cells. Distant cells leave the scene. The graphics preset sets the detailed terrain radius between 950 and 2,450 metres.
- Each map mask keeps one small overview and at most nine full-resolution pages. Neighbouring pages share an eight-pixel border on both sides. The shader uses the overview until the requested page is available. The six source layers use at most 60 texture layers in total.
- The traffic and footpath graphs retain their original row IDs. A small page cache follows links across cells. Spawn records, markings, signals, trees and bridge decks use local spatial indexes. NPC positions and interactions advance in physics time. The game uploads vehicle poses and animates walking skeletons once per rendered frame.
- The [modern overlay](modern.md) opens only while Modern is selected. Landmark models load on approach and release when their date changes or they leave the surrounding area.

The game keeps shared materials, a coarse horizon, navigation and place indexes, building and water masks, and some fixed market and utility objects in memory. Opening the map uses a valley overview with street lines for the visible area. These shared resources and nearby collision meshes still take time to initialise.

## Rebuilding the offline cache

The repository includes the generated files. These commands are for changes to the underlying GIS products or asset generators. Run them from the repository root with the project's Python environment, Blender and Godot 4.8.

```sh
.venv/bin/python scripts/stream_map.py
.venv/bin/python scripts/shop_windows.py
.tools/blender --background -t 2 --python-exit-code 1 --python scripts/valley_kit.py
.tools/godot --headless --path godot --import
.tools/godot --headless --path godot --script ../scripts/bake_cover.gd
.tools/godot --headless --path godot --script ../scripts/bake_blocks.gd
.venv/bin/python -m unittest discover -s tests -p test_stream.py
```

The cover baker reads the original map masks from the source tree. It runs before export. Runtime players read the baked files. Each indexed file starts with `KTM1` and a little-endian 32-bit directory offset. Each directory row contains two coordinates, payload offset, compressed byte count and uncompressed byte count. The fixed-width signal stop table is a separate array.
