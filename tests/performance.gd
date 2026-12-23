extends SceneTree

# Pass stop IDs or 'all' after -- for Medium only. Optional prefixes are 'night', 'rain' and 'rebuilt'.
const VALLEY = ["patan", "bhaktapur", "swayambhunath", "boudha"]
var deadline := 0
var walk := false


func _initialize():
	run.call_deferred()


func _process(_delta):
	if deadline and Time.get_ticks_msec() > deadline:
		push_error("Benchmark timed out waiting for rendering or tour progress")
		quit(1)
	return false


func run():
	var stops = Array(OS.get_cmdline_user_args())
	walk = "--walk" in stops
	stops.erase("--walk")
	if DisplayServer.get_name() == "headless" or "--capture" in stops:
		push_error("Run the benchmark with a graphical display and without --capture")
		quit(1)
		return
	var game = load("res://main.tscn").instantiate()
	root.gui_disable_input = true
	root.add_child(game)
	game.set_process_unhandled_input(false)
	await process_frame
	if not stops.is_empty() and stops[0] == "night":
		stops.pop_front()
		game.hour = 20.
	if not stops.is_empty() and stops[0] == "rain":
		stops.pop_front()
		game.rain = 1.
	game.light()
	if not stops.is_empty() and stops[0] == "rebuilt":
		stops.pop_front()
		game.toggle_rebuilt()
	print("Viewport ", root.size, " hour ", game.hour, " rain ", game.rain, " rebuilt ", game.city.rebuilt)
	if stops == ["all"]:
		stops = game.stops.keys()
	for stop in stops:
		if stop not in game.stops:
			push_error("Unknown stop " + stop)
			quit(1)
			return
	game.graphics(1)
	for stop in ["thamel"] + VALLEY if stops.is_empty() else stops:
		await measure_view(game, stop, "Medium")
	if stops.is_empty():
		game.graphics(0)
		for stop in VALLEY:
			await measure_view(game, stop, "Low")
		game.graphics(1)
		if not await measure_tour(game):
			quit(1)
			return
	quit()


func measure_view(game, stop, preset):
	deadline = Time.get_ticks_msec() + 15000
	game.visit(stop)
	if walk:
		game.switch_mode("walk")
	for i in 20:
		await RenderingServer.frame_post_draw
	var start = Time.get_ticks_usec()
	var frames = 0
	while Time.get_ticks_usec() - start < 1800000:
		await RenderingServer.frame_post_draw
		frames += 1
	var elapsed = Time.get_ticks_usec() - start
	print(
		(
			"%s %s %.1f FPS, %d draws, %d primitives, %d texture bytes"
			% [
				preset,
				stop,
				frames * 1000000. / elapsed,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
			]
		)
	)


func measure_tour(game):
	deadline = Time.get_ticks_msec() + 15000
	game.visit("new_baneshwor")
	for i in 36:
		await RenderingServer.frame_post_draw
	for dest in VALLEY:
		deadline = Time.get_ticks_msec() + 15000
		var origin = game.selected
		game.selected = dest
		game.switch_mode("tour")
		var start = Time.get_ticks_usec()
		var last = start
		var samples = []
		var draws = 0.
		while game.tour_time < 2.8:
			await RenderingServer.frame_post_draw
			var now = Time.get_ticks_usec()
			if not root.has_focus() or game.mode != "tour":
				push_error("Tour interrupted. Keep the benchmark window focused")
				return false
			samples.append((now - last) * .001)
			last = now
			draws = maxf(draws, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		samples.sort()
		var fps = samples.size() * 1000000. / (last - start)
		print(
			(
				"Medium %s to %s %.1f FPS, p95 %.1f ms, max %.1f ms, %d peak draws"
				% [origin, dest, fps, samples[floori(samples.size() * .95)], samples.back(), draws]
			)
		)
		for i in 20:
			await RenderingServer.frame_post_draw
	return true
