# Sources for Kathmandu 2071

## Map and elevation

- Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The 1 April 2015 extracts include [the old city](../data/processed/osm.json), [the districts](../data/processed/extension.json), [the four heritage areas](../data/processed/valley.json) and [the boundary](../data/processed/boundary.json). See the [old city](osm.md), [district](extension.md) and [boundary](boundary.md) notes for transformations and coverage.
- [Copernicus DEM GLO-30](https://registry.opendata.aws/copernicus-dem/), tile [N27 E085](https://copernicus-dem-30m.s3.amazonaws.com/Copernicus_DSM_COG_10_N27_00_E085_00_DEM/Copernicus_DSM_COG_10_N27_00_E085_00_DEM.tif), accessed 18 December 2026. Reprojected, smoothed, locally flattened and resampled. [Copernicus terms](https://dataspace.copernicus.eu/explore-data/data-collections/copernicus-contributing-missions/collections-description/COP-DEM) apply. The providers bear no responsibility for this reconstruction.
- Terrain produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved.

The district map uses the [combined boundary](boundary.md) and 17 historical Overpass extracts. The [district](extension.md) and [heritage](valley.md) notes explain how the 1 April 2015 outlines and building parts were processed. The timber screens, roof seams and masonry patterns are procedural. No later footprints were used to fill gaps.

## Vegetation, stone and water

The tree and grass placement uses the dated map features and land cover above. The blades, bark, leaf sprays, flowers, stone textures and paving relief are generated locally. The grass excludes building footprints. Stone clusters follow the edges of the dry-season water mask and avoid mapped buildings and roads. Their precise positions and sizes are estimates.

The water index uses the mapped ponds, channels and downstream directions, including a separate extension for Bhaktapur. The player renders reflections from the current 3D scene and generates wind waves, rain impacts and click ripples. There are no recorded water levels or flow measurements behind these effects.

## Heritage

The [walking stops](../godot/map/walks.json) list map references for the five old city street views. The [district stops](../godot/map/districts.json) credit the ways used for 13 more street entries. The [Bhaktapur walks](../godot/map/bhaktapur_walks.json) use the [Bhaktapur extract](../data/processed/bhaktapur.json) from the same April 2015 snapshot. The [landmark records](../data/landmarks/landmarks.json) link each site to historical sources and a photograph. The reference folders contain 252 entries for 250 distinct downloadable photographs. Some views include more than one temple. See each site's sources.txt for the date, author, source URL and license. Each displayed thumbnail retains its listed license. Source links open externally only when selected.

The Kal Bhairav model maps a crop of [Basantapur Kathmandu Nepal (65)](https://commons.wikimedia.org/wiki/File:Basantapur_Kathmandu_Nepal_(65)_(5119546168).jpg) by S Pakhrin, 24 July 2009, [CC BY 2.0](https://creativecommons.org/licenses/by/2.0/), onto the shrine. Other repeating textures are generated numerically. No Google Earth imagery ships with this app.

The [May 2015 Department of Archaeology inventory, p. 76](https://www.senat.fr/fileadmin/cru-1769414716/Europe_et_international/International/DRIP_Colloque_Rapport_final_NEPAL.pdf#page=76) informs the damage comparison. See also the [UNESCO account of work on the palace and tower](https://whc.unesco.org/document/180606#page=61) and [Sonda et al., §3.2](https://www.researchgate.net/publication/340091689_THE_RESTORATION_AND_SEISMIC_STRENGTHENING_OF_THE_EARTHQUAKE-DAMAGED_UNESCO_HERITAGE_PALACE_IN_KATHMANDU). More recent publications serve as historical documentation. No current building geometry was substituted for missing April 2015 footprints.

## Rebuilt landmarks

**Kasthamandap.** [The Himalayan Times](https://thehimalayantimes.com/nepal/president-bhandari-inaugurates-reconstructed-kashthamandap-temple) reported the inauguration on 4 April 2022. The model retains the [historical plan and dimensions](https://durham-repository.worktribe.com/OutputFile/1375477#page=3). The [committee drawings and porch](https://english.onlinekhabar.com/kasthamandap-reconstruction-progres.html), [April 2022 photographs](https://english.nepalpress.com/2022/04/04/reconstruction-of-kasthamandap-temple-damaged-in-2015-earthquake-completed/) and [Architecture Asia comparison](https://architecture-asia.com/Data/View/714) informed the galleries, roof supports and brick finish.

**Dharahara.** The [tower operator](https://dharahara.gov.np/) gives a height of 82 m including the pinnacle. The model uses that figure and [the operator’s exterior photograph](https://dharahara.gov.np/img/img/dharahara9.jpg). [Nagarik](https://nagariknews.nagariknetwork.com/economy/500121-1618371600.html) reported 79.9 m and a separation of about 10 m without specifying the endpoints. [Nepali Times](https://nepalitimes.com/towering-monument-to-2015-kje7jzz0) describes the new tower, the surviving stump and the opening to visitors. The memorial cover follows the general shape in [a photograph from August 2026](https://commons.wikimedia.org/wiki/File:Glass_enclosure_over_the_remains_of_old_Dharahara,_Kathmandu,_Nepal_%281%29.jpg).

The model uses the separation of two later map markers from © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The coordinates below are latitude and longitude in degrees.

| Marker | Version date | Latitude | Longitude |
|---|---|---:|---:|
| [Old tower, node 3498367331 v5](https://www.openstreetmap.org/node/3498367331/history/5) | 14 February 2024 | 27.7006092 | 85.3118687 |
| [New tower, node 11622074774 v4](https://www.openstreetmap.org/node/11622074774/history/4) | 28 January 2026 | 27.7005446 | 85.3121691 |

Projecting both points to UTM zone 45N gives a centre-to-centre offset of 29.53 m east and 7.56 m south. The old marker differs from the April 2015 footprint centre by about 8 m. Applying the offset to the footprint centre keeps the memorial on the original model’s base. The historical map extracts are unchanged.

**Rebuilt panel photos.** The two 500-pixel Wikimedia Commons thumbnails are separate from the historical reference collection. Both are distributed under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) with no edits to the downloaded thumbnails.

- [Kasthamandap 2023](https://commons.wikimedia.org/wiki/File:Kasthamandap_2023.jpg) by MiraclePotato, 7 March 2023.
- [Dharahara, Kathmandu, Nepal](https://commons.wikimedia.org/wiki/File:Dharahara,_Kathmandu,_Nepal.jpg) by Safalphotos, 25 November 2025.

## Valley heritage evidence

The [four site notes](valley.md) identify the historical footprints, drawings, published dimensions and earthquake reports used for the new models. The visits add 59 dated photographs to the reference collection.

## Old city evidence

- For Rani Pokhari, compare [the island on 27 April 2015](https://commons.wikimedia.org/wiki/File:Earthquake_affected_temple_at_Ranipokhari.jpg), [the southwest view on 29 April](https://commons.wikimedia.org/wiki/File:Ranipokhari1.jpg) and [The Kathmandu Post on the restoration](https://kathmandupost.com/valley/2016/10/22/doa-takes-over-balgopaleshwor-restoration-project). The pre-quake photo log includes the bridge and Ghantaghar in the background.
- For Sundhara, [Republica](https://myrepublica.nagariknetwork.com/news/locals-recall-golden-era-of-sundhara) and [Onlinekhabar](https://english.onlinekhabar.com/sundhara-once-the-celebrated-monument-the-golden-spout-is-shrouded-in-apathy.html) describe the five spouts. The log identifies eight direct views and two surrounding views. Two more direct photographs by [Daniel Biays in 1977](https://www.flickr.com/photos/76336014@N05/53315463606/) and [Deejay2005 in 2005](https://www.flickr.com/photos/randomexpressions/37566220/) are linked only. Their images are excluded from the project and releases.
- [Nepali Times, February 2001, p. 16](https://himalaya.socanth.cam.ac.uk/collections/journals/nepalitimes/pdf/Nepali_Times_029.pdf#page=16) describes the old markets. See also [the Swiss reconnaissance report, photo 17](https://sgeb.ch/userdata/uploads/pdf/erkundungsmissionen/nepal-2015.pdf#page=37) and [a 2011 street photograph in the anniversary slideshow, p. 82](https://static1.squarespace.com/static/6154b1f95f870d1a358201ea/t/635abe7cbc4fe47402830cc5/1666891405182/2022%2B20th%2BAnniversary%2BSlideshow.pdf#page=82). These are context for the procedural scenery.
- The Kathmandu Post reported [Ratna Park’s renovation](https://kathmandupost.com/valley/2014/10/31/ratna-park-being-renovated) and [its reopening after the earthquake](https://kathmandupost.com/editorial/2015/08/11/space-and-the-city).

## Market streets

The shopfronts use street-facing edges from the [April 2015 old city map](../data/processed/osm.json), © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The [walking stops](../godot/map/walks.json) identify the market areas and the rickshaw stand. The Thamel supermarket has a generic grocery sign. The names and emblems are fictional.

The sign generator draws the bilingual lettering with the included Noto Sans and Noto Sans Devanagari fonts. The emblems, shop displays, awnings and motorcycle are original procedural artwork. No shop photographs or commercial logos were copied. The motorcycle is a generic model shared by all the parked bikes.

## Sunlight and power cuts

The [NOAA solar position equations](https://gml.noaa.gov/grad/solcalc/solareqns.PDF) give an approximate declination of 4.24° and an equation of time of −4.38 minutes at noon on 1 April 2015. At 85.3066° E and UTC+05:45, model solar noon is about 12:08 local time. Both date views use this April lighting for comparison.

[The Kathmandu Post, 3 April 2015](https://kathmandupost.com/money/2015/04/03/load-shedding-cut-by-an-hour-a-day) reports a change in the Nepal Electricity Authority’s power-cut schedule. The app lets you switch the simulated grid on and off yourself. Lamp locations, lighting levels and individual customers’ power status are estimates.

## Software

[Godot 4.8](https://godotengine.org/license/) is provided under the MIT license. The release includes the Godot license and third-party notices. Noto Sans, Noto Serif and Noto Sans Devanagari © 2022 The Noto Project Authors are distributed under the SIL Open Font License 1.1.
