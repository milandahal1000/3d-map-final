# Modern view

Press Y to switch to a contemporary interpretation of the same valley. The modern
layer uses mapped footprints from December 2026 together with rebuilt Dharahara
and Kasthamandap. The road network, district masks, walks, and underlying buildings
remain the April 2015 reconstruction. This is a selective overlay. An OSM edit date
does not establish when a building was constructed.

The [Geofabrik Nepal extract](https://download.geofabrik.de/asia/nepal.html)
downloaded on 27 December 2026 contains data through 26 December. Map data
© [OpenStreetMap contributors](https://www.openstreetmap.org/copyright).
The derived building database in `godot/map/modern.json` and
`godot/map/modern_blocks.bin` is available under the
[Open Database License 1.0](https://opendatacommons.org/licenses/odbl/1-0/).
The files contain 24,322 buildings grouped into 4,104 independently compressed
blocks. Each directory entry holds minimum and maximum X and Z, byte offset,
compressed and raw sizes, and building count. Mesh layout follows scripts/region.py.

To refresh, save a Nepal extract as data/raw/modern.osm.pbf. In the project
Python environment, install osmium 4.4.0 alongside scripts/requirements.txt.
Run these from the repository root.

```sh
python scripts/modern.py --extract
python scripts/modern.py
```

The extractor projects closed building ways to the same local UTM origin.
The builder samples homes deterministically, favours tagged tall buildings and
excludes overlaps with the historical building, street and path layers. It also
reserves space at walk starts and around the hand-modelled monuments.
Untagged heights use estimates. A newer extract will change the count in the
inventory test. Check coverage and update the date, counts and attribution when
refreshing the layer.
