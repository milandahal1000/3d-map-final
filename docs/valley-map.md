# Kathmandu Valley

Press **M** for the continuous valley map. Scroll over a place to zoom into it, drag to move across district boundaries and use **Fit map** to return to the full extent. The panel also has zoom buttons. Click land to fly there and press **G** to walk nearby. The nearest open ground can differ from the point you clicked.

[Overview in English](valley-overview.png) · [नेपाली नक्सा](valley-overview-ne.png) · [Street detail in Bhaktapur](valley-zoom.png)

## Historical coverage

The three districts form a 928.29 km² polygon in the model’s projected coordinate system. Kathmandu and Bhaktapur add 471.84 km² beyond the earlier city, Ring Road, Bhaktapur centre and [Lalitpur](lalitpur.md) layers. The added area contributes 47,329 building footprints, 4,948 road sections and 301 named places. The original 54 tour stops remain available in the same list. A named place can have several historical map entries.

The [boundary file](../data/processed/north_boundary.json) records [Kathmandu relation 4583247, version 7](https://www.openstreetmap.org/relation/4583247/history/7) and [Bhaktapur relation 4583251, version 6](https://www.openstreetmap.org/relation/4583251/history/6). These boundaries, roads, place names, watercourses and buildings come from the **1 April 2015** OpenStreetMap snapshot. © OpenStreetMap contributors, [ODbL 1.0](https://www.openstreetmap.org/copyright). The terrain and shaded relief use the project's Copernicus GLO-30 elevation source. The survey is incomplete, particularly in the hills. Road widths, trees and most building heights are estimates.

## Regeneration

The checked-in assets work offline. The optional [pipeline](../README.md) needs the earlier city and Lalitpur data, plus the archived valley footprints. Run these steps from the repository root after preparing those layers.

1. Run `.venv/bin/python scripts/north.py --extract` to retrieve the dated boundaries and eleven historical tiles. The importer preserves direction and access tags, reuses footprints from the valley archive and clips the extra land around existing areas.
2. Run `.venv/bin/python scripts/north.py` to extend the elevation grid, bake the building blocks and trees and create street tiles that can cross district boundaries. The central height samples are shared with the existing grid.
3. Run `.venv/bin/python scripts/valley_map.py` to draw the overview and index vector road and river segments for close zooms. The search index covers all four source layers.
4. Rebuild bridges, traffic, footpaths and markings in that order. Import the Godot project again.
