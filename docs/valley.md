# Four Kathmandu Valley heritage visits

Press **M** and choose **Valley heritage**. Each pin opens a view of one detailed landmark and the streets around it. The Swayambhu district walk remains available on the Kathmandu & Patan map.

| Visit | Model | Footprints | Road segments | Mapped areas | Reference photos |
|---|---|---:|---:|---:|---:|
| Patan Durbar Square | Krishna Mandir | 457 | 55 | 32 | 16 |
| Bhaktapur Durbar Square | Vatsala Durga Temple | 113 | 89 | 49 | 16 |
| Swayambhunath | Main stupa | 91 | 30 | 9 | 15 |
| Boudhanath | Main stupa | 218 | 27 | 6 | 12 |

The table counts the detailed **480 × 480 m** squares only. Patan, Swayambhunath and Boudhanath replace 766 [district footprints](extension.md) with detailed models. The Bhaktapur square lies inside the larger street map. Across both playable areas, 72,183 records represent 72,151 distinct footprints.

## Bhaktapur street map

Press **M** and choose **Bhaktapur**. The Durbar Square pin opens an orbit around Vatsala Durga. The [six street walks](../godot/map/bhaktapur_walks.json) start on mapped roads at Siddha Pokhari, Taumadhi Square, Dattatreya Square, Kamal Binayak, Suryabinayak and Jagati. Select land on the map to fly overhead.

The [Bhaktapur extract](../data/processed/bhaktapur.json) covers **10.40 km²** from 10,400 to 14,400 m east and 2,300 to 4,900 m south of the project origin. This rectangular window includes surrounding streets and fields. It makes no claim to follow the municipal boundary. Kathmandu and Bhaktapur are separate walking areas. Only flight crosses the intervening terrain.

The 1 April 2015 Overpass tile at 85.38–85.50° E and 27.66–27.75° N contains 2,771 building records inside the frame, plus 572 road segments, 20 waterway segments, 337 mapped areas and 44 named places. The renderer merges one pair of identical building outlines and keeps all 113 detailed Durbar Square buildings. Fifteen more temples use estimated profiles. The remaining 2,642 footprints stream in surrounding blocks. Gaps in the original mapping are especially visible west and south of the old city. Buildings, heights, roof shapes and planting outside the detailed square are approximate.

The extractor retains eight Patan buildings tagged both `building=yes` and `building:part=yes`, including [Taleju](https://www.openstreetmap.org/way/120443289/history) and [Hari Shankar](https://www.openstreetmap.org/way/120443315/history). The individual roof and column outlines do not count as additional buildings. Fourteen buildings use mapped parts, including [Nyatapola](https://www.openstreetmap.org/way/85470341/history) at Bhaktapur. Its top roof reaches 30 m. An estimated support joins the gap from 19 to 26 m between tiers. Individual finishes, profile tapers and timber details are illustrative.

## Evidence and interpretation

The [landmark records](../data/landmarks/landmarks.json) include photo credits, coordinates and source links. **Before** shows 1 April 2015. **After** illustrates reported damage through May. The four new models have confidence B before and C after. See the [accuracy log](ACCURACY_LOG.md) for the grading scale.

### Krishna Mandir

The 19.67 m stone temple has 21 gilded pinnacles. Its proportions follow [Sudarshan Raj Tiwari’s study](https://www.kailashkut.com/wp-content/uploads/2016/05/krishnamandir.pdf). The 14.28 m plinth follows [the mapped footprint](https://www.openstreetmap.org/way/120443307) and the square’s orientation follows the [KVPT plan](https://danam.cats.uni-heidelberg.de/files/danam-cms/KVPT_Mission_Report_Apr_18_07.pdf#page=14). The temple remained standing. [Rohit Ranjitkar’s photograph of the emergency supports, figure 7](https://www.architecture-asia.com/Data/View/715), informs the braced version. The placement of the braces and the shape of Garuda are estimates.

### Vatsala Durga Temple

The April map labels [way 211081981](https://www.openstreetmap.org/way/211081981/history) “Radha Krishna”. [Version 2](https://www.openstreetmap.org/way/211081981/history/2) calls it Vatsala Temple. The [Gutschow and Joshi drawing](https://danam.cats.uni-heidelberg.de/files/75d38420-af20-11eb-be78-0242ac120006) and [site plan](https://danam.cats.uni-heidelberg.de/files/ecec9f6c-b4a0-11eb-be78-0242ac120006) place Vatsala beside the bell and the octagonal pavilion. The model keeps the April footprint centre, about 4 m south of the [DANAM BKT0100 point](https://danam.cats.uni-heidelberg.de/report/75171568-d049-4c63-9fce-ddf40dc4e157). The [Nepal conservation report](https://whc.unesco.org/document/165534#page=25) also describes a separate Yantra Vatsala near Siddhi Laxmi.

The 9.6 m stepped base, 15.7 m height and west stair alignment are estimates. The collapsed model retains the base, guardians and freestanding Taleju bell. See [Coningham et al., §3 and figure 28](https://durham-repository.worktribe.com/OutputFile/1405451) and [the west stairs on 2 May 2015](https://commons.wikimedia.org/wiki/File:After_earthquake_bhaktapur_33.jpg).

### Swayambhunath

The hilltop stupa follows [way 201223707](https://www.openstreetmap.org/way/201223707). The height of 30.78 m comes from the 101 ft figure in [Design For All, page 85](https://www.designforall.in/newslettermar2020.pdf#page=85). [Nepal’s assessment, Annex 8](https://whc.unesco.org/document/180606#page=156), records minor cracks in the dome. Their paths are illustrative. The model treats the main stupa separately from the surrounding shrines.

### Boudhanath

The [main stupa](https://www.openstreetmap.org/way/56688295) uses the [Department of Archaeology’s 43.45 m height](https://www.nara.accu.or.jp/img/dissemination/20th.pdf#page=20). [Nepal’s Annex 8](https://whc.unesco.org/document/180606#page=139) gives 43.25 m. The [EERI survey, figure 7-12](https://lfestorage.s3.us-east-2.amazonaws.com/images/2015_04_25_25_nepal/pdfs/Nepal-Gorkha-Earthquake-Report-Reduced.pdf#page=135), informs the dome cracks and the shift in tiers 9–11. The displacements, prayer flag layout and 49 m radius of the [wheel enclosure](https://www.openstreetmap.org/way/56688296) are approximate.

## Map data and rebuild

[Valley data](../data/processed/valley.json) uses the same Overpass query and **1 April 2015, 00:00 UTC** snapshot as the districts. Three existing queries cover Patan, Swayambhunath and Boudhanath. [Overpass API](https://overpass-api.de/) supplied the Bhaktapur query from 85.422° to 85.435° E and 27.666° to 27.678° N. The extractor clips roads and areas and retains whole buildings by representative point. It estimates heights for low temple platforms and uses traditional façades for generic blocks within 130 m of both Durbar Square landmarks. The original tags remain available.

Geometry uses local east and north metres from 85.3066° E, 27.7039° N in UTM zone 45N. Each `pin` gives east, north, yaw in degrees, model height and the source ID. The engine uses south-positive Z. Each `spawn` gives east, south and target height. Each `bounds` gives the northwest corner in east and south metres, width and depth.

Run these commands after the district extraction. Keep the raw responses in the local cache. The processed data and models are included for offline use.

```sh
.venv/bin/python scripts/city_data.py
.venv/bin/python scripts/valley.py
.venv/bin/python scripts/terrain.py
.venv/bin/python scripts/grass.py
.venv/bin/python scripts/surfaces.py
.venv/bin/python scripts/squares.py
.venv/bin/python scripts/stupas.py
.venv/bin/python -m unittest tests.test_terrain -v
```

Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright). The derived database is available under the [Open Database License 1.0](https://opendatacommons.org/licenses/odbl/1-0/).
