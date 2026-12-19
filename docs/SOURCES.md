# Sources for Kathmandu 2071

## Map and elevation

- Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The 1 April 2015 extracts include [the old city](../data/processed/osm.json), [the districts](../data/processed/extension.json), [the four heritage areas](../data/processed/valley.json) and [the boundary](../data/processed/boundary.json). See the [old city](osm.md), [district](extension.md) and [boundary](boundary.md) notes for transformations and coverage.
- [Copernicus DEM GLO-30](https://registry.opendata.aws/copernicus-dem/), tile [N27 E085](https://copernicus-dem-30m.s3.amazonaws.com/Copernicus_DSM_COG_10_N27_00_E085_00_DEM/Copernicus_DSM_COG_10_N27_00_E085_00_DEM.tif), accessed 18 December 2026. Reprojected, smoothed, locally flattened and resampled. [Copernicus terms](https://dataspace.copernicus.eu/explore-data/data-collections/copernicus-contributing-missions/collections-description/COP-DEM) apply. The providers bear no responsibility for this reconstruction.
- Terrain produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved.

## Heritage

The [walking stops](../godot/map/walks.json) list map references for the five old city street views. The [district stops](../godot/map/districts.json) credit the ways used for eight more street entries. The [landmark records](../data/landmarks/landmarks.json) link each site to historical sources and a photograph. The reference folders contain 252 entries for 250 distinct downloadable photographs. Some views include more than one temple. See each site's sources.txt for the date, author, source URL and license. Each displayed thumbnail retains its listed license. Source links open externally only when selected.

The Kal Bhairav model maps a crop of [Basantapur Kathmandu Nepal (65)](https://commons.wikimedia.org/wiki/File:Basantapur_Kathmandu_Nepal_(65)_(5119546168).jpg) by S Pakhrin, 24 July 2009, [CC BY 2.0](https://creativecommons.org/licenses/by/2.0/), onto the shrine. Other repeating textures are generated numerically. No Google Earth imagery ships with this app.

The [May 2015 Department of Archaeology inventory, p. 76](https://www.senat.fr/fileadmin/cru-1769414716/Europe_et_international/International/DRIP_Colloque_Rapport_final_NEPAL.pdf#page=76) informs the damage comparison. See also the [UNESCO account of work on the palace and tower](https://whc.unesco.org/document/180606#page=61) and [Sonda et al., §3.2](https://www.researchgate.net/publication/340091689_THE_RESTORATION_AND_SEISMIC_STRENGTHENING_OF_THE_EARTHQUAKE-DAMAGED_UNESCO_HERITAGE_PALACE_IN_KATHMANDU). More recent publications serve as historical documentation. No current building geometry was substituted for missing April 2015 footprints.

## Valley heritage evidence

The [four site notes](valley.md) identify the historical footprints, drawings, published dimensions and earthquake reports used for the new models. The visits add 59 dated photographs to the reference collection.

## Old city evidence

- For Rani Pokhari, compare [the island on 27 April 2015](https://commons.wikimedia.org/wiki/File:Earthquake_affected_temple_at_Ranipokhari.jpg), [the southwest view on 29 April](https://commons.wikimedia.org/wiki/File:Ranipokhari1.jpg) and [The Kathmandu Post on the restoration](https://kathmandupost.com/valley/2016/10/22/doa-takes-over-balgopaleshwor-restoration-project). The pre-quake photo log includes the bridge and Ghantaghar in the background.
- For Sundhara, [Republica](https://myrepublica.nagariknetwork.com/news/locals-recall-golden-era-of-sundhara) and [Onlinekhabar](https://english.onlinekhabar.com/sundhara-once-the-celebrated-monument-the-golden-spout-is-shrouded-in-apathy.html) describe the five spouts. The log identifies eight direct views and two surrounding views. Two more direct photographs by [Daniel Biays in 1977](https://www.flickr.com/photos/76336014@N05/53315463606/) and [Deejay2005 in 2005](https://www.flickr.com/photos/randomexpressions/37566220/) are linked only. Their images are excluded from the project and releases.
- [Nepali Times, February 2001, p. 16](https://himalaya.socanth.cam.ac.uk/collections/journals/nepalitimes/pdf/Nepali_Times_029.pdf#page=16) describes the old markets. See also [the Swiss reconnaissance report, photo 17](https://sgeb.ch/userdata/uploads/pdf/erkundungsmissionen/nepal-2015.pdf#page=37) and [a 2011 street photograph in the anniversary slideshow, p. 82](https://static1.squarespace.com/static/6154b1f95f870d1a358201ea/t/635abe7cbc4fe47402830cc5/1666891405182/2022%2B20th%2BAnniversary%2BSlideshow.pdf#page=82). These are context for the procedural scenery.
- The Kathmandu Post reported [Ratna Park’s renovation](https://kathmandupost.com/valley/2014/10/31/ratna-park-being-renovated) and [its reopening after the earthquake](https://kathmandupost.com/editorial/2015/08/11/space-and-the-city).

## Sunlight and power cuts

The [NOAA solar position equations](https://gml.noaa.gov/grad/solcalc/solareqns.PDF) give an approximate declination of 4.24° and an equation of time of −4.38 minutes at noon on 1 April 2015. At 85.3066° E and UTC+05:45, model solar noon is about 12:08 local time. Both date views use this April lighting for comparison.

[The Kathmandu Post, 3 April 2015](https://kathmandupost.com/money/2015/04/03/load-shedding-cut-by-an-hour-a-day) reports a change in the Nepal Electricity Authority’s power-cut schedule. The app lets you switch the simulated grid on and off yourself. Lamp locations, lighting levels and individual customers’ power status are estimates.

## Software

[Godot 4.8](https://godotengine.org/license/) is provided under the MIT license. The release includes the Godot license and third-party notices. Noto Sans, Noto Serif and Noto Sans Devanagari © 2022 The Noto Project Authors are distributed under the SIL Open Font License 1.1.
