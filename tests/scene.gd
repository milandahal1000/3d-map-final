extends SceneTree

var failures := 0


func check(ok, message):
	if not ok:
		push_error(message)
		failures += 1


func key(code, pressed):
	var event = InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func click(pos):
	for value in [true, false]:
		var e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = pos
		e.pressed = value
		root.push_input(e, true)


func _initialize():
	run.call_deferred()


func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame
	check(game.city.count == 2241 and game.city.models.size() == 12, "city loads")
	check(game.city.in_pond(Vector2(870, -420)) and not game.city.in_pond(Vector2(830, -428.55)), "pond and bridge")
	var mid = game.hud.size.x * .5
	click(Vector2(mid + 113, 46))
	check(game.city.after, "after button")
	click(Vector2(mid - 113, 46))
	check(not game.city.after, "before button")
	click(Vector2(game.hud.size.x - 148, 46))
	check(game.hud.page == "map", "map button")
	key(KEY_ESCAPE, true)
	key(KEY_ESCAPE, false)
	check(game.hud.page == "", "dismiss map")
	for id in game.SPAWNS:
		var pair = game.city.models[id]
		var record = game.sites[id]
		check(record.photo_count >= 10 and record.sources.size() >= 2, id + " references")
		check(pair.size() == (1 if record.damage_2015 == "unknown" else 2), id + " damage variants")
		game.visit(id, true)
		check(game.hud.page == "info", id + " panel")
		game.switch_mode("walk")
		for tick in 5:
			await physics_frame
		check(game.walker.is_on_floor(), id + " entry stands on ground")
		check(absf(game.camera.position.y - game.walker.position.y - 1.65) < .001, id + " eye height")
		if id in ["kal_bhairav", "dharahara", "maju_dega", "gaddi_baithak"]:
			var hit = game.city.pick(game.camera, root.get_visible_rect().size * .5)
			check(hit == id, id + " centre pick returned " + hit)
		var viewpoint = game.camera.transform
		game.compare()
		check(pair[-1].visible and (pair.size() == 1 or not pair[0].visible), id + " damage switch")
		check(game.camera.transform == viewpoint, id + " view preserved")
		game.compare()
		check(pair[0].visible, id + " restore")
	game.home()
	key(KEY_G, true)
	key(KEY_G, false)
	await physics_frame
	check(game.mode == "walk", "G shortcut")
	var from = game.walker.position
	var target = Vector3(-36, from.y, -19)
	game.camera.look_at(target + Vector3.UP * 1.65)
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	for tick in 199:
		await physics_frame
	var delta = game.walker.position.distance_to(target)
	check(delta < .45, "Yogbir Singh Marg walk, miss distance " + str(delta))
	game.camera.look_at(game.city.pins.maju_dega + Vector3.UP * 1.65)
	for tick in 265:
		await physics_frame
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	var distance = game.walker.position.distance_to(game.city.pins.maju_dega)
	check(distance > 12. and distance < 15., "temple wall collision, distance " + str(distance))
	game.home()
	game.switch_mode("tour")
	for i in 12:
		check(game.selected == game.SPAWNS.keys()[i], "tour stop " + str(i))
		game.tour_time = 10.
		await physics_frame
	check(game.mode == "orbit", "tour completion")
	for ne in [true, false]:
		game.nepali = ne
		for page in ["map", "info", "settings", "credits"]:
			game.hud.panel(page)
			await process_frame
			check(game.hud.page == page, page + " panel")
			game.hud.close()
	for i in 3:
		game.graphics(i)
	game.rain = true
	game.hour = 17.
	game.light()
	print("Scene checks complete. Failures = ", failures)
	quit(failures)
