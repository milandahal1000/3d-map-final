extends SceneTree

# One rendered frame per sample. Wall time includes simulation and presentation,
# with disk writes and camera warm-up outside the measured run.
const FRAMES = 180
var scene
var baseline := "--before" in OS.get_cmdline_user_args()
var captures := "--photos" in OS.get_cmdline_user_args()


func _initialize():
	run.call_deferred()


func frame_at(distance_m: float):
	if baseline:
		var bike = scene.fleet.active
		bike.at = Vector2(2884.4,1791.16) + bike.direction()*distance_m
		scene.here = bike.at
		scene.base_y = scene.tiles.ground(scene.here)
		scene.player.position = scene.tiles.point(scene.here)
		scene.motion = bike.direction()*6.
		bike.turns = -distance_m/.31
		scene.look(0.,true)
	else:
		scene.track(distance_m)


func photo(label):
	for i in 5:
		await process_frame
		RenderingServer.force_draw(true)
	var path = ProjectSettings.globalize_path("res://../screenshots/bazaar/"+label+".png")
	var err = root.get_texture().get_image().save_png(path)
	if err!=OK:
		push_error("Cannot write "+path)
		quit(1)
	print("Captured ",label)


func run():
	# A background window may process input without drawing. Submit each
	# frame explicitly and include presentation in the benchmark.
	RenderingServer.render_loop_enabled = false
	if DisplayServer.get_name()=="headless" or not "--test" in OS.get_cmdline_user_args():
		push_error("Use a real display and pass -- --test")
		quit(1)
		return
	scene = load("res://city.tscn" if baseline else "res://bazaar/street.tscn").instantiate()
	root.add_child(scene)
	if baseline:
		scene.sky.quality = 2
		scene.sky.period = 1
		scene.sky.apply()
		scene.hud.hide()
		scene.interact()
		scene.heading = 1.316
		scene.fleet.active.yaw = scene.heading
		scene.fleet.active.speed = 6.
		scene.relocate(Vector2(2884.4,1791.16))
	frame_at(0.)
	for i in 36:
		await process_frame
		RenderingServer.force_draw(true)
	if captures:
		if baseline:
			frame_at(18.)
			await photo("before")
		else:
			for label in scene.SHOTS:
				scene.shot(label)
				await photo(label)
	else:
		var times = []
		var calls := 0.
		var triangles := 0.
		var start = Time.get_ticks_usec()
		var last = start
		for i in FRAMES:
			frame_at(i*100./(FRAMES-1))
			await process_frame
			RenderingServer.force_draw(true)
			if Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)<1:
				push_error("Missing draw calls")
				quit(1)
				return
			var now = Time.get_ticks_usec()
			times.append((now-last)*.001)
			last = now
			calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			triangles += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		times.sort()
		print("Before" if baseline else "Bazaar"," ",root.size," scale ",root.scaling_3d_scale," frames ",FRAMES)
		print("FPS %.2f median %.2f ms p95 %.2f ms calls %d primitives %d" %
			[FRAMES*1e6/(last-start),times[FRAMES/2],times[ceil(FRAMES*.95)-1],calls/FRAMES,triangles/FRAMES])
	if baseline:
		scene.menu(1)
		OS.delay_msec(220)
	quit()
