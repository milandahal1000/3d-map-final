# Kathmandu 2071

Walk or ride across **Kathmandu, Lalitpur and Bhaktapur** in one offline Godot world. Choose Asan, Patan or Bhaktapur, a time of day and a graphics preset. Choose April 2015 for the historical reconstruction or [Modern](docs/modern.md) for the rebuilt sites and 24,322 additional mapped buildings on the original street network.

![The start screen over Kathmandu Durbar Square](docs/start.png)

[Start the app](#start-the-app) · [Map coverage](#map-coverage) · [Screenshots](#screenshots) · [Run from source](#run-from-source)

![Sunbeams through the trees at Ratna Park, Rani Pokhari reflected in the water, river stones beside the Bagmati and streetlights in Asan during rain.](docs/nature.jpg)

## Map coverage

Press **M** to open one continuous map of **Kathmandu, Bhaktapur and Lalitpur districts**. It covers the city streets, the valleys between them and the rural hills. The reconstruction uses the 1 April 2015 district boundaries and street data. Buildings and roads are sparse in parts of the hills.

| Area | Mapped land | Surveyed building footprints | Tour stops |
|---|---:|---:|---:|
| [Kathmandu and Patan](docs/boundary.md) | 60.48 km² | 69,381 | 35 |
| [Lalitpur outside the existing map](docs/lalitpur.md) | 385.58 km² | 13,766 | 12 |
| [Bhaktapur city detail](docs/valley.md) | 10.40 km² | 2,770 | 7 |
| [Remaining Kathmandu and Bhaktapur districts](docs/valley-map.md) | 471.84 km² | 47,329 | — |
| **Total** | **928.29 km²** | **133,246** | **54** |

The playable historic map contains **133,069** of those footprints. Where a [road or sidewalk](screenshots/kalimati-setback.png) crossed a building, the game trims its footprint to the available land. It leaves out 177 sites with too little space for a building. On slopes, a foundation supports the first floor above the highest ground on the lot.

[![Kathmandu Valley and the district outlines](docs/valley-overview.png)](godot/map/valley_plan.png)

The connected city total includes the [2.97 km² old city](docs/osm.md) with 4,216 footprints. The detailed 480 × 480 m areas at Patan, Swayambhunath and Boudhanath replace 766 [district footprints](docs/extension.md). The 394.43 km² Lalitpur District overlaps 8.86 km² of the earlier map. The table counts that land once and rounds after summing. The 2015 map has gaps, especially in the southern hills.

### Find a destination

Use the mouse wheel or **+** and **−** to zoom. Drag to pan and choose **Fit map** to see all three districts again. The teal dot marks your location. Select a red pin or a gold search result to visit a tour stop. The search also covers 938 named places, with Nepali names where available.

Right-click a pin or a point on land to mark a destination. Close the map with **M**. The minimap indicates its bearing and straight-line distance. You choose the streets. Right-click the marker again or press **X** while travelling to clear it. It also clears within eight metres.

Click land inside any district or select a place name to fly there. Press **G** to land on nearby open ground. Try **Sundarijal** in Kathmandu, **Nagarkot** in Bhaktapur or **Gimdi** in southern Lalitpur.

## Start the app

Extract the entire ZIP. Keep the executable beside Kathmandu2071.pck. Open **Kathmandu2071.exe** on Windows x64 or **Kathmandu2071.x86_64** on Linux x64. On Linux, use `chmod +x Kathmandu2071.x86_64` if your archive manager removed the executable bit. The Windows executable is unsigned. Exploring the map works offline. Selecting a source link opens a browser.

Choose a starting place, era, light and graphics preset, then **Start riding** or **Explore on foot**. Press **Alt** to see all the controls while riding.

For the guided visit press **T**. For a quick comparison press **C** and drag the divider. Start a walk at Kasthamandap with **Home**, then **G**.

| Action | Controls |
|---|---|
| Fly / walk / orbit / tour | F / G / O / T |
| Move / move faster | WASD / hold Shift |
| Jump on foot | Space |
| Mount or dismount a motorbike in Walk mode | V |
| Accelerate / steer / brake / reverse | W / A and D / Space / hold S |
| Lift the front wheel once moving above 4 m/s | Hold Q, release to lower the wheel |
| Greet a nearby pedestrian on foot or apologise after an impact | E |
| Switch between historical and Modern views | Y |
| Set a waypoint / clear it | Right-click on the M map / X in the world |
| Mute or restore vehicle sounds | N |
| Look around | Move the mouse in Walk mode. With the cursor visible, drag with either button. Arrow keys also turn the view. |
| Show or hide the cursor while walking | Tap Alt |
| Switch between first person and the follow camera | Scroll up for first person, down to see the character |
| Fly down / up / change speed | Q / E / mouse wheel |
| Orbit around a site / zoom | Drag or A and D / wheel or W and S |
| Choose a site | Click a model or label, open the map with M, or use [ and ] |
| Make ripples | Left-click open water without dragging |
| Stop details and sources | I |
| Switch between Before and After | B |
| Show rebuilt landmarks / return to the previous 2015 view | R |
| Compare side by side | C, then drag or use the arrow keys |
| Photo mode / framing grid / save a photo | P / J / F12 |
| Hide interface / fullscreen | H / F11 |
| Close a panel / return to the square | Esc / Home |

Press **M** to search for a walk or landmark. Try **Asan** for the old city, **Taumadhi Square** for Nyatapola or **Dalchoki** for a ridge walk. Use **O** to orbit a destination, **G** for street level, **C** to compare dates or **I** for photographs and sources. The tour visits 54 stops.

Use the language button for Nepali. Open **Settings** for the time of day, rain, graphics, labels and credits.

### Ride a motorbike

Choose **Jagati** or **New Baneshwor** for a long stretch of road. At a landmark, press **G** to enter Walk mode. Face the direction you want to travel, stand on open ground and press **V**.

Hold **W** to accelerate, **Shift** for extra speed and **A** or **D** to steer. Release the throttle to coast. **Space** brakes to a stop. **S** slows the bike and then reverses. Use the mouse to look around and scroll up for first person. Tap **V** again to get off where you are. Changing stops or leaving Walk mode also puts the bike away.

### Collisions

If you walk, run or ride into a pedestrian, they fall in the direction of the impact. Higher speeds send them farther, until a wall, water or another vehicle stops them. They get up and rejoin their footpath.

Hitting a vehicle knocks you down. A moving driver stops for at least four seconds and waits for the way to clear. Your bike stays on its side at the crash site, even if you change stops. Follow the arrow and distance on foot or look for **Motorbike** on the map. Stand within 2.6 metres on open ground, face the direction you want to go and press **V** to pick it up and ride.

### Street traffic

The crowd rotates through 32 looks with different builds, hairstyles, hats, clothing and bags. People follow footpaths and sidewalks. Paths stop at the edge of drivable roads, including side streets. Look for pedestrians near Taumadhi Square and on the Rani Pokhari bridge. The app loads nearby people and vehicles as you move through the map.

Choose **Kalimati** or **New Baneshwor**, or **Jagati** in Bhaktapur. Hatchbacks, taxis, SUVs, pickups, microbuses, city buses, Safa tempos, motorcycles and scooters keep left on two-way streets. Two-wheelers also use narrower roads. Step into a lane and approaching drivers slow down. Step clear and they move on.

Listen for the different engine pitches as cars, taxis, microbuses and bikes accelerate. Tyres get louder with speed and on wet roads. Footsteps follow the walking animation. Press **E** near someone on foot to hear a greeting. Pedestrians can also warn you and respond to an apology. The voices use synthesised Nepali with captions in your chosen language. Press **N** or use **Settings → Sound** to mute voices, footsteps and vehicles together.

At **Jagati**, turn around to see the [junction behind the starting point](screenshots/jagati-signal.png). Watch vehicles stop behind the white bar on red. Zebra crossings appear on selected wider approaches with pavement on both sides. On amber, drivers stop if they have enough braking distance. Both directions briefly show red before the next green. Only NPC drivers obey the signals automatically. You control your bike’s speed and braking, including at red lights. At **New Baneshwor**, follow the dashed lane markings to the next set of lights. The signals also cycle at night.

Open **Settings** and choose **Night** to see headlights and brake lights. **Photo** and the side-by-side comparison hold the vehicles still. Traffic is illustrative in every period.

### Public transport

Try **Kalimati** and look for the blue bus-stop sign. Green city buses, white three-wheeled Safa tempos and striped microbuses pause at 48 mapped stops when their lanes pass them. City buses wait four seconds and smaller public vehicles wait two and a half. A queue or red light keeps them stopped longer. Vehicles pick up at the kerb side of their lane. People near the stop can wait on the pavement. The simulation removes a waiting passenger when a vehicle serves their stop. Routes have no fixed timetable.

Vehicle shapes and colours draw on [Clean Energy Nepal’s Kathmandu Valley public transport fact sheet](https://www.cen.org.np/uploads/doc/public-transportation-in-kv-maya-factsheet-4-60b9e4406ee31.pdf). Stop locations use the 1 April 2015 OpenStreetMap snapshot. The game moves each stop to a nearby through lane with room for the vehicle. Signs, fleet mix and route numbers are illustrative.

### Bridges

Follow the river at **Pashupatinath** to the arched footbridges. At [Bijeshowri Bridge](screenshots/bijeshowri-bridge.png), [traffic and lane markings](screenshots/bridge-traffic.png) follow the same curved deck you can walk or ride across. At road crossings, the upper deck has raised approaches and the street below remains open to vehicles. The arches and railings are illustrative. Rani Pokhari retains its separate 21-span landmark model.

### Phase 22 skybridges and crash recovery

Walk up the [stairs](screenshots/phase22-stairs.png) on either side of a pedestrian overpass. Use **W** as you would on a slope. Each flight has handrails and a rest landing. Concrete pillars support the deck at the top of each stairway and at intervals along longer spans. Three overpasses extend farther across the road to keep pillars clear of junctions and service lanes. The shortest measured gap under the overhead crossings was 6.92 metres.

![A city bus beneath a pedestrian overpass in a staged Godot view](screenshots/phase22-bus.png)

After a crash, follow the **Motorbike** marker on the map. When you reach the dropped bike, press **V** to pick it up and ride. See the [clearance checks and performance results](docs/VERIFICATION.md#phase-22-skybridges-and-crash-recovery).

### Phase 21 shopfronts and valley views

In **Kalimati**, walk past Sajha Stores on Medium or higher and look through the glass from both sides. The view shifts across shelves behind the counter. Try the same walk at night with the power on and off. These interiors give the windows depth, but you cannot enter them.

![Sajha Stores at night with a lit display and shelves visible through the door](screenshots/phase21-shop.png)

Look for [iron covers in patched asphalt](screenshots/phase21-road.png) and watch the wet metal catch the light in rain. From a high viewpoint at sunset, [distant ridges rise above the valley haze](screenshots/phase21-valley.png). The shop displays, covers and hillside colours are illustrative.

See the [ride measurements and test limits](docs/VERIFICATION.md#phase-21-shopfronts-and-valley-views).

### Phase 20 pedestrians and traffic

In **Kalimati**, watch people pass the shops. Pedestrians shift their weight, blink and glance at someone approaching. Their steps vary with their build and pace. Look for checked shirts, patterned kurtas, striped sweaters and different [faces and accessories](screenshots/phase20-crowd.png) across the 32 outfits.

![Two pedestrians passing Sajha Stores in a staged four-second walking preview](screenshots/phase20-walk.webp)

Watch a [taxi](screenshots/phase20-taxi.png) slow down at a signal. All nine NPC vehicle types now roll their wheels with the distance they travel and stop them when they brake to a halt. Cars have new grilles and light housings, and bike riders wear different helmet and jacket colours. The player still controls when to stop.

See the [ride measurements and test limits](docs/VERIFICATION.md#phase-20-pedestrians-and-traffic).

### Phase 19 street lighting

Press **M** and visit **Kalimati**. Open **Settings**, select **Night 20:00** and turn on **Monsoon**. Look along the kerb for pools of light, then turn towards [Sajha Stores](screenshots/phase19-shop.png) to see the strip light under its awning. Toggle **Load shedding** to compare the [powered street](screenshots/phase19-rain.png) with [the same view during an outage](screenshots/phase19-outage.png). Vehicle lights stay on.

Try **New Baneshwor** on Medium or higher. Walk towards the lamps to see their reflections shift with your viewpoint. In daylight, look near the feet of benches, at the bottom of walls and under vehicles for softer contact shadows.

![Streetlights reflected on a wet road in New Baneshwor](screenshots/phase19-road.png)

The new lamps and their positions are illustrative. See the [night ride results](docs/VERIFICATION.md#motorbike-frame-times) and [how nearby lighting works](docs/streaming.md#nearby-lighting).

### Phase 18 streets and shopfronts

In **Kalimati**, look for [Sajha Stores](screenshots/phase18-shop.png) behind the [bench and footpath](screenshots/phase18-seat.png). At dusk, turn up the rain to see water collect along the seams of patched asphalt. Look along the kerb for the slotted drains.

In [New Baneshwor](screenshots/phase18-road.png), follow the overhead cables past the marigold planters. The tea shops have urns and momo steamers, and the textile stalls display folded fabrics. The shops and street furniture are illustrative. Their placement follows mapped roads and buildings. Only nearby blocks load as you move.

![Motorbike and bus on a wet street in Kalimati at dusk](screenshots/phase18-dusk.png)

See the [Colab GPU and laptop measurements](docs/VERIFICATION.md#phase-18-on-google-colab-and-intel-iris-xe) for the three test rides.

### Phase 17 street detail and evening lighting

Try **Kalimati** around **18:30** with rain turned up. Ride past [lit windows](screenshots/kalimati-windows.png) and watch the curtains move against the room behind them as your viewpoint changes. Look for locking rails on the shop shutters and brass handles on the doors.

In third person, press **Space** to see the rear lamp brighten. The [rider’s helmet](screenshots/rider-visor.png) reflects the skyline, and rain darkens the jacket. Look through a [Safa tempo windscreen](screenshots/tempo-rain.png) for the steering wheel, driver and wiper arcs. The room and cabin details simulate depth through glass. They fade with distance and add no interiors to explore.

![Riding through Kalimati at dusk](screenshots/kalimati-ride.png)

### Phase 16 windows, balconies and water tanks

In **Thamel**, look above the shops for projecting balconies with metal rails, pastel plaster and windows with different frames and curtains. Fly just above the roofs to see parapets and ribbed water tanks. The tanks appear on selected flat concrete roofs, clear of courtyard openings.

Around **Asan** and **Durbar Square**, look for rows of broad timber lattice windows between narrower openings. Exposed shared walls have brick infill. At night, the frames and screens stay visible in front of the lit rooms.

### Phase 15 roof tiles and masonry

Fly over **Kasthamandap** to see the deep red tiles on its tiers and the mix of terracotta and brown on nearby houses. At **Thamel**, look down at the paler slabs on flat terraces. Walk closer to see individual bricks and the softer changes in colour on plaster and stone.

Each building keeps its palette when you leave and return. Individual tile colours blend together in the distance to reduce shimmer. The colours and patterns are estimates.

### Phase 14 light, wind and water

- At **Ratna Park**, set the clock to **06:30** in Settings. Look east through the trees for sunbeams between the branches. The same gusts move the instanced trees and grass. Increase **Rain** to strengthen the wind and thicken the haze in the valley.
- Follow the **Bagmati** at **Pashupatinath**. A flow map steers foam and ripples around bends and slows the current at the riverbank. The stones use height displacement and triplanar texturing. Temple masonry uses the same texture projections while keeping its original shape.
- Choose **Asan** and **Night**. Emissive windows, streetlights and butter lamps glow against the brickwork. Switch on **Load shedding** to see which lights stay on. Rain particles fade as they meet the paving and walls.

The sky provides image-based lighting and reflections. Filmic tone mapping balances bright roofs and shaded alleys. Height fog gathers on lower ground. Medium, High and Ultra add soft shadows, sunbeams and bloom.

### Phase 13 walking and jumping

Press **G** to walk in third person. The camera follows behind and moves closer near walls. Use **WASD** to move relative to the view. Hold **Shift** to run. Hold **Space** for a full jump, or release it early for a shorter hop. A press within 0.1 seconds of leaving a ledge or just before landing still counts. Holding Space through a landing won’t repeat the jump.

Walking blends into running as speed increases. After a fall longer than 0.13 seconds, the character bends at the knees to absorb the landing.

The character starts in an orange jacket. Launch the app with `-- --outfit=1` to wear a kurta. The other seeds are `0` for a shirt and trousers, `2` for the jacket and `3` for a sweater. The same seed keeps the outfit, hair and skin tone consistent across visits.

The cursor disappears when you enter Walk mode. Move the mouse to look around without hitting the screen edge. Tap **Alt** to show the cursor and click a landmark, water or a menu. Tap **Alt** again to resume mouse look. Opening the map or photo mode also releases the cursor.

### Phase 12 parks, stone and water

- Open **M** and choose **Rani Pokhari**. Look for the dome and arches in the water, then press **G** and turn sideways on the bridge. Tap **Alt** and click the water beyond the railing to send out a ripple. Nearby clicks make waves that cross each other.
- Walk through **Ratna Park** for branching trees, wind in the leaves and grass along the paths. **Tundikhel** has a wider view of the grass moving in patches.
- At **Pashupatinath**, follow the Bagmati footpath to see the stones on the bank. Raise **Rain** in **Settings** to see a wider, faster current. For a calmer reflection, visit **Kamal Pokhari**.
- Look closely at the joints between stones at **Sundhara**. The shallow water around the inner paving reflects the walls. Clicking the basin selects the landmark.

The nearest visible water surface reflects the scene. Distant water uses the sky colour. The **Models and effects** setting controls reflection resolution. A click starts a local four-second wave simulation. Clicking farther away moves the simulation to the new spot.

### Phase 11 city coverage

Press **M** and search for a neighbourhood walk. Try these routes on the connected map.

- Choose **Tusal** and follow Boudha Main Road east. After about 470 m, take the pedestrian lane on the left to the stupa. You can now walk across the former edge of the Boudhanath visit.
- At **Pashupatinath**, press **O** to see the two main roofs. Press **G** to return to the Bagmati footpath. Turn left to reach the bridge.
- Explore **Pulchowk** near Patan, **Maitri Nagar** in the west and **Kot Devi** in the southeast. Press **I** for directions and historical map links.

The earlier 60.48 km² map includes Patan Durbar Square, Boudhanath and Swayambhunath. The [district extension](docs/lalitpur.md) continues south from Patan.

### Phase 10 market streets

Press **M**, choose **Thamel edge** and walk south under the flags. Look for the rickshaw on the right and the grocery sign on the left. The boards show Nepali and English together. Try **Night 20:00** in **Settings**, then toggle **Load shedding** to see the shop lights go out.

At **Indra Chowk**, turn toward the textile and bead stalls. Follow Yogbir Singh Marg northeast to **Asan**, or choose Asan directly from the map. Walk around the parked motorbikes. Press **I** for notes about each market.

The 24 sign designs and 15 parked bikes are illustrative. The shop names are fictional. These details stay in place across the three comparison views.

### Phase 9 monsoon weather

Open **Settings** and drag **Rain** in 5% steps. You can also click the slider and use the arrow keys. **Dry season** returns to 0% and **Monsoon** sets 100%. The app starts dry. The percentage controls the strength of the effect and stays in place when you change dates, locations or time of day.

Try **G** at **Rani Pokhari** and look down beside the bridge for ripples. At **Asan**, set **Night 20:00** and look for streetlight reflections on the paving. Switch on **Load shedding** to see which lights go out.

Wind, waves, falling drops and rain ripples pause in photo mode and during a split comparison. The weather is illustrative. It does not reconstruct conditions on a specific day.

### Phase 8 rebuilt landmarks

Choose **Before** or **After**, then press **R** or click **Rebuilt**. Choose **Kasthamandap** or **Dharahara** under the title. Press **C** to compare the 2015 view on the left with the rebuilt site on the right. Drag the divider to see the new tower beside the remains of the old one. Press **C** to close the comparison and **R** to return to the 2015 view you chose.

Only these two sites change. The surrounding city stays on the 1 April 2015 map. Press **I** for a dated photo and sources. If you’re standing where the new tower’s platform would be, switching to Rebuilt moves you to its edge.

In photo mode, **R** also switches to the rebuilt sites. A saved shot’s JSON identifies both landmarks and the map date. While comparing a local photo, **R** rotates the photo.

### Phase 7 night lighting

In **Settings**, choose **Night 20:00** or move the clock in 15-minute steps from 00:00 to 23:45. Try 18:15 to see the lights come on at dusk. **Morning 08:30** returns to the starting light. Your clock setting stays in place when you switch dates, start the tour or take a photo.

Try the **Asan** walk or press **G** at **Kal Bhairav**. Turn **Load shedding** on to cut power to the old city streetlights and the lit windows across the map. The butter lamps stay lit. Turn it off to restore power. The switch stays set through daylight and affects the next night view. Lamp positions and the citywide outage are illustrative.

### Phase 6 photo mode

Press **P** to pause at your current position, including during a tour. Drag with the left mouse button to aim. Scroll to change the vertical field of view from 20° to 95°. Raise **Lens blur** above zero and adjust **Focus distance** to keep the subject sharp. **B** switches dates. **H** hides or restores the panel. Press **P** or **Esc** to resume with your original framing.

- **Save a shot.** Press **F12** or click **Save photo**. **Open folder** shows the clean PNG and matching JSON file. Each pair gets a new name. The files live in the photos folder inside the app’s user data directory.
- **Find the viewpoint.** **Copy coordinates** copies the virtual camera’s WGS84 latitude and longitude. The JSON also records estimated elevation in metres, heading clockwise from true north, pitch, field of view, focus distance, blur, image size, historical period, local scene hour, rain intensity (`rain_percent`) and load-shedding setting. The existing `monsoon` flag is true whenever rain is above 0%.
- **Compare a local photo.** Press **C** to select a JPEG or PNG, or drop one file onto the photo panel. Drag the divider or use the arrow keys. Press **R** to rotate a sideways reference. **C** or **Esc** returns to framing. Press **C** again to compare the new framing or choose **Change photo**.

Reference photos stay on your computer. The app keeps a preview in memory until you leave photo mode. It accepts files up to 32 MiB and 25 megapixels, with previews limited to 2,560 pixels on the long edge. Rotation affects only the preview. When sharing a saved view, include the OpenStreetMap attribution in its JSON and consult SOURCES.md for the credits.

### Graphics controls

Choose **Settings → Adjust graphics** to see the frame rate while changing the current view. Select a preset to reset all four options. The start screen defaults to Medium with automatic 3D resolution. Try Low if riding still feels uneven.

| Preset | 3D resolution | Edge smoothing | Shadows | Models and effects |
|---|---:|---|---|---|
| Low | 75% | Off | Off | Low |
| Medium | Auto 75–100% | Fast | 175 m | Medium |
| High | 100% | 4× MSAA | 310 m | High |
| Ultra | 100% | 4× MSAA | 425 m | Ultra |

**Auto** starts at 100% and adjusts the 3D image to target 30 FPS. It lowers resolution when several frames take too long and raises it after sustained faster rendering. The map, controls and text stay at window resolution. Auto returns to 100% for photo mode and split comparisons. Choose any percentage to lock the resolution. See the [motorbike ride tests](docs/VERIFICATION.md#motorbike-frame-times) for measured performance.

Fast smooths edges before the map and text are drawn. For sharper thin details, try **2×** or **4×**. **Models and effects** controls how quickly distant models simplify. Low skips ambient animals, bloom and sunbeams. High uses more depth samples for the sunbeams. Turn off shadows to disable both cast shadows and sunbeams.

### How the world loads

Terrain, buildings, sidewalks, street markings, bridges, street objects and detailed ground textures follow the player or camera. The game loads nearby collision geometry first, reads surrounding tiles in the background and releases distant areas as you travel. The overview, distant terrain, shared models, coverage masks and navigation indexes stay available. See [streaming and rebuild steps](docs/streaming.md).

## Historical limits

The old city has the most detail. Most surrounding districts use simple blocks. Nineteen structures use additional mapped storeys and roofs. A further 23 buildings have pyramidal roofs or domes based on map tags. Most heights, façades, colours and street details are estimates.

Sixteen landmarks show reported damage through May 2015. Kal Bhairav and Sundhara retain their original appearance because their condition is unverified. Compare the model with the dated photographs in each site panel. See the [accuracy notes](docs/ACCURACY_LOG.md) and [sources](docs/SOURCES.md).

## Screenshots

See the [measured startup, memory and frame rates](docs/VERIFICATION.md#streaming-build).

![Sunset ride with a destination marker](docs/rider.png)

![First-person riding in Asan](docs/cockpit.png)

![Walking through the market in Asan](docs/market.png)

![Day and night traffic in Kathmandu and Bhaktapur.](docs/traffic.jpg)

[Listen to the stereo engine test](docs/engines.mp3)

![Zebra crossings, stop lines and traffic lights in Kathmandu and Bhaktapur](docs/crossings.jpg)

### Walk mode

[![Riding in Jagati, Thamel and New Baneshwor](docs/motorbike.jpg)](docs/movement/motorbike.mp4)

[Watch the 14-second motorbike ride](docs/movement/motorbike.mp4)

![Walking, running and jumping in Kathmandu](docs/walk.jpg)

![Four seeded Walk mode outfits](docs/movement/step-3.jpg)

[Jump measurements, outfit previews and city frame rates](docs/movement/README.md)

### City streets and landmarks

![Kathmandu Durbar Square, Rani Pokhari at dusk, Pashupatinath Temple and a street lined with shops in Thamel.](docs/city.jpg)

[Market streets](docs/markets.jpg) · [Asan at night](docs/night.jpg) · [Monsoon rain](docs/monsoon.jpg) · [Rani Pokhari and its bridge](docs/old-core.png) · [Kamal Pokhari](docs/districts.png)

### Windows and terraces

![Thamel balconies, a rooftop water tank, timber screens in the old city and evening lights.](docs/buildings.jpg)

### Roof tiles and masonry

![Clay tiles at Kasthamandap, old city brick houses, flat terraces at Thamel and roofs around Bhaktapur Durbar Square.](docs/tiles.jpg)

### Bhaktapur

![Bhaktapur Durbar Square, Nyatapola at Taumadhi, the Dattatreya walk and Kamal Binayak Pond](docs/bhaktapur.jpg)

[Open the street map](docs/map-bhaktapur.jpg) · [Map data and historical limits](docs/valley.md)

### Valley heritage

![Krishna Mandir at Patan, Vatsala Durga Temple at Bhaktapur and the stupas of Swayambhunath and Boudhanath.](docs/valley.jpg)

[Photo mode at Boudhanath](docs/photo-mode.jpg) · [Durbar Square before and after the earthquakes](docs/comparison.png) · [Kasthamandap and Dharahara across three periods](docs/rebuilt.jpg)

## Run from source

From the project root on this laptop, run `.tools/godot --path godot`. On a fresh checkout, import first with `.tools/godot --headless --path godot --import`. You can also open the godot folder with Godot 4.8 Standard. The project includes the processed map, models and photographs. No account or online service is required.

```sh
godot --headless --path godot --import
godot --path godot
godot --headless --path godot --script ../tests/avatar.gd
godot --headless --path godot --script ../tests/engines.gd
godot --headless --fixed-fps 60 --path godot --script ../tests/eras.gd
godot --headless --fixed-fps 60 --path godot --script ../tests/scene.gd -- --lalitpur --streets
godot --headless --fixed-fps 60 --path godot --script ../tests/impacts.gd
godot --headless --fixed-fps 60 --path godot --script ../tests/transit.gd
godot --path godot --script ../tests/signals.gd
godot --path godot --script ../tests/vehicle_lights.gd
godot --path godot --script ../tests/streetscape.gd
godot --path godot --script ../tests/contact_shade.gd
godot --path godot --script ../tests/street_lighting.gd
godot --headless --fixed-fps 60 --path godot --script ../tests/jump.gd
godot --headless --fixed-fps 60 --path godot --script ../tests/scene.gd
```

Use `.tools/godot` in place of `godot` on the development machine. The renderer uses OpenGL compatibility mode. See [desktop checks and performance](docs/VERIFICATION.md) for the benchmark commands and results. Engine coordinates are metres, with X east, Y up and Z south. The reference origin is 85.3066° E, 27.7039° N at 1302.22 m in the processed terrain.

## Reproduce the map and models

[Open the Kathmandu asset notebook in Google Colab](https://colab.research.google.com/github/milandahal1000/3d-map-final/blob/main/notebooks/Kathmandu_Colab.ipynb) to regenerate the road, masonry and sky data, the Blender street kit and 32 crowd outfits. The [offline game](#run-from-source) already includes them. See the [build instructions](docs/streaming.md#street-and-sky-assets) and [weather screenshots and timings](docs/VERIFICATION.md#street-and-weather-comparison).

Compare the Swayambhunath view [after the height update](screenshots/step1.png) and [with the new façades](screenshots/step2.png). To reproduce the second view, run `godot --path godot --resolution 1280x720 --disable-vsync --script ../tests/render_step.gd` from the project root. The check reports the frame rate after warming up, then saves the screenshot.

The [wider valley dataset](data/processed/valley-2015-04-01.json.gz) contains **134,161 building records and 13,522 road segments** from 1 April 2015. Coordinates are local east and north metres. The dataset spans 85.20–85.50° E and 27.58–27.82° N. The app uses the [smaller playable areas](#map-coverage).

To rebuild the dataset, install the dependencies below and run `.venv/bin/python scripts/fetch_data.py`. It verifies the Copernicus GLO-30 tile, checks the historical Overpass responses and saves the projection as JSON and a compressed archive. Use `--offline` to reuse cached tiles. If a download fails, the extractor lists the missing areas in `data/raw/valley/2015-04-01.partial.json` and leaves the complete archive intact. Retry online to fill the gaps.

The terrain rises about 95 m from Durbar Square to Swayambhunath. The map uses tagged heights first, then floor counts. Where both are missing, it estimates 3–5 floors for traditional houses, 3–6 for mixed construction and 3–7 for modern concrete buildings. The same OSM ID gives the same estimate on each build. Small kiosks default to one floor. Shrines and mapped tiers use separate profiles.

The optional pipeline runs on Python 3.12. Map and terrain fetches cache downloads under data/raw. Keep those local. The reference logs list 250 distinct photographs from before 1 April 2015. The two rebuilt panels have separate photographs and credits in the landmark records. Two additional Sundhara photographs are linked for research only. Add `--fetch` to the references check to restore missing reference thumbnails.

```sh
uv venv --python 3.12
uv pip install -r scripts/requirements.txt
.venv/bin/python scripts/osm.py
.venv/bin/python scripts/boundary.py
.venv/bin/python scripts/city_data.py
.venv/bin/python scripts/lalitpur.py --extract
.venv/bin/python scripts/north.py --extract
.venv/bin/python scripts/bridges.py
.venv/bin/python scripts/traffic.py
.venv/bin/python scripts/valley.py
.venv/bin/python scripts/terrain.py
.venv/bin/python scripts/lalitpur.py
.venv/bin/python scripts/north.py
.venv/bin/python scripts/valley_map.py
.venv/bin/python scripts/footpaths.py
.venv/bin/python scripts/markings.py
.venv/bin/python scripts/transit_stops.py
.venv/bin/python scripts/foliage.py
.venv/bin/python scripts/grass.py
.venv/bin/python scripts/stones.py
.venv/bin/python scripts/surfaces.py
.venv/bin/python scripts/references.py
.venv/bin/python scripts/landmark_models.py
.venv/bin/python scripts/new_dharahara.py
.venv/bin/python scripts/rebuilt_kasthamandap.py
.venv/bin/python scripts/palace.py
.venv/bin/python scripts/old_core_models.py
.venv/bin/python scripts/squares.py
.venv/bin/python scripts/stupas.py
.venv/bin/python scripts/motorbike.py
.venv/bin/python scripts/vehicles.py
.venv/bin/python scripts/public_transport.py
.venv/bin/python scripts/engines.py
.venv/bin/python scripts/shop_signs.py
```

Finish with the [offline cache rebuild](docs/streaming.md#rebuilding-the-offline-cache) so the building setbacks, shop placements, terrain masks and footpaths match. Then run `.venv/bin/python -m unittest discover -s tests -v`.

The optional sign generator uses Pillow with libraqm to shape Devanagari. The project includes the finished signs. Terrain generation also updates the app copy of the landmark records. Python builds the landmark studies directly as textured glTF assets. Import the project again after regeneration. The source includes no Blender scenes. See [the original specification](Kathmandu_Pre2015_3D_Spec.md) for the broader project.

## Desktop exports

Install matching Godot 4.8 export templates. The local setup uses `export XDG_DATA_HOME="$PWD/.tools/share"` in a Bash shell for exports only. Run these commands from the project root.

```sh
mkdir -p build/linux build/windows
godot --headless --path godot --export-release Linux
godot --headless --path godot --export-release "Windows Desktop"
.venv/bin/python scripts/package.py
```

Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The releases include the underlying processed database, imagery credits and software notices.
