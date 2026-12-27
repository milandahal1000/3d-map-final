extends SceneTree

# Measure delivered frames, including simulation and streaming, with the actual
# rider controls, HUD, weather and collision logic. A stopped bike invalidates a run.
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
	physics_frame.connect(func(): game.simulate(1. / Engine.physics_ticks_per_second, true))
	var args = OS.get_cmdline_user_args()
	game.graphics(0 if "--low" in args else 1)
	var failed = false
	for id in ["kalimati", "tundikhel", "new_baneshwor"]:
		game.visit(id)
		game.switch_mode("walk")
		game.rain = 1. if id == "kalimati" else 0.
		game.hour = 12. if id == "tundikhel" else 17.14
		game.light()
		for i in 45:
			await RenderingServer.frame_post_draw
		var walker = game.walker
		if not walker.toggle_bike(game.city, game.camera):
			push_error("Cannot mount at " + id)
			failed = true
			continue
		game.hud.refresh()
		for i in 25:
			await RenderingServer.frame_post_draw
		var start = walker.position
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
			times.append(dt)
			if dt > 33.334:
				over += 1
			if dt > 65.:
				print(id, " long frame ", snappedf(dt, .1), " ms at ", walker.position)
			last = now
		key(KEY_W, false)
		key(KEY_SHIFT, false)
		var distance = start.distance_to(walker.position)
		times.sort()
		var count = times.size()
		print("%s %.1f m, %.1f FPS, p50 %.1f p95 %.1f p99 %.1f max %.1f ms, %d/%d above 33.3 ms" % [
			id, distance, count * 1e6 / (last - t0), times[count / 2], times[int(count * .95)],
			times[int(count * .99)], times.back(), over, count])
		if distance < 40. or walker.fall:
			push_error("Incomplete ride at " + id)
			failed = true
	quit(int(failed))
