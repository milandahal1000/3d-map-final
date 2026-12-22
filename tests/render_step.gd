extends SceneTree


func _initialize():
	run.call_deferred()


func run():
	if DisplayServer.get_name() == "headless":
		push_error("The screenshot check needs a graphical display.")
		quit(1)
		return
	root.gui_disable_input = true
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process_unhandled_input(false)
	await physics_frame
	game.hud.visible = false
	game.graphics(1)
	game.camera.position = Vector3(-1730., game.city.height_at(-1730., -1330.) + 62., -1330.)
	game.camera.look_at(Vector3(-1579., game.city.height_at(-1579., -1245.) - 9., -1245.))
	game.city.districts.stream(game.camera.position)
	await capture("step2")


func capture(label):
	for i in 25:
		await RenderingServer.frame_post_draw
	var start = Time.get_ticks_usec()
	var frames = 0
	while Time.get_ticks_usec() - start < 3200000:
		await RenderingServer.frame_post_draw
		frames += 1
	var fps = frames * 1000000. / (Time.get_ticks_usec() - start)
	var folder = ProjectSettings.globalize_path("res://").path_join("../screenshots").simplify_path()
	var result = DirAccess.make_dir_recursive_absolute(folder)
	if result == OK:
		result = root.get_texture().get_image().save_png(folder.path_join(label + ".png"))
	print("%s %s %.1f FPS, screenshot %s" % [label, root.size, fps, error_string(result)])
	quit(0 if result == OK else 1)
