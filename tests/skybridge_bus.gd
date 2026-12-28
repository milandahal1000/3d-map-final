extends SceneTree

# Sweep the game's city bus along a mapped lane, with a metre above its roof.
# An optional output directory after -- saves a staged view at the crossing.
func _initialize():
	run.call_deferred()


func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process_unhandled_input(false)
	game.set_physics_process(false)
	game.graphics(1)
	game.options.scale = game.FrameBudget.NATIVE
	game.apply_graphics()
	game.hud.hide()
	game.walker.hide()
	game.hour = 15.2
	game.light()
	var traffic = game.city.traffic
	var bus = traffic.Driver.new()
	bus.kind = traffic.BUS
	bus.pace = 1.
	bus.lane = 35975
	bus.paint = Color("277048", 0.)
	var start = traffic.lanes.row(bus.lane)
	var a = Vector2(start.x, start.y)
	var b = traffic.destination(bus.lane)
	bus.forward = a.direction_to(b)
	var cross_at = Geometry2D.segment_intersects_segment(a, b,
			Vector2(732.42, -98.125), Vector2(716.442, -102.411))
	if cross_at == null or traffic.on_bridge[bus.lane]:
		push_error("Missing lower lane at way/112449571")
		quit(1)
		return
	var center = Vector3(cross_at.x, game.city.terrain_height(cross_at.x, cross_at.y), cross_at.y)
	game.camera.position = center + Vector3.UP * 3.
	game.city.stream(center)
	await physics_frame
	await physics_frame
	var bounds = traffic.batches[traffic.BUS].mesh.get_aabb()
	var query = PhysicsShapeQueryParameters3D.new()
	query.shape = BoxShape3D.new()
	# Leave the wheels in contact with the road and test the rest of the hull.
	query.shape.size = Vector3(bounds.size.x, bounds.end.y + .6, bounds.size.z)
	var space = root.world_3d.direct_space_state
	for i in range(-40, 41):
		bus.point = cross_at + bus.forward * (i * .25)
		var pose = traffic.road_pose(bus)
		query.transform = pose.translated_local(Vector3(0., .4 + .5 * query.shape.size.y, 0.))
		var hits = space.intersect_shape(query, 1)
		if hits:
			push_error("City bus obstructed at %s by %s" % [bus.point, hits[0].collider.get_path()])
			quit(1)
			return
	print("City bus ", bounds.size, " cleared 20 m of lower lane with an extra metre above the roof")
	var args = OS.get_cmdline_user_args()
	if args and DisplayServer.get_name() != "headless":
		bus.point = cross_at
		traffic.vehicles.assign([bus])
		var pose = traffic.road_pose(bus)
		game.camera.look_at_from_position(center + pose.basis * Vector3(-10., 3.1, -16.), center + Vector3.UP * 3.7)
		traffic.present(center)
		for i in 22:
			await RenderingServer.frame_post_draw
		var err = root.get_texture().get_image().save_png(args[0].path_join("bus.png"))
		if err != OK:
			quit(1)
			return
	quit()
