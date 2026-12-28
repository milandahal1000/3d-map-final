extends SceneTree

func _initialize():
	run.call_deferred()


func run():
	var g = preload("res://city.tscn").instantiate()
	root.add_child(g)
	g.sky.quality = 0 if "--low" in OS.get_cmdline_user_args() else 1
	g.sky.apply()
	g.interact()
	if not g.fleet.active:
		push_error("Missing starting motorbike")
		quit(2)
		return
	var bike = g.fleet.active
	bike.at = Vector2(2802.55,1780.45)
	bike.yaw = 1.321
	g.relocate(bike.at)
	for i in 36:
		await process_frame
	var start = bike.at
	var times = []
	var last = Time.get_ticks_usec()
	var before = last
	var tris = 0
	var calls = 0
	for i in 125:
		# Advance the same controller in fixed substeps, rendering live traffic.
		if g.fleet.active:
			for j in 4:
				g.move(1./60.,1. if bike.speed<13. else 0.,0.,false,false)
		await process_frame
		var now = Time.get_ticks_usec()
		times.append((now-last)*.001)
		last = now
		calls += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		tris += int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	times.sort()
	print("Drive ",root.size," quality ",g.sky.quality," scale ",root.scaling_3d_scale," distance ",start.distance_to(bike.at))
	print("FPS %.2f p50 %.2f ms p95 %.2f ms calls %d primitives %d"%[125000000./(last-before),times[62],times[118],calls/125,tris/125])
	g.menu(1)
	OS.delay_msec(180)
	quit(int(start.distance_to(bike.at)<70. or not g.fleet.active))
