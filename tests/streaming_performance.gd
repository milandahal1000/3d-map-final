extends SceneTree

# Compare the same street views on a graphical display. Menu time is excluded.
func _initialize():
	run.call_deferred()


func run():
	if DisplayServer.get_name() == "headless":
		push_error("Run on a graphical display with VSync disabled.")
		quit(1)
		return
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process_unhandled_input(false)
	print("Ready ms ", Time.get_ticks_msec(), " static bytes ", OS.get_static_memory_usage())
	game.graphics(1)
	# Keep historical screenshot and geometry comparisons at native resolution.
	game.options.scale = game.FrameBudget.NATIVE
	game.apply_graphics()
	var weather = "--weather" in OS.get_cmdline_user_args()
	var warmup = 25 if weather else 30
	var frames = 32 if weather else 60
	for id in ["asan", "patan", "bhaktapur", "kalimati", "kasthamandap"]:
		game.visit(id)
		game.switch_mode("walk")
		if weather:
			game.hour = 17.2 if id in ["bhaktapur", "kalimati"] else 12.2
			game.rain = 1. if id == "kalimati" else 0.
			game.light()
			game.hud.hide()
		for i in warmup:
			await RenderingServer.frame_post_draw
		if "--screenshots" in OS.get_cmdline_user_args():
			root.get_texture().get_image().save_png("user://streaming-" + id + ".png")
		var start = Time.get_ticks_msec()
		for i in frames:
			await RenderingServer.frame_post_draw
		print(id, " FPS ", frames * 1000. / (Time.get_ticks_msec() - start),
			" draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			" primitives ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
