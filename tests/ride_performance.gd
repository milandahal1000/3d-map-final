extends SceneTree

# Measure delivered frames, including simulation and streaming, with the actual
# rider controls, HUD, weather and collision logic. A stopped bike invalidates a run.
var ticks_left = 0


func _initialize():
	run.call_deferred()


func key(code, down):
	var e = InputEventKey.new()
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func run():
	if DisplayServer.get_name() == "headless":
		push_error("Run on a graphical display without a fixed frame rate")
		quit(1)
		return
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process_unhandled_input(false)
	game.set_physics_process(false)
	# Run the same physics tick even if the desktop keeps a terminal focused.
	physics_frame.connect(func():
		if ticks_left != 0:
			game.simulate(1. / Engine.physics_ticks_per_second, true)
			if ticks_left > 0:
				ticks_left -= 1
	)
	var args = OS.get_cmdline_user_args()
	var night = "--monsoon-night" in args
	if night:
		print("Monsoon night at 20:00 with power available")
	game.graphics(0 if "--low" in args else 1)
	if "--native" in args:
		game.options.scale = game.FrameBudget.NATIVE
		game.apply_graphics()
	var failed = false
	for id in ["kalimati", "tundikhel", "new_baneshwor"]:
		# Keep traffic at the same point on its route when the rider sets off,
		# even if a slower GPU takes longer to draw the warm-up frames.
		game.city.traffic.rng.seed = 2071
		game.city.traffic.signals.clock = 0.
		game.city.crowd.rng.seed = 2071
		game.visit(id)
		game.switch_mode("walk")
		game.rain = 1. if night or id == "kalimati" else 0.
		game.hour = 20. if night else (12. if id == "tundikhel" else 17.14)
		game.light()
		ticks_left = 60
		for i in 45:
			await RenderingServer.frame_post_draw
		while ticks_left > 0:
			await RenderingServer.frame_post_draw
		var walker = game.walker
		if night:
			var lamps = game.city.neighborhood.lighting.spots.filter(func(spot): return spot.is_visible_in_tree())
			print(id, " active street and shop lights at start ", lamps.size())
		if not walker.toggle_bike(game.city, game.camera):
			push_error("Cannot mount at " + id)
			failed = true
			continue
		game.hud.refresh()
		ticks_left = 36
		for i in 25:
			await RenderingServer.frame_post_draw
		while ticks_left > 0:
			await RenderingServer.frame_post_draw
		ticks_left = -1
		var start = walker.position
		var size = root.size
		var low = root.scaling_3d_scale
		var high = low
		var times: Array[float] = []
		key(KEY_W, true)
		key(KEY_SHIFT, true)
		var t0 = Time.get_ticks_usec()
		var last = t0
		var over = 0
		while last - t0 < 6500000:
			await RenderingServer.frame_post_draw
			var now = Time.get_ticks_usec()
			var dt = (now - last) * .001
			# Desktop focus changes can release synthetic keys during a ride.
			if not Input.is_key_pressed(KEY_W):
				key(KEY_W, true)
			if not Input.is_key_pressed(KEY_SHIFT):
				key(KEY_SHIFT, true)
			low = minf(low, root.scaling_3d_scale)
			high = maxf(high, root.scaling_3d_scale)
			times.append(dt)
			if dt > 33.334:
				over += 1
			if dt > 65.:
				print(id, " long frame ", snappedf(dt, .1), " ms at ", walker.position)
			last = now
		ticks_left = 0
		key(KEY_W, false)
		key(KEY_SHIFT, false)
		var distance = start.distance_to(walker.position)
		times.sort()
		var count = times.size()
		print("Window ", size, "   3D scale %d–%d%%" % [roundi(low*100.), roundi(high*100.)])
		if root.size != size:
			push_error("Window resized during ride at " + id)
			failed = true
		print("%s %.1f m, %.1f FPS, p50 %.1f p95 %.1f p99 %.1f max %.1f ms, %d/%d above 33.3 ms" % [
			id, distance, count * 1e6 / (last - t0), times[count / 2], times[int(count * .95)],
			times[int(count * .99)], times.back(), over, count])
		if distance < 70. or walker.fall or not walker.bike.visible:
			push_error("Incomplete ride at %s (mounted %s, fallen %s)" % [id, walker.bike.visible, walker.fall != null])
			failed = true
	# Let the audio mixer release the final engine and tyre loops after
	# collecting the last frame, including on a remote display with dummy audio.
	game.engines.muted = true
	game.engines.advance(0., game.city, game.walker, true)
	OS.delay_msec(125)
	await process_frame
	quit(int(failed))
