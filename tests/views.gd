extends SceneTree

var game
var failures = 0

func _initialize():
	run.call_deferred()


func capture(label):
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path("res://../build/"+label+".png"))
	print(label," ",Engine.get_frames_per_second()," FPS, draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))


func run():
	game = preload("res://city.tscn").instantiate()
	root.add_child(game)
	for i in 30:
		await process_frame
	game.note_time = 0.
	await capture("walk")
	for k in [1,2,3]:
		var vehicle = game.fleet.vehicles[k-1]
		game.relocate(vehicle.at+Vector2(-.34,1.28))
		game.interact()
		if game.fleet.active!=vehicle:
			push_error("Entry failed "+str(k))
			failures += 1
			continue
		for j in 2:
			await capture("view%d-%d"%[k,j])
			game.change_view()
		game.interact()
	game.sky.period = 2
	game.rain = 1.
	game.sky.apply()
	await capture("rain")
	game.menu(2)
	await capture("map")
	if game.tiles.doc.citywide:
		game.menu(0)
		game.start()
		game.here = Vector2(-1579,-1244)
		game.tiles.load_near(game.here,Vector2.ZERO,true)
		game.rain = 0.
		game.intro = 6.
		game.sky.period = 1
		game.sky.apply()
		game.opening(0.)
		for i in 20:
			await process_frame
		await capture("opening")
	game.menu(1)
	OS.delay_msec(210)
	quit(failures)
