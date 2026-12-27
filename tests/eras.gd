extends SceneTree

var failures := 0


func _initialize():
	run.call_deferred()


func check(ok, message):
	if not ok:
		failures += 1
		push_error(message)


func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	var city = game.city
	await physics_frame
	check(city.infill == null, "historic streets have no modern layer")
	game.toggle_modern()
	check(city.modern and city.rebuilt and not city.after, "modern date")
	check(city.infill.building_count == 24322, "modern inventory")
	check(city.live_sites.kasthamandap[0] == city.Period.REBUILT, "restored Kasthamandap")
	check("2026" in game.photo.view_data().date, "photo metadata")
	for id in ["kalimati", "patan", "bhaktapur", "jagati"]:
		game.visit(id)
		game.switch_mode("walk")
		for frame in 6:
			await physics_frame
		check(game.walker.grounded, id + " landing")
		check(city.infill.active.size() < 160, id + " bounded neighbourhood")
		print(id, " active modern cells ", city.infill.active.size())
	check(not city.infill.active.is_empty(), "loads contemporary buildings around Jagati")
	game.toggle_modern()
	check(city.period == city.Period.BEFORE and not city.infill, "retire modern geometry")
	game.compare()
	game.toggle_modern()
	game.toggle_modern()
	check(city.after, "return to comparison date")
	# Let the audio mixer release the traffic loops before the scene is freed.
	game.engines.muted = true
	game.engines.advance(0., city, game.walker, true)
	OS.delay_msec(125)
	await process_frame
	print("Era failures = ", failures)
	quit(failures)
