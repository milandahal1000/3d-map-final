extends SceneTree

const City = preload("res://city.gd")
var city = City.new()
var spans = city.bridges
var failures := 0
var minimum := INF
var flights := 0
var crossings := 0
var sample

func _initialize():
	run.call_deferred()


func check(ok, message):
	if not ok:
		failures += 1
		if failures < 16:
			push_error(message)


func inspect(deck, path, mesh):
	# Include rendered undersides, posts and handrails in the clearance test.
	var obstacle = city.collider(mesh.get_faces())
	root.add_child(obstacle)
	var space = root.world_3d.direct_space_state
	var zone = spans.clearance_zone(deck)
	var gap = INF
	for i in 33:
		var d = lerpf(zone.x, zone.y, i / 32.)
		var point = path.sample_baked(d)
		var side = path.sample_baked(d - .2).direction_to(path.sample_baked(d + .2)).orthogonal()
		for offset in [-.45, 0., .45]:
			var p = point + side * deck.width * offset
			var ground = city.terrain_height(p.x, p.y)
			var start = Vector3(p.x, ground, p.y)
			var ray = PhysicsRayQueryParameters3D.create(start, start + Vector3.UP * 16.)
			ray.hit_back_faces = true
			var hit = space.intersect_ray(ray)
			if hit:
				gap = minf(gap, hit.position.y - ground)
			elif offset == 0. and i > 0 and i < 32:
				check(false, deck.id + " missing underside")
			if offset == 0.:
				check(absf(city.height_at(p.x, p.y, true) - ground) < .05, deck.id + " lower lane")
	check(gap >= 6. and gap < INF, "%s underside %.2f m" % [deck.id, gap])
	minimum = minf(minimum, gap)
	crossings += 1
	obstacle.free()


# Check the column under the top of each stairway at two heights.
func check_pillar(deck, path: Curve2D, end: int):
	var d = path.get_baked_length() - spans.STAIRS if end else spans.STAIRS
	var p = path.sample_baked(d)
	var dir = path.sample_baked(d - .25).direction_to(path.sample_baked(d + .25))
	var side = Vector3(dir.y, 0., -dir.x)
	var ground = city.terrain_height(p.x, p.y)
	for height in [.9, 5.6]:
		var center = Vector3(p.x, ground + height, p.y)
		var ray = PhysicsRayQueryParameters3D.create(center + side * 1.3, center)
		var hit = root.world_3d.direct_space_state.intersect_ray(ray)
		check(hit and absf(hit.position.distance_to(center) - .425) < .04,
				"%s missing pillar collision at end %d, %.1f m" % [deck.id, end, height])


func run():
	city.grid = JSON.parse_string(FileAccess.get_file_as_string("res://map/stream_city.json")).grid
	city.load_grid(JSON.parse_string(FileAccess.get_file_as_string("res://map/lalitpur.json")).grid,
			JSON.parse_string(FileAccess.get_file_as_string("res://map/north.json")).grid)
	spans.build(city)
	for index in spans.decks.size():
		var deck = spans.decks[index][1]
		if not deck.under and not deck.has("raised"):
			continue
		var path = spans.span_path(deck)
		spans.tiles.clear()
		spans.collision.clear()
		spans.surface = SurfaceTool.new()
		spans.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		spans.build_span(city, path, deck)
		var mesh = spans.finish_mesh()
		check(mesh.get_surface_count() == 1, "One draw surface per span")
		check(mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES, "Quantized bridge")
		if deck.under:
			inspect(deck, path, mesh)
		if not deck.foot:
			continue
		var obstacle = city.collider(spans.collision)
		root.add_child(obstacle)
		for end in 2:
			var raised = deck.get("raised", [false,false])[end]
			var p = path.sample_baked(path.get_baked_length() if end else 0.)
			var expected = city.terrain_height(p.x, p.y) + (spans.CLEARANCE if raised else 0.)
			check(absf(spans.deck_height(p) - expected) < .03, deck.id + " landing continuity")
			if raised:
				continue
			check_pillar(deck, path, end)
			flights += 1
			var prev = spans.deck_height(p)
			for i in range(1, 101):
				var d = spans.STAIRS * i / 100.
				var q = path.sample_baked(path.get_baked_length() - d if end else d)
				var y = spans.deck_height(q)
				check(y >= prev - .005 and y - prev < .135, deck.id + " walkable slope")
				prev = y
		obstacle.free()
		if deck.id == "way/112449571":
			sample = [path, spans.collision.duplicate()]
	check(crossings > 25 and flights >= 24, "Expected the full set of overpasses")
	await traverse()
	print("%d road crossings, %.2f m minimum sampled clearance, %d stair approaches, %d failures" % [
			crossings, minimum, flights, failures])
	city.halos.free()
	city.districts.free()
	spans.free()
	city.free()
	quit(int(failures > 0))


func traverse():
	var path = sample[0]
	var body = CharacterBody3D.new()
	body.floor_snap_length = .12
	body.floor_constant_speed = true
	var shape = CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = .32
	shape.shape.height = 1.79
	shape.position.y = .905
	body.add_child(shape)
	root.add_child(body)
	root.add_child(city.collider(sample[1]))
	await physics_frame
	var a = path.sample_baked(.45)
	var b = path.sample_baked(path.get_baked_length() - .45)
	var dir = a.direction_to(b)
	body.position = Vector3(a.x, city.terrain_height(a.x, a.y) + .5, a.y)
	for i in 800:
		var speed = 0. if i < 15 else 5.
		body.velocity = Vector3(dir.x * speed, -.4, dir.y * speed)
		body.move_and_slide()
		var point = Vector2(body.position.x, body.position.z)
		if point.distance_to(b) < .16:
			check(body.is_on_floor(), "Descended to the far pavement")
			return
		await physics_frame
	check(false, "Capsule stopped on stairs at " + str(body.position))
