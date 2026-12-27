extends SceneTree

# Bake once on a graphical display. The six transparent faces separate buildings
# from sky so the runtime can shade the sky with the live weather and hour.
# godot --path godot --script ../scripts/bake_street_probe.gd
const DIRECTIONS = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]


func _initialize():
	bake.call_deferred()


func bake():
	if DisplayServer.get_name() == "headless":
		push_error("Use a graphical display to bake the street probe")
		quit(1)
		return
	var capture = SubViewport.new()
	capture.size = Vector2i(256, 256)
	capture.transparent_bg = true
	capture.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(capture)
	var game = load("res://main.tscn").instantiate()
	capture.add_child(game)
	game.set_process_unhandled_input(false)
	game.visit("kalimati")
	game.hour = 12.2
	game.rain = 0.
	game.light()
	game.hud.hide()
	game.smoothing.hide()
	for surface in [game.city.facade, game.city.ground, game.city.traffic.surface]:
		surface.set_shader_parameter("probe_enabled", false)
	for i in 60:
		await RenderingServer.frame_post_draw
	game.process_mode = Node.PROCESS_MODE_DISABLED
	for node in [game.city.contacts, game.city.traffic, game.animals, game.walker, game.shafts]:
		node.hide()
	for person in game.city.crowd.walkers:
		person.actor.hide()
	game.env.background_mode = Environment.BG_COLOR
	game.env.background_color = Color.TRANSPARENT
	game.env.glow_enabled = false
	game.camera.fov = 90.
	game.camera.position = game.walker.position + Vector3.UP * 1.7
	var faces: Array[Image] = []
	for dir in DIRECTIONS:
		var up = Vector3.UP if dir.y == 0. else Vector3.FORWARD * dir.y
		game.camera.look_at(game.camera.position + dir, up)
		for i in 3:
			await RenderingServer.frame_post_draw
		var face = capture.get_texture().get_image()
		face.convert(Image.FORMAT_RGBA8)
		face.flip_x()
		faces.append(face)
	if faces[2].get_pixel(128, 128).a > .01 or faces[3].get_pixel(128, 128).a < .99:
		push_error("Street capture lost its sky mask")
		quit(1)
		return
	# Save CPU images directly. The compatibility renderer cannot reliably read
	# all six faces back from an uploaded Cubemap when saving a .res file.
	var sheet = Image.create(6 * 256, 256, false, Image.FORMAT_RGBA8)
	for i in faces.size():
		sheet.blit_rect(faces[i], Rect2i(0, 0, 256, 256), Vector2i(i * 256, 0))
	quit(sheet.save_png("res://map/street_probe.png"))
