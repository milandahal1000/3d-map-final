extends SceneTree

var failures := 0


func _initialize():
	run.call_deferred()


func check(ok, message):
	if not ok:
		push_error(message)
		failures += 1


func frame():
	for i in 4:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func active(lighting):
	return lighting.spots.filter(func(spot): return spot.is_visible_in_tree())


func run():
	if DisplayServer.get_name() == "headless":
		push_error("Run the street lighting test on a graphical display")
		quit(1)
		return
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process_unhandled_input(false)
	game.graphics(1)
	game.options.scale = game.FrameBudget.NATIVE
	game.apply_graphics()
	game.visit("kalimati")
	game.switch_mode("walk")
	game.hud.hide()
	var lighting = game.city.neighborhood.lighting
	for i in 8:
		await RenderingServer.frame_post_draw
	check(active(lighting).is_empty(), "Daylight should disable spotlights")
	game.set_physics_process(false)
	game.walker.hide()
	var clear_density = game.env.fog_density
	# The city and terrain need the same haze at their common boundary.
	for surface in [game.city.ground, game.city.facade]:
		check(surface.get_shader_parameter("basin_light") == game.env.fog_light_color,
				"Daytime valley haze colour")
	game.hour = 20.
	game.light()
	# Look across the road at the nearest pole and the footpath below it.
	var p = game.walker.position
	game.camera.look_at_from_position(p + Vector3.UP * 1.4, p + Vector3(7., 1.6, -8.))
	var lit = await frame()
	check(active(lighting).size() in range(1,5), "Medium spotlight budget")
	check(lighting.fixtures.get_shader_parameter("electricity") == 1., "Bulbs at night")
	# Leave the window lights, glass and halos powered. Only remove the pool
	# of light cast by the nearby spotlights, then compare the road below.
	lighting.hide()
	var unlit = await frame()
	lighting.show()
	var warm = 0
	for y in range(lit.get_height() / 2, lit.get_height(), 2):
		for x in range(0, lit.get_width(), 2):
			var delta = lit.get_pixel(x, y) - unlit.get_pixel(x, y)
			if delta.r > .09 and delta.r > delta.b * 1.25:
				warm += 1
	check(warm > lit.get_width() * lit.get_height() * .001, "No warm light on the road")
	game.load_shedding = true
	game.light()
	await frame()
	check(active(lighting).is_empty(), "Streetlights during load shedding")
	check(game.city.ground.get_shader_parameter("lamp_count") == 0, "Lamp reflections during outage")
	check(lighting.fixtures.get_shader_parameter("electricity") == 0., "Glass during outage")
	for block in lighting.blocks.values():
		if block.halo:
			check(not block.halo.visible, "Stray lamp glow during outage")
	game.load_shedding = false
	game.light()
	await frame()
	check(not active(lighting).is_empty(), "Power restoration")
	game.visit("new_baneshwor")
	game.switch_mode("walk")
	game.walker.hide()
	game.rain = 1.
	game.light()
	check(game.env.fog_density > clear_density * 5., "Heavy rain should obscure distant ridges")
	for surface in [game.city.ground, game.city.facade]:
		check(surface.get_shader_parameter("basin_light") == game.env.fog_light_color,
				"Valley haze after changing weather and hour")
	p = game.walker.position
	game.camera.look_at_from_position(p + Vector3.UP * 1.6, p + Vector3(9., 1., 2.4))
	# Freeze weather animation while comparing the same patch of asphalt.
	game.set_process(false)
	var wet = await frame()
	var count = game.city.ground.get_shader_parameter("lamp_count")
	check(count in range(1, 5), "Active reflections after jump")
	game.city.ground.set_shader_parameter("lamp_count", 0)
	var without = await frame()
	var highlights = 0
	for y in range(wet.get_height() / 2, wet.get_height(), 2):
		for x in range(0, wet.get_width(), 2):
			var delta = wet.get_pixel(x, y) - without.get_pixel(x, y)
			if delta.r > .055 and delta.r > delta.b * 1.25:
				highlights += 1
	check(highlights > 100, "Missing lamp highlights in rain")
	game.set_process(true)
	for preset in [0, 1, 2, 3]:
		game.graphics(preset)
		await frame()
		var lights = active(lighting)
		check(lights.size() <= [0, 4, 6, 7][preset], "Preset light limit " + str(preset))
		check(game.city.ground.get_shader_parameter("lamp_count") <= [0, 4, 6, 7][preset], "Reflection budget")
		if preset > 0:
			check(not lights.is_empty(), "Missing lamps after jump")
		for spot in lights:
			check(spot.global_position.distance_to(game.camera.global_position) <= 48., "Distant light survived jump")
	game.engines.muted = true
	game.engines.advance(0., game.city, game.walker, true)
	OS.delay_msec(125)
	await process_frame
	print("Warm pavement samples ", warm, " wet highlights ", highlights, " lighting failures = ", failures)
	quit(int(failures > 0))
