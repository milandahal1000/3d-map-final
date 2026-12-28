extends SceneTree

var failures := 0


func check(ok, message):
	if not ok:
		push_error(message)
		failures += 1


func key(code, pressed):
	var event = InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func click(pos):
	for value in [true, false]:
		var e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = pos
		e.pressed = value
		root.push_input(e, true)


func wheel(button):
	var event = InputEventMouseButton.new()
	event.position = root.get_visible_rect().size * .5
	event.button_index = button
	event.pressed = true
	root.push_input(event, true)


func aim_walk(game, target):
	var offset = game.walker.position - target
	game.camera.rotation.y = atan2(offset.x, offset.z)


func check_traffic(game):
	key(KEY_N, true)
	key(KEY_N, false)
	check(game.engines.muted, "N mutes traffic and the rider")
	key(KEY_N, true)
	key(KEY_N, false)
	check(not game.engines.muted, "N restores engine sounds")
	var traffic = game.city.traffic
	var fleet = {}
	for stop in ["kalimati", "jagati"]:
		game.visit(stop)
		await physics_frame
		await physics_frame
		var here = Vector2(game.walker.position.x, game.walker.position.z)
		var count = traffic.vehicles.size()
		check(count > 0 and count <= traffic.LIMIT, stop + " streams local traffic")
		var contacts = game.city.contacts
		var drawn = contacts.multimesh.visible_instance_count
		check(drawn > 0 and drawn <= count + game.city.crowd.LIMIT, stop + " batches nearby contact shadows")
		check(contacts.count == 0 and contacts.layers == game.city.HIDE_FROM_MIRROR,
				"contact buffer resets after submission and stays out of water reflections")
		if not count:
			continue
		for car in traffic.vehicles:
			fleet[car.kind] = true
			check(car.point.distance_to(here) < traffic.RANGE + 25., stop + " clears distant drivers")
			var pose = traffic.road_pose(car)
			var ground = traffic.road_height(car, car.point)
			check(absf(pose.origin.y - ground) < .2 and pose.basis.y.y > .8, "vehicle follows road surface")
		var pedestrian = game.city.crowd.walkers.filter(func(w): return w.active).front()
		var foot = pedestrian.actor.position
		# The nearest driver may be waiting at a light or held after an impact.
		var starts = traffic.vehicles.map(func(car): return car.point)
		game.photo.open()
		await physics_frame
		await physics_frame
		check(traffic.vehicles.map(func(car): return car.point) == starts
				and pedestrian.actor.position == foot, "photo holds street activity")
		game.hud.close()
		await physics_frame
		await physics_frame
		check(traffic.vehicles.map(func(car): return car.point) != starts, "returning to the street resumes traffic")
		check(pedestrian.actor.position != foot, "pedestrian resumes walking")
	check(fleet.size() == traffic.MODELS.size(), "varied traffic on major roads")

	# Stand in a straight lane in front of one driver, then step to the side.
	for car in traffic.vehicles:
		if car.point.distance_to(traffic.destination(car.lane)) < 48.:
			continue
		var front = car.point + car.forward * 20.
		var position = Vector3(front.x, traffic.road_height(car, front), front.y)
		traffic.vehicles.assign([car])
		traffic.last = front
		traffic.refill = 10.
		traffic.think = 0.
		for tick in 360:
			traffic.advance(1. / 60., position, true)
		var gap = (front - car.point).dot(car.forward) - traffic.HALF_LENGTH[car.kind]
		check(car.speed < .1 and gap > 1. and gap < 2., "driver brakes before the walker")
		position += Vector3(-car.forward.y, 0., car.forward.x) * 4.
		for tick in 150:
			traffic.advance(1. / 60., position, true)
		check((car.point - front).dot(car.forward) > 0., "driver pulls away when the lane is clear")
		return
	check(false, "missing straight lane for brake test")


func check_bridges(city):
	var decks = JSON.parse_string(FileAccess.get_file_as_string("res://map/bridges.json"))
	check(city.bridges.decks.size() == decks.size(), "every bridge is indexed")
	check(city.bridges.active.size() < decks.size(), "distant decks unloaded")
	var space = city.get_world_3d().direct_space_state
	for span in decks.size():
		var deck = decks[span]
		var path = city.bridges.span_path(deck)
		city.bridges.stream(path.sample_baked(path.get_baked_length() * .5))
		check(city.bridges.active.has(span), deck.id + " streamed deck")
		if deck.under:
			var zone = city.bridges.clearance_zone(deck)
			for step in 17:
				var p = path.sample_baked(lerpf(zone.x, zone.y, step / 16.))
				var ground = city.terrain_height(p.x, p.y)
				var lower = city.height_at(p.x, p.y, true)
				check(absf(lower - ground) < .05, deck.id + " wheels remain on lower street")
				check(city.height_at(p.x, p.y) - ground > 5.75, deck.id + " vehicle clearance under vault")
				check(absf(city.nearby_height(Vector3(p.x, ground, p.y)) - ground) < .05,
					deck.id + " player remains below overpass")
		for index in [0, path.point_count - 1]:
			var end = path.get_point_position(index)
			var elevated = deck.get("raised", [false, false])[0 if index == 0 else 1]
			var level = city.terrain_height(end.x, end.y) + (city.bridges.CLEARANCE if elevated else 0.)
			check(absf(city.height_at(end.x, end.y) - level) < .04, deck.id + " meets adjoining surface")
		var mid = path.sample_baked(path.get_baked_length() * .5)
		var y = city.height_at(mid.x, mid.y)
		check(y > city.terrain_height(mid.x, mid.y) + .04, deck.id + " rises at midpoint")
		var top = Vector3(mid.x, y, mid.y)
		var ray = PhysicsRayQueryParameters3D.create(top + Vector3.UP * .2, top - Vector3.UP * .2, 1)
		var hit = space.intersect_ray(ray)
		check(hit and absf(hit.position.y - y) < .025, deck.id + " walking surface matches traffic")
		for i in 21:
			var p = path.sample_baked(path.get_baked_length() * i / 20.)
			check(not city.blocked(p), deck.id + " continuous crossing")


func check_signals(city):
	var traffic = city.traffic
	var signals = traffic.signals
	var stops = signals.stops
	check(stops.size() > 9000, "connected lanes at signal-controlled junctions")
	for lane in stops:
		var bar = stops[lane]
		var row = traffic.lanes.row(lane)
		var start = Vector2(row.x, row.y)
		var end = traffic.destination(lane)
		var dir = start.direction_to(end)
		if row.z < 6. or start.distance_to(end) - bar.x < 24.:
			continue
		var line = end - dir * bar.x
		city.markings.stream(line)
		check(not city.markings.active.is_empty(), "road markings near the signal")
		var focus = Vector3(line.x, 0, line.y)
		for kind in traffic.MODELS.size():
			var car = traffic.Driver.new()
			car.kind = kind
			car.point = line - dir * 20.
			car.forward = dir
			car.lane = lane
			car.speed = row.z
			car.pace = 1.
			traffic.vehicles.assign([car])
			var follower = traffic.Driver.new()
			follower.kind = traffic.BIKE
			follower.point = car.point - dir * (traffic.HALF_LENGTH[kind] + traffic.HALF_LENGTH[follower.kind] + 2.)
			follower.forward = dir
			follower.lane = lane
			follower.speed = row.z
			follower.pace = 1.
			traffic.vehicles.append(follower)
			traffic.last = line
			traffic.refill = 20.
			traffic.think = 0.
			signals.clock = signals.HALF - bar.y
			var travel = 0.
			for tick in 360:
				traffic.advance(1. / 60., focus, false)
				travel += car.speed / 60.
			var expected = fposmod(travel / (TAU * traffic.WHEEL_RADIUS[kind]), 1.)
			check(is_equal_approx(car.turns, expected), "vehicle %d rolls through braking" % kind)
			var gap = (line - car.point).dot(dir) - traffic.HALF_LENGTH[kind]
			check(car.speed < .1 and gap > 0. and gap < 1., "vehicle %d stops before crossing" % kind)
			var space = (car.point - follower.point).dot(dir) - traffic.HALF_LENGTH[kind] - traffic.HALF_LENGTH[traffic.BIKE]
			check(space > .8 and follower.speed < .1,
				"bike behind vehicle %d has %.2f m of space at %.2f m/s" % [kind, space, follower.speed])
			var stopped = car.turns
			for tick in 30:
				traffic.advance(1. / 60., focus, false)
			check(car.turns == stopped, "vehicle %d keeps wheels still at red" % kind)
			signals.clock = -bar.y
			for tick in 150:
				traffic.advance(1. / 60., focus, false)
			check((car.point - line).dot(dir) + traffic.HALF_LENGTH[kind] > 4., "vehicle %d pulls away on green" % kind)
			check(car.turns != stopped, "vehicle %d rolls again on green" % kind)
			check(follower.speed > 1., "queue starts on green")
		signals.clock = signals.HALF - .5 - bar.y
		check(signals.must_stop(bar.y, 1., 0.) and signals.must_stop(bar.y + signals.HALF, 1., 0.),
			"both approaches wait through all-red")
		signals.clock = signals.GREEN + 1. - bar.y
		check(signals.must_stop(bar.y, 15., 8.) and not signals.must_stop(bar.y, 1., 8.), "amber braking distance")
		return
	check(false, "missing signal test lane")


func check_motorbike(game):
	var body = game.walker
	var bike = body.bike
	game.home()
	key(KEY_V, true)
	key(KEY_V, false)
	check(not bike.visible, "V is exclusive to Walk mode")
	game.visit("tundikhel")
	for i in 5:
		await physics_frame
	game.hud.panel("map")
	key(KEY_V, true)
	key(KEY_V, false)
	game.hud.close()
	check(not bike.visible, "map ignores V")
	key(KEY_V, true)
	key(KEY_V, false)
	check(bike.is_visible_in_tree() and body.avatar.state == body.avatar.State.RIDE, "V mounts the motorbike")
	check(body.avatar.rig.get_node("Helmet").is_visible_in_tree(), "rider wears a helmet")
	check(not bike.fits(game.city, Vector3(870, 0, -420), 0.), "bike cannot enter Rani Pokhari")
	check("dismount" in game.hud.tips.text, "riding controls")
	var start = body.position
	var yaw = game.camera.rotation.y
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	for tick in 135:
		if tick == 93:
			key(KEY_Q, true)
		await physics_frame
	key(KEY_Q, false)
	check(body.position.distance_to(start) > 11. and bike.speed > bike.CRUISE, "Shift accelerates past cruising speed")
	check(bike.spin != 0., "wheels turn")
	check(bike.lift > .9 and bike.best > 2., "lift at speed and track wheelie distance")
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	key(KEY_A, true)
	for tick in 14:
		await physics_frame
	key(KEY_A, false)
	check(game.camera.rotation.y > yaw + .1 and body.avatar.rotation.z > .1, "camera and rider turn left")
	key(KEY_SPACE, true)
	for tick in 70:
		await physics_frame
		check(body.grounded, "braking never jumps")
	key(KEY_SPACE, false)
	check(bike.speed == 0., "Space stops the bike")
	var stopped = body.position
	key(KEY_S, true)
	for tick in 48:
		await physics_frame
	key(KEY_S, false)
	check((body.position - stopped).dot(body.avatar.basis.z) > 1., "S reverses")
	wheel(MOUSE_BUTTON_WHEEL_UP)
	check(body.first_person and not bike.is_visible_in_tree(), "first person hides rider and bike")
	check(body.cockpit.visible and body.cockpit.needle != null, "live instruments in first person")
	wheel(MOUSE_BUTTON_WHEEL_DOWN)
	key(KEY_V, true)
	key(KEY_V, false)
	check(not bike.visible and body.velocity.length() < .1, "V dismounts without sliding")
	check(not body.avatar.rig.get_node("Helmet").visible, "helmet comes off with the bike")
	key(KEY_SPACE, true)
	for tick in 6:
		await physics_frame
	key(KEY_SPACE, false)
	key(KEY_V, true)
	key(KEY_V, false)
	check(not body.grounded and not bike.visible, "walking jump restored and mounting blocked midair")
	game.visit("jagati")
	for tick in 5:
		await physics_frame
	key(KEY_V, true)
	key(KEY_V, false)
	check(bike.visible, "mount in Bhaktapur")
	var walker = game.city.crowd.walkers.filter(func(w): return w.active).front()
	check(not bike.fits(game.city, walker.actor.position, 0.), "leave room for a pedestrian")
	var car = game.city.traffic.vehicles[0]
	var road = game.city.traffic.road_height(car, car.point)
	check(not bike.fits(game.city, Vector3(car.point.x, road, car.point.y), 0.), "leave room for traffic")
	game.home()
	check(not bike.visible, "leaving Walk mode dismounts")


func check_walker(game):
	var body = game.walker
	game.home()
	check(not body.is_visible_in_tree(), "no walker in flight")
	game.switch_mode("walk")
	for tick in 5:
		await physics_frame
	check(body.avatar.is_visible_in_tree(), "walk starts in third person")
	check(body.position.distance_to(game.camera.position) > 3., "camera follows behind walker")
	key(KEY_ALT, true)
	key(KEY_ALT, false)
	check(game.free_cursor, "Alt releases cursor without holding")
	game.hud.panel("map")
	key(KEY_SPACE, true)
	key(KEY_SPACE, false)
	game.hud.close()
	check(game.free_cursor and body.velocity.y <= 0., "map preserves cursor choice and ignores jump")
	key(KEY_ALT, true)
	key(KEY_ALT, false)
	check(not game.free_cursor, "Alt returns to mouse look")
	var start = body.position
	aim_walk(game, Vector3(-36, start.y, -19))
	key(KEY_W, true)
	key(KEY_SPACE, true)
	for tick in 16:
		await physics_frame
	check(not body.is_on_floor() and body.position.y > start.y + .55, "Space lifts walker")
	check(body.position.x > start.x + .35, "can move in air")
	check((-body.avatar.basis.z).dot(-game.camera.basis.z) > .9, "avatar faces travel")
	key(KEY_SPACE, false)
	key(KEY_SPACE, true)
	for tick in 30:
		await physics_frame
	check(body.is_on_floor(), "no mid-air jump")
	for tick in 12:
		await physics_frame
	check(body.is_on_floor(), "holding Space does not repeat jump")
	key(KEY_W, false)
	key(KEY_SPACE, false)
	var ground_y = body.position.y
	key(KEY_SPACE, true)
	key(KEY_SPACE, false)
	for tick in 6:
		await physics_frame
	check(not body.grounded and body.position.y < ground_y + .35, "Space tap cuts jump short")
	for tick in 18:
		await physics_frame
	check(body.grounded, "short jump has already landed")
	wheel(MOUSE_BUTTON_WHEEL_UP)
	check(not body.avatar.visible and body.first_person, "scroll in to eye level")
	wheel(MOUSE_BUTTON_WHEEL_DOWN)
	check(body.avatar.visible and not body.first_person, "scroll out to follow")
	for id in game.stops:
		game.selected = id
		game.switch_mode("walk")
		for tick in 5:
			await physics_frame
		check(body.avatar.is_visible_in_tree() and body.arm > 3., id + " clear follow view")
		check(body.grounded, id + " walk entry has foot support")
		var people = game.city.crowd.walkers.filter(func(w): return w.active)
		check(not people.is_empty(), id + " has pedestrians")
		for person in people:
			check(person.actor.position.is_finite(), id + " valid path position")
			check(person.actor.position.distance_to(body.position) < 160., id + " nearby pedestrians")
	game.visit("rani_pokhari")
	game.switch_mode("walk")
	for tick in 5:
		await physics_frame
	var deck_y = game.city.pins.rani_pokhari.y + .15
	check(absf(body.position.y - deck_y) < .02, "feet on raised bridge at spawn")
	aim_walk(game, body.position + Vector3.BACK)
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	key(KEY_SPACE, true)
	key(KEY_SPACE, false)
	for tick in 45:
		await physics_frame
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	check(body.grounded and absf(body.position.y - deck_y) < .02, "jump lands on top of bridge deck")
	check(not game.city.blocked(Vector2(body.position.x, body.position.z)), "jump stays on bridge")
	game.home()


func walk_route(game, stops):
	key(KEY_SHIFT, true)
	key(KEY_W, true)
	for stop in stops:
		var target = Vector2(stop[0], stop[1])
		var start = Vector2(game.walker.position.x, game.walker.position.z)
		aim_walk(game, Vector3(target.x, 0, target.y))
		for tick in ceili(start.distance_to(target) * 13) + 20:
			await physics_frame
			if Vector2(game.walker.position.x, game.walker.position.z).distance_to(target) < .25:
				break
		if Vector2(game.walker.position.x, game.walker.position.z).distance_to(target) >= .25:
			check(false, "Walking to %s stopped at %s" % [target, game.walker.position])
			break
	key(KEY_W, false)
	key(KEY_SHIFT, false)


func check_roof_tiles(model, buildings):
	# Two courtyards and a pitched roof with a small flat cap.
	var samples = {"relation/1573442": -4, "relation/1650246": -5, "way/85560855": -5}
	var seeds = {}
	for b in buildings:
		if not b.id in samples:
			continue
		model.building(b, false)
		var arrays = model.batch.commit_to_arrays()
		var vertices = arrays[Mesh.ARRAY_VERTEX]
		var styles = arrays[Mesh.ARRAY_TEX_UV2]
		var uv = arrays[Mesh.ARRAY_TEX_UV]
		var colors = arrays[Mesh.ARRAY_COLOR]
		var seed_value = colors[0].a
		seeds[seed_value] = true
		check(seed_value > 0. and seed_value < 1., b.id + " wall palette")
		var roof_count = 0
		for i in vertices.size():
			if styles[i].x == 5.:
				check(colors[i].a == seed_value, b.id + " pitched roof palette")
			if styles[i].x != samples[b.id]:
				continue
			check(colors[i].a == seed_value, b.id + " cap palette")
			var j = i + 1 if i % 3 < 2 else i - 2
			check(absf(uv[i].distance_to(uv[j]) - vertices[i].distance_to(vertices[j])) < .001,
				b.id + " roof tiles in metres")
			roof_count += 1
		check(roof_count == b.roof_faces.size(), b.id + " textured roof triangles")
		model.blocks.clear()
	check(seeds.size() == samples.size(), "distinct building palettes")


func check_shrine_tiles(model):
	var walls = {}
	var roofs = {}
	model.Markets.build(model)
	for block in model.blocks.values():
		var arrays = block.commit_to_arrays()
		var colors = arrays[Mesh.ARRAY_COLOR]
		var styles = arrays[Mesh.ARRAY_TEX_UV2]
		for i in styles.size():
			if styles[i].x == 1.:
				walls[colors[i].a] = true
			elif styles[i].x == 5.:
				roofs[colors[i].a] = true
	check(walls.size() == 3 and walls == roofs and not walls.has(1.), "three distinct market shrine palettes")


func check_terraces(model, buildings):
	var count = 0
	for b in buildings:
		if b.id not in ["way/274291492", "way/206617821"]:
			continue
		model.building(b, false)
		var mesh = model.batch.commit_to_arrays()
		var vertices = mesh[Mesh.ARRAY_VERTEX]
		var styles = mesh[Mesh.ARRAY_TEX_UV2]
		var peak = -INF
		var deck = -INF
		var balcony_vertices = 0
		for i in vertices.size():
			peak = maxf(peak, vertices[i].y)
			if styles[i].x == -4.:
				deck = vertices[i].y
			if styles[i].x == model.BALCONY_WALL:
				balcony_vertices += 1
		check(absf(peak - deck - .34) < .001, "recessed terrace with parapet")
		if b.id == "way/274291492":
			check(balcony_vertices == 6, "only the street wall has projecting balconies")
		else:
			check(model.tanks[-1].is_equal_approx(Vector3(b.tank[0], deck, b.tank[1])), "tank on terrace")
		model.blocks.clear()
		count += 1
	check(count == 2, "Thamel terrace samples")


func check_building_heights(game, map):
	var model = game.City.new()
	model.grid = map.grid
	check_roof_tiles(model, map.buildings)
	check_terraces(model, map.buildings)
	var detailed = map.district_details.duplicate()
	for site in map.valley.values():
		detailed.append_array(site.buildings)
	var count = 0
	for b in detailed:
		if not b.has("parts") and not b.has("roof_shape") and b.id not in ["way/328718189", "way/326385650"]:
			continue
		var high = -INF
		for point in b.outer:
			high = maxf(high, model.terrain_height(point[0], -point[1]))
		model.building(b, false)
		var geometry = model.batch.commit_to_arrays()
		var peak = -INF
		for v in geometry[Mesh.ARRAY_VERTEX]:
			peak = maxf(peak, v.y)
		check(absf(peak - high - .06 - b.height_m) < .001, b.id + " full height above terrain")
		model.blocks.clear()
		count += 1
	check(count == 44, "19 layered buildings, 23 shaped roofs, a low plinth and an unpitched temple")
	check_shrine_tiles(model)
	model.halos.free()
	model.districts.free()
	model.bridges.free()
	model.free()


func check_shop_fronts(city, map):
	var atlas = city.facade.get_shader_parameter("shop_signs")
	check(atlas.get_size() == Vector2(2048, 1152), "shop board atlas")
	var signs = [18, 19]  # Two freestanding market stalls.
	for building in map.buildings:
		if not building.id in city.Markets.FRONTS:
			continue
		var front = city.Markets.FRONTS[building.id]
		check(float(front[0]) in building.street_facing_edges, building.id + " shop faces the street")
		check(not float(front[0]) in building.party_wall_edges, building.id + " shop clear of shared wall")
		signs.append_array(front[1])
	signs.sort()
	check(signs == range(24), "each shop sign has a single location")


func check_market_walk(game):
	var parking = game.city.Markets.PARKING
	var bikes = game.city.get_children().filter(
		func(node): return node.scene_file_path == "res://models/motorbike.glb"
	)
	check(bikes.size() == 15 and bikes.size() == parking.size(), "parked motorbikes")
	if bikes.is_empty():
		return
	for i in mini(bikes.size(), parking.size()):
		var bike = bikes[i]
		var spot = parking[i]
		check(Vector2(bike.position.x, bike.position.z) == Vector2(spot[0], spot[1]), "parking spot %d" % i)
		var side = Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(spot[2]))
		check(bike.basis.x.is_equal_approx(side), "parking heading %d" % i)
		for axle in [-.655, .655]:
			var tyre = bike.to_global(Vector3(0, 0, axle))
			check(absf(tyre.y - game.city.height_at(tyre.x, tyre.z)) < .01, "bike %d tyre on street" % i)

	# Approach the first Thamel bike broadside, then walk past the rickshaw down the open lane.
	var approach = bikes[0].position + bikes[0].basis.x * 3.
	await walk_route(game, [[approach.x, approach.z]])
	aim_walk(game, bikes[0].position)
	key(KEY_W, true)
	for tick in 110:
		await physics_frame
	key(KEY_W, false)
	var clearance = bikes[0].to_local(game.walker.position).x
	check(absf(clearance - (.4 + .32)) < .05, "Thamel motorcycle collision")
	await walk_route(game, [[488, -1148], [486, -1131]])


func check_graphics(game):
	var hud = game.hud
	var view = game.get_viewport()
	hud.panel("settings")
	var origin = hud.frame.global_position
	click_setting(hud, "Adjust graphics")
	check(hud.page == "graphics" and game.smoothing.visible, "open graphics options with fast smoothing")
	click(origin + Vector2(140, 200))
	check(is_equal_approx(view.scaling_3d_scale, .85), "custom resolution")
	click(origin + Vector2(256, 200))
	check(game.options.scale == game.FrameBudget.NATIVE and view.scaling_3d_scale == 1., "manual native scale")
	click(origin + Vector2(321, 200))
	check(game.options.scale == game.FrameBudget.AUTO, "select auto scale")
	var budget = game.budget
	for i in 24:
		budget.sample(800. if i == 0 else 24.)
	budget.sample(24.)
	check(budget.level == game.FrameBudget.NATIVE, "ignore a single loading delay")
	for i in 24:
		budget.sample(37. if i % 6 == 0 else 23.)
	check(budget.level == 2, "auto responds to repeated late frames")
	for i in 96:
		budget.sample(45.)
	budget.update(view, false)
	check(is_equal_approx(view.scaling_3d_scale, .75), "auto has a lower bound")
	for i in 119:
		budget.sample(17.)
	check(budget.level == 0, "brief improvements do not cause resolution changes")
	budget.sample(17.)
	check(budget.level == 1, "recover one step after sustained fast frames")
	budget.update(view, true)
	check(view.scaling_3d_scale == 1., "auto returns to native for photo framing")
	click(origin + Vector2(140, 200))
	click(origin + Vector2(230, 300))
	check(view.msaa_3d == Viewport.MSAA_2X and not game.smoothing.visible, "smoothing modes are exclusive")
	click(origin + Vector2(75, 390))
	click(origin + Vector2(236, 480))
	check(
		not game.sun.shadow_enabled and is_equal_approx(view.mesh_lod_threshold, .8), "shadow and model overrides"
	)
	check(game.PRESETS.find(game.options) == -1, "custom graphics leave presets unchanged")
	click(origin + Vector2(310, 114))
	check(game.city.detail == 3 and game.sun.directional_shadow_max_distance == 425., "ultra preset")
	click(origin + Vector2(236, 114))
	check(view.msaa_3d == Viewport.MSAA_4X and game.sun.directional_shadow_max_distance == 310., "high preset")
	click(origin + Vector2(75, 114))
	check(not game.sun.shadow_enabled and view.msaa_3d == Viewport.MSAA_DISABLED, "low preset")
	check(not game.env.ssao_enabled and not game.env.glow_enabled, "low skips occlusion and bloom")
	click(origin + Vector2(190, hud.frame.size.y - 44))
	check(hud.page == "settings", "graphics back button")
	click_setting(hud, "Medium")
	check(game.smoothing.visible and game.sun.shadow_enabled and view.scaling_3d_scale == 1., "medium preset")
	check(game.env.ssao_enabled and game.env.glow_enabled, "medium restores occlusion and bloom")
	check(game.sun.shadow_blur > 1. and game.sun.directional_shadow_blend_splits, "soft shadows")
	hud.close()


func click_setting(hud, title):
	for item in hud.frame.find_children("*", "Button", true, false):
		if title in item.text:
			click(item.get_global_rect().get_center())
			return
	check(false, "Missing setting " + title)


func check_sunbeams(game):
	var env = game.env
	check(env.ambient_light_source == Environment.AMBIENT_SOURCE_SKY, "sky lights the scene")
	check(env.reflected_light_source == Environment.REFLECTION_SOURCE_SKY, "sky reflections")
	check(env.tonemap_mode != Environment.TONE_MAPPER_LINEAR, "HDR tone mapping")
	var haze = env.fog_height_density
	check(env.fog_enabled and haze > 0., "height haze")
	var original = game.camera.transform
	var sun = game.sun.basis.z
	game.camera.look_at(game.camera.position + sun)
	game._process(0.)
	check(game.shafts.visible and game.solar_disc.basis.z.is_equal_approx(sun), "rays follow sun")
	game.graphics(0)
	game._process(0.)
	check(not game.shafts.visible, "low skips sunbeams")
	game.graphics(1)
	game.rain = 1.
	game.light()
	game._process(0.)
	check(not game.shafts.visible and env.fog_height_density > haze, "monsoon dims sun and thickens haze")
	game.rain = 0.
	game.light()
	game.camera.look_at(game.camera.position - sun)
	game._process(0.)
	check(not game.shafts.visible, "skip rays when looking away")
	game.camera.transform = original


func check_lighting(game):
	var hud = game.hud
	var facade = game.city.facade
	hud.panel("settings")
	var clock = hud.frame.find_children("*", "HSlider", true, false)[0]
	check(game.hour == 8.5 and game.sun.visible and not game.load_shedding, "morning startup")
	check(clock.min_value == 0. and clock.max_value == 23.75 and clock.step == .25, "full day in quarters")
	click_setting(hud, "Night")
	check(game.hour == 20., "night preset")
	click_setting(hud, "Morning")
	check(game.hour == 8.5, "morning preset")
	clock.value = 6.25
	check(game.sun.visible and game.sun.basis.z.x > .98, "morning sun in the east")
	clock.value = 18.
	check(game.sun.visible and game.sun.basis.z.x < -.98, "evening sun in the west")
	clock.value = 18.25
	var twilight = facade.get_shader_parameter("electricity")
	check(twilight > 0. and twilight < 1., "gradual transition at dusk")
	for hour in [0., 23.75, 20.]:
		clock.value = hour
		check(game.hour == hour and not game.sun.visible and game.butter_lamps.visible, "night at %s" % hour)
	check(facade.get_shader_parameter("electricity") == 1. and game.city.halos.visible, "lit windows and bulbs")
	click_setting(hud, "Load shedding")
	check(facade.get_shader_parameter("electricity") == 0. and game.butter_lamps.visible, "power cut")
	check(
		game.city.ground.get_shader_parameter("electricity") == 0. and not game.city.halos.visible,
		"streetlights off during outage"
	)
	click_setting(hud, "Monsoon")
	game.nepali = true
	game.compare()
	var data = game.photo.view_data()
	check(data.load_shedding and data.monsoon and data.hour == 20. and game.city.after, "night photo settings")
	check(game.rain == 1. and data.rain_percent == 100, "monsoon preset survives date and language change")
	clock = hud.frame.find_children("*", "HSlider", true, false)[0]
	clock.value = 12.
	check(game.sun.visible and game.load_shedding, "outage setting persists through midday")
	var rain = hud.frame.find_child("Rain", true, false)
	check(rain.min_value == 0. and rain.max_value == 100. and rain.step == 5., "rain slider range")
	var overcast = game.sun.light_energy
	rain.value = 25
	var drizzle = game.sun.light_energy
	var drops = game.rainfall.multimesh.visible_instance_count
	check(game.rainfall.visible and drops > 0 and game.rain == .25, "light rain")
	rain.value = 75
	check(rain.is_inside_tree() and game.rain == .75, "adjust rain without replacing the slider")
	check(game.rainfall.multimesh.visible_instance_count > drops, "more drops in heavier rain")
	check(overcast < game.sun.light_energy and game.sun.light_energy < drizzle, "rain dims sunlight gradually")
	for material in [game.city.ground, facade]:
		check(material.get_shader_parameter("monsoon") == .75, "surface wetness follows rain")
	data = game.photo.view_data()
	check(data.monsoon is bool and data.monsoon and data.rain_percent == 75, "partial rain photo settings")
	clock.value = 20.
	check(facade.get_shader_parameter("electricity") == 0. and game.butter_lamps.visible, "lamps during outage")
	click_setting(hud, "लोडसेडिङ")
	check(not game.load_shedding and facade.get_shader_parameter("electricity") == 1., "power restored")
	game.nepali = false
	game.compare()
	check(hud.frame.find_child("Rain", true, false).value == 75., "retain rain after changing time and date")
	click_setting(hud, "Dry season")
	hud.frame.find_children("*", "HSlider", true, false)[0].value = 8.5
	check(game.sun.visible and not game.butter_lamps.visible and game.rain == 0., "return to dry morning")
	check(not game.rainfall.visible and not game.photo.view_data().monsoon, "no drops in dry season")
	check(facade.get_shader_parameter("electricity") == 0., "windows off by day")
	hud.close()


func check_rebuilt(game, mid):
	var city = game.city
	var footprint = Vector2(city.tower.x, city.tower.z)
	var viewpoint = game.camera.transform
	click(Vector2(mid + 33, 46))
	check(city.rebuilt and not city.after and game.camera.transform == viewpoint, "rebuilt button keeps view")
	check(
		city.location("dharahara") == city.tower and footprint.distance_to(Vector2(552.3, 378.42)) < .01,
		"new tower marker beside the original site"
	)
	check(city.blocked(footprint) and not city.blocked(footprint + Vector2(15, 0)), "new tower footprint")
	for id in city.models:
		var rebuilt = id in ["dharahara", "kasthamandap"]
		check(("rebuilt" in game.sites[id]) == rebuilt, id + " reconstruction record")
		var active = 2 if rebuilt else 0
		for i in city.models[id].size():
			check(city.models[id][i].visible == (i == active), id + " rebuilt view")
			check(city.picks[id][i].collision_layer == (2 if i == active else 0), id + " picking layer")
	for id in ["dharahara", "kasthamandap"]:
		game.visit(id, true)
		await physics_frame
		var target = city.tower + Vector3.UP * 40. if id == "dharahara" else city.pins[id] + Vector3.UP * 8.
		var hit = city.pick(game.camera, game.camera.unproject_position(target))
		check(hit == id and game.hud.page == "info", id + " rebuilt pick and details")
		if id == "dharahara":
			var memorial = game.camera.unproject_position(city.pins.dharahara + Vector3.UP * 7.)
			check(city.pick(game.camera, memorial) == id, "memorial opens the same landmark")
		game.switch_mode("walk")
		for tick in 5:
			await physics_frame
		check(game.walker.is_on_floor(), id + " rebuilt walk starts on ground")
	key(KEY_R, true)
	key(KEY_R, false)
	check(city.after and not city.blocked(footprint), "return to damaged 2015 map and paths")
	game.visit("dharahara")
	game.switch_mode("walk")
	wheel(MOUSE_BUTTON_WHEEL_UP)
	game.walker.position = city.tower
	game.camera.position = city.tower + Vector3.UP * 1.65
	game.photo.open()
	game.toggle_rebuilt()
	game.hud.close()
	var walker = game.walker.position
	check(not city.blocked(Vector2(walker.x, walker.z)), "walker clears new podium")
	check(game.camera.position == walker + Vector3.UP * 1.65, "photo restores safe walking position")
	wheel(MOUSE_BUTTON_WHEEL_DOWN)
	game.home()


func check_water(game):
	var water = game.water
	check(is_equal_approx(game.city.basin.y, game.city.pins.sundhara.y - 4.45), "Sundhara water level")
	check(not water.disturb(Vector2.ZERO, 1.), "no waves on land")
	for point in [Vector2(220, -685), Vector2(1854, -735), Vector2(11913, 3643), Vector2(11178, 3682), Vector2(12961, 3171)]:
		check(water.sample(point).x == 255., "water index includes pond " + str(point))
	game.visit("rani_pokhari")
	game.switch_mode("walk")
	game.camera.look_at(Vector3(850, game.city.pond_level, -408))
	water.reflect_view(game.camera, 1)
	check(is_equal_approx(water.plane, game.city.pond_level), "mirror follows recessed water level")
	click(root.get_visible_rect().size * .5)
	check(water.remaining > 0. and water.current == Vector2.ZERO, "water click from bridge")
	var center = (water.SIDE + 1) * (water.SIDE / 2)
	check(water.front[center] < -.1 and water.front[center + 8] == 0., "local displacement")
	for tick in 18:
		water.advance(water.DT, 0.)
	check(absf(water.front[center + 8]) > .001, "wave reaches 1.44 m after 0.6 s")
	for tick in 104:
		water.advance(water.DT, 0.)
	check(water.remaining == 0. and not game.city.ground.get_shader_parameter("splash_on"), "wave fades")
	check(water.disturb(Vector2(4202, -656), 1.), "Bagmati river click")
	var bank = water.flow_at(Vector2(4197, -656))
	check(bank.y > .5 and bank.length() < water.current.length(), "current slows by the bank")
	check(water.flow_at(Vector2(4198, -647)).x < water.current.x and water.current.x < 0., "Bagmati bend")
	var start = water.origin
	check(water.wet.has(0) and water.wet.has(1), "river patch straddles shoreline")
	for tick in 30:
		water.advance(water.DT, 1.)
	check(water.origin.distance_to(start + water.current * 1.9) < .02, "monsoon carries ripples downstream")
	for i in water.wet.size():
		if not water.wet[i] and water.front[i] != 0.:
			check(false, "dry bank stays stationary")
			break
	game.home()


func check_photo(game):
	var photo = game.photo
	var before = game.camera.transform
	var fov = game.camera.fov
	game.rain = .65
	game.light()
	game._process(.1)
	var rain_time = game.rain_time
	var wind = game.nature_time
	var remaining = game.water.remaining
	click(Vector2(game.hud.size.x - 302, 46))
	game._process(.1)
	check(game.rain_time == rain_time, "photo holds raindrops and ripples")
	check(game.nature_time == wind and game.water.remaining == remaining, "photo freezes wind and waves")
	check(photo.active and game.hud.page == "photo" and not photo.lens.visible, "photo button")
	var point = photo.Geo.lat_lon(11971.44, 3695.18)
	check(point.distance_to(Vector2(27.6719852, 85.4284555)) < .000009, "Bhaktapur WGS84")
	check(absf(photo.Geo.heading(0, 0, Vector3.FORWARD) - 359.212552) < .0001, "grid to true north")
	photo.fov_slider.value = 33
	photo.blur = .6
	photo.update_lens()
	key(KEY_B, true)
	key(KEY_B, false)
	check(game.city.after and photo.lens.visible and game.camera.fov == 33., "photo controls survive date switch")
	key(KEY_R, true)
	key(KEY_R, false)
	check(
		photo.view_data().date == "Rebuilt Dharahara and Kasthamandap / 2015-04-01 map",
		"rebuilt photo date identifies base map"
	)
	check(photo.lens.visible and game.camera.fov == 33. and game.camera.transform == before, "rebuilt framing")
	key(KEY_R, true)
	key(KEY_R, false)
	check(game.city.after, "photo returns to damage view")
	var jpeg = photo.Reference.read("res://photos/patan.jpg")
	check(jpeg != null and jpeg.get_size() == Vector2i(500, 332), "JPEG reference")
	check(photo.Reference.read("res://map/valley.png") != null, "PNG reference")
	photo.load_photo("res://project.godot")
	check(photo.reference == null and not photo.message.is_empty(), "invalid reference rejected")
	var dir = DirAccess.create_temp("kathmandu-photo")
	if dir and jpeg:
		for i in 2:
			photo.write_photo(jpeg, dir.get_current_dir())
		check(dir.get_files().size() == 4, "two independent PNG and JSON pairs")
		for file in dir.get_files():
			if file.ends_with(".png"):
				check(dir.file_exists(file.get_basename() + ".json"), "matching metadata")
			else:
				var data = JSON.parse_string(FileAccess.get_file_as_string(dir.get_current_dir().path_join(file)))
				check(data.monsoon and data.rain_percent == 65, "saved photo records rain intensity")
				check(
					data.vertical_fov_deg == 33. and data.width_px == 500 and data.date == "April-May 2015",
					"saved view settings"
				)
	else:
		check(false, "temporary photo directory")
	key(KEY_H, true)
	key(KEY_H, false)
	check(not game.hud.visible and photo.active, "clean preview")
	key(KEY_ESCAPE, true)
	key(KEY_ESCAPE, false)
	check(game.hud.visible and not photo.lens.visible and not photo.active, "leave hidden photo mode")
	check(game.camera.transform == before and game.camera.fov == fov, "camera restored")
	game._process(.1)
	check(game.rain_time > rain_time, "rain resumes after photo")
	game.rain = 0.
	game.light()
	game.compare()
	game.switch_mode("tour")
	key(KEY_P, true)
	key(KEY_P, false)
	var paused = game.tour_time
	await physics_frame
	await physics_frame
	check(photo.active and game.tour_time == paused, "photo mode pauses the tour")
	key(KEY_P, true)
	key(KEY_P, false)
	await physics_frame
	await physics_frame
	check(game.mode == "tour" and game.tour_time > paused, "tour resumes")
	game.home()


func _initialize():
	run.call_deferred()


func check_streets(game):
	await check_traffic(game)
	check_bridges(game.city)
	check_signals(game.city)
	await check_motorbike(game)


func choose_pin(game, id):
	var atlas = game.hud.atlas
	atlas.focus_pin(id)
	click(atlas.global_position + atlas.screen(atlas.pins[id]))


func check_lalitpur(game):
	var city = game.city
	check(city.count == 133069 and city.lalitpur.building_count == 13758, "district footprints counted once")
	check(game.stops.size() == 54 and game.lalitpur_walks.size() == 12, "district walk list")
	game.hud.panel("map")
	var atlas = game.hud.atlas
	check(city.land.active.size() < city.land_store.index.size() / 4, "only local terrain")
	check(city.streetscape.active.size() < city.block_store.index.size(), "local core blocks")
	check(city.live_sites.size() < city.models.size(), "nearby landmarks only")
	check(atlas.pins.size() == 54 and atlas.outlines.size() == 3, "all stops on a single valley map")
	check(city.cover.window.active.size() <= 54 and city.cover.slots.size() == 60, "bounded ground textures")
	check(city.stones.active.size() <= 25, "local ground clutter")
	var mark = InputEventMouseButton.new()
	mark.button_index = MOUSE_BUTTON_RIGHT
	mark.pressed = true
	atlas.focus_pin("patan")
	mark.position = atlas.screen(atlas.pins.patan)
	var entry = game.map_position()
	atlas._gui_input(mark)
	check(game.hud.waypoint == atlas.pins.patan and game.map_position() == entry, "mark without flying")
	await process_frame
	atlas._gui_input(mark)
	check(not game.hud.waypoint.is_finite(), "clear the marker")
	atlas._gui_input(mark)
	game.hud.close()
	await process_frame
	check(game.hud.waypoint.is_finite(), "keep destination across map toggle")
	key(KEY_X, true)
	key(KEY_X, false)
	check(not game.hud.waypoint.is_finite(), "clear from the street")
	game.photo.open()
	key(KEY_J, true)
	key(KEY_J, false)
	check(game.photo.thirds, "photo framing grid")
	game.hud.close()
	game.hud.panel("map")
	atlas = game.hud.atlas
	var pivot = atlas.size * .45
	var target = atlas.world(pivot)
	wheel(MOUSE_BUTTON_WHEEL_UP)
	check(atlas.zoom > 1., "scroll to zoom in")
	atlas.fit()
	atlas.zoom_at(5., pivot)
	check(atlas.world(pivot).distance_to(target) < .01, "zoom keeps the cursor fixed")
	var down = InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.position = pivot
	down.pressed = true
	atlas._gui_input(down)
	var drag = InputEventMouseMotion.new()
	drag.relative = Vector2(70, -25)
	drag.position = pivot + drag.relative
	atlas._gui_input(drag)
	down.pressed = false
	down.position = drag.position
	atlas._gui_input(down)
	check(game.hud.page == "map" and atlas.world(drag.position).distance_to(target) < .01,
		"drag pans without flying")
	atlas.zoom_at(.1, pivot)
	check(atlas.zoom == 1. and atlas.center == atlas.bounds.get_center(), "fit entire valley")
	for place in [Vector2(11184.941, -5842.233), Vector2(17164.425, -741.688)]:
		check(not city.blocked(place), "new district land is playable")
		check(Rect2(Vector2.ZERO, atlas.size).has_point(atlas.screen(place)), "northern rural map coverage")
		check(atlas.world(atlas.screen(place)).distance_to(place) < .01, "project street to map and back")
		atlas.zoom_at(6., atlas.screen(place))
		click(atlas.global_position + atlas.screen(place))
		check(game.mode == "fly" and game.district_landing.distance_to(place) < 1., "fly to rural district")
		await physics_frame
		game.switch_mode("walk")
		for tick in 8:
			await physics_frame
		var pos = game.walker.position
		check(game.walker.grounded and Vector2(pos.x, pos.z).distance_to(place) < 60., "land on added terrain")
		game.hud.panel("map")
		atlas = game.hud.atlas
	var fields = game.hud.find_children("*", "LineEdit", true, false)
	check(fields.size() == 1, "place finder")
	if fields:
		fields[0].text_changed.emit("Gimdi")
		fields[0].text_submitted.emit("Gimdi")
		check(game.mode == "fly" and game.camera.position.z > 31000., "fly to the southern hills")
		await physics_frame
		game.switch_mode("walk")
		for tick in 6:
			await physics_frame
		check(city.live_sites.is_empty() and city.streetscape.active.is_empty(), "retire Kathmandu at Gimdi")
		check(city.height_rows.size() <= 160, "bounded elevation cache")
		check(game.mode == "walk" and game.walker.position.z > 31000. and game.walker.grounded,
			"walk near Gimdi without a mapped road")
		game.hud.panel("map")
		check(game.hud.atlas.pins.has("bhaktapur"), "reopen whole valley from south")
		choose_pin(game, "dalchoki")
		check(game.selected == "dalchoki" and game.mode == "walk", "click a district walk")
	game.hud.close()
	for id in game.lalitpur_walks:
		game.visit(id)
		for tick in 6:
			await physics_frame
		var p = game.walker.position
		check(game.walker.grounded, id + " floor contact")
		check(game.walker.arm > 3., id + " follow view")
		check(absf(p.y - city.height_at(p.x, p.z)) < .2, id + " terrain height")
		check(not city.blocked(Vector2(p.x, p.z)), id + " walkable spawn")
		check(city.crowd.walkers.any(func(w): return w.active), id + " footpath")
		check(city.ground.get_shader_parameter("street_frame").z > 0., id + " street detail")
		if id == "dalchoki":
			game.switch_mode("fly")
			await physics_frame
			check(game.camera.position.y > 650., "fly above the ridge")
		if id == "khokana":
			check(city.lalitpur.active.size() > 0, "load nearby buildings")
	var distant = city.lalitpur.active.keys()
	game.visit("kasthamandap")
	await physics_frame
	check(not distant.any(func(id): return city.lalitpur.active.has(id)), "unload distant buildings")
	check(not city.blocked(Vector2(-51, -12)), "old city still accessible")


func finish(game, suite):
	# The fixed-step test can exit before the real-time audio mixer has
	# released the last engine and tyre loops. Match the engine test teardown.
	game.engines.muted = true
	game.engines.advance(0., game.city, game.walker, true)
	OS.delay_msec(125)
	await process_frame
	print(suite, " checks complete. Failures = ", failures)
	quit(failures)


func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame
	if "--lalitpur" in OS.get_cmdline_user_args():
		await check_lalitpur(game)
		if "--streets" in OS.get_cmdline_user_args():
			await check_streets(game)
		else:
			check_bridges(game.city)
		await finish(game, "District")
		return
	if "--streets" in OS.get_cmdline_user_args():
		await check_streets(game)
		await finish(game, "Street")
		return
	check(game.city.count == 133069 and game.city.models.size() == 18, "city loads")
	check(game.city.blocked(Vector2(870, -420)) and not game.city.blocked(Vector2(830, -428.55)), "pond and bridge")
	check(game.sites.size() == 54 and game.stops.size() == 54, "all destinations")
	check(game.city.blocked(Vector2(220, -685)), "Ikha Pokhari blocks walking")
	check(game.city.blocked(Vector2(1854, -735)) and game.city.blocked(Vector2(1767, -1038)), "district ponds")
	check(not game.city.blocked(Vector2(-2500, -4200)), "district continues outside Ring Road")
	var edge = game.city.neighborhoods.bhaktapur
	var corner = PackedVector2Array()
	for i in 80:
		corner.append(edge.position + Vector2.from_angle(i * TAU / 80.) * 157.)
	var clipped = game.hud.clip_minimap(corner, edge)
	check(clipped.size() >= 20 and clipped.has(edge.position), "minimap clips to the neighbourhood corner")
	for point in clipped:
		check(edge.has_point(point), "minimap stays within its atlas tile")
	check_graphics(game)
	check_sunbeams(game)
	check_lighting(game)
	await check_walker(game)
	check_water(game)
	await check_photo(game)
	for pair in game.city.models.values():
		for model in pair:
			for mesh in model.find_children("*", "MeshInstance3D", true, false):
				check(mesh.visibility_range_end == game.city.districts.VIEW_DISTANCE, "landmark draw distance")
	var mid = game.hud.size.x * .5
	click(Vector2(mid - 65, 46))
	check(game.city.after, "after button")
	await check_rebuilt(game, mid)
	click(Vector2(mid - 154, 46))
	check(game.city.period == game.city.Period.BEFORE, "before button")
	click(Vector2(game.hud.size.x - 148, 46))
	check(game.hud.page == "map", "map button")
	var districts = game.city.districts
	var old_tiles = districts.active.keys()
	check(game.hud.atlas.pins.size() == 54, "all pins")
	choose_pin(game, "bhaktapur")
	check(game.mode == "orbit" and game.selected == "bhaktapur" and game.camera.position.x > 11500, "Bhaktapur pin")
	game.switch_mode("walk")
	await walk_route(game, [[11952, 3691]])
	game.hud.panel("map")
	choose_pin(game, "dattatreya")
	check(game.mode == "walk" and game.selected == "dattatreya", "Dattatreya walk")
	await walk_route(game, [[12638, 3536]])
	check(game.city.blocked(Vector2(11178, 3682)) and game.city.blocked(Vector2(12961, 3171)), "pond edges")
	check(not game.city.blocked(Vector2(10200, 3536)), "continuous western approach to Bhaktapur")
	game.hud.panel("map")
	choose_pin(game, "chabahil")
	await physics_frame
	check(game.selected == "chabahil" and game.mode == "walk", "Chabahil map pin")
	check(
		districts.active.size() < districts.tiles.size() and not districts.active.has(old_tiles[0]),
		"distant tiles unload"
	)
	# Cross the street towards the nearest mapped building wall.
	await walk_route(game, [[3897.27, -1398.05]])
	key(KEY_W, true)
	for tick in 100:
		await physics_frame
	key(KEY_W, false)
	check(absf(game.walker.position.z + 1399.18) < .3, "district wall collision")
	game.camera.rotation.y += PI
	await physics_frame
	await physics_frame
	check(game.walker.arm < 1., "wall behind the walker pulls camera in")
	game.hud.panel("map")
	var atlas = game.hud.atlas
	var destination = Vector2(11184.941, -5842.233)
	atlas.zoom_at(5., atlas.screen(destination))
	click(atlas.global_position + atlas.screen(destination))
	check(game.mode == "fly" and game.hud.page == "", "fly by map")
	check(Vector2(game.camera.position.x, game.camera.position.z - 105.).distance_to(destination) < 5.,
		"map flight coordinates")
	game.hud.panel("map")
	choose_pin(game, "thamel")
	check(game.selected == "thamel" and game.mode == "walk" and game.hud.page == "", "Thamel map pin")
	await physics_frame
	check(game.walker.position.z < -1100., "walking beyond the original bounds")
	var map = JSON.parse_string(FileAccess.get_file_as_string("res://map/city.json"))
	check_building_heights(game, map)
	check_shop_fronts(game.city, map)
	await check_market_walk(game)
	game.hud.panel("map")
	key(KEY_ESCAPE, true)
	key(KEY_ESCAPE, false)
	check(game.hud.page == "", "dismiss map")
	wheel(MOUSE_BUTTON_WHEEL_UP)
	for id in game.stops:
		game.visit(id, true)
		check(game.hud.page == "info", id + " panel")
		game.switch_mode("walk")
		for tick in 5:
			await physics_frame
		check(game.walker.is_on_floor(), id + " entry stands on ground")
		check(absf(game.camera.position.y - game.walker.position.y - 1.65) < .001, id + " eye height")
		if id in game.city.entries or "spawn" in game.sites[id]:
			var point = Vector2(game.walker.position.x, game.walker.position.z)
			check(not game.city.blocked(point), id + " walkable")
			check(game.city.extent.has_point(point), id + " reachable in flight")
		var record = game.sites[id]
		if "target" in record:
			game.switch_mode("orbit")
			await physics_frame
			check(game.camera.position.distance_to(game.city.pins[id]) > 20, id + " orbit")
			continue
		var pair = game.city.models[id]
		for model in pair:
			var textured = false
			for mesh in model.find_children("*", "MeshInstance3D", true, false):
				var finish = mesh.mesh.surface_get_material(0).resource_name
				if id == "sundhara" and finish == "lm_lime":
					check(mesh.material_override == game.city.ground, "Sundhara retains water")
				elif finish in ["lm_tile", "lm_brick", "lm_lime", "lm_stone"]:
					var material = mesh.material_override
					var texture = "relief" if finish == "lm_stone" else "grain"
					check(material is ShaderMaterial and material.get_shader_parameter(texture) != null,
						id + " keeps " + finish + " texture")
					textured = true
			if model.visible:
				check(textured, id + " local masonry")
			else:
				check(not textured, id + " inactive era releases geometry")
		check(record.photo_count >= 10 and record.sources.size() >= 2, id + " references")
		var variants = 1 if record.damage_2015 == "unknown" else 2
		check(pair.size() == variants + int("rebuilt" in record), id + " landmark variants")
		if (
			id in game.city.entries
			or id in ["kal_bhairav", "dharahara", "maju_dega", "gaddi_baithak", "sundhara", "rani_pokhari"]
		):
			var hit = game.city.pick(game.camera, root.get_visible_rect().size * .5)
			check(hit == id, id + " centre pick returned " + hit)
		var viewpoint = game.camera.transform
		game.compare()
		check(pair[variants - 1].visible and (variants == 1 or not pair[0].visible), id + " damage switch")
		check(game.camera.transform == viewpoint, id + " view preserved")
		game.compare()
		check(pair[0].visible, id + " restore")
	wheel(MOUSE_BUTTON_WHEEL_DOWN)
	# Cross the old edge of the Boudha visit on a continuous street from Tusal.
	# Start each long walk with repeatable traffic, independent of the previous tour.
	game.city.traffic.rng.seed = 2071
	game.city.traffic.signals.clock = 0.
	game.visit("tusal")
	await walk_route(game, [
		[5073.945, -1738.357], [5173.621, -1747.545], [5195.06, -1751.27],
		[5300., -1776.7], [5385.9, -1792.2], [5394.6, -1794.4], [5413., -1794.1],
		# Take the north footpath before the junction instead of turning across a live lane.
		[5422., -1798.6], [5446.2, -1797.3], [5464.4, -1797.1],
		[5466.7, -1796.5], [5474.381, -1817.399],
	])
	game.visit("pashupatinath")
	await walk_route(game, [[4177.043, -630.016], [4190.428, -621.292]])
	game.home()
	key(KEY_G, true)
	key(KEY_G, false)
	await physics_frame
	check(game.mode == "walk", "G shortcut")
	var from = game.walker.position
	var target = Vector3(-36, from.y, -19)
	aim_walk(game, target)
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	for tick in 199:
		await physics_frame
	var delta = game.walker.position.distance_to(target)
	check(delta < .45, "Yogbir Singh Marg walk, miss distance " + str(delta))
	aim_walk(game, game.city.pins.maju_dega)
	for tick in 265:
		await physics_frame
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	var distance = game.walker.position.distance_to(game.city.pins.maju_dega)
	check(distance > 12. and distance < 15., "temple wall collision, distance " + str(distance))
	game.visit("sundhara")
	game.switch_mode("walk")
	key(KEY_W, true)
	for tick in 150:
		await physics_frame
	key(KEY_W, false)
	check(game.walker.position.distance_to(game.city.pins.sundhara) > 13., "pit rim collision")
	game.visit("rani_pokhari")
	game.switch_mode("walk")
	await walk_route(game, [[790, -430], [782, -430], [793, -430]])
	check(absf(game.walker.position.y - game.city.pins.rani_pokhari.y - .15) < .02, "walk onto raised bridge from bank")
	game.home()
	game.switch_mode("walk")
	game.city.traffic.rng.seed = 2071
	game.city.traffic.signals.clock = 0.
	# Follow Yogbir Singh Marg from the square, using the pavement around the bend.
	await walk_route(
		game,
		[
			[-47, -13],
			[-31.6, -22.5],
			[-30, -26.4],
			[-18.5, -25.9],
			[2.7, -43.1],
			[39.7, -95.45],
			[64.7, -121.2],
			[75.5, -126.7],
			[96.3, -141.6],
			[101.6, -144.8],
			[107.3, -147.0],
			[124.4, -146.4],
			[164, -143.3],
			[178, -153.2],
			[253, -201.6],
			[282.4, -220.5],
			[296, -231],
			[317, -241.5],
			[401.8, -291.2],
			[425.3, -302.3],
			[427.4, -303.6],
			[509.7, -355.4],
			[550., -380.9],
			[549.9, -385.15],
			[557.5, -385.7],
			[561.25, -388.3],
			[561.25, -392.1]
		]
	)
	game.home()
	game.switch_mode("tour")
	for i in game.stops.size():
		check(game.selected == game.stops.keys()[i], "tour stop " + str(i))
		game.tour_time = 10.
		await physics_frame
	check(game.mode == "orbit", "tour completion")
	for ne in [true, false]:
		game.nepali = ne
		for page in ["map", "info", "settings", "graphics", "credits"]:
			game.hud.panel(page)
			await process_frame
			check(game.hud.page == page, page + " panel")
			game.hud.close()
	for i in 3:
		game.graphics(i)
	game.rain = 1.
	game.hour = 17.
	game.light()
	await check_streets(game)
	await finish(game, "Scene")
