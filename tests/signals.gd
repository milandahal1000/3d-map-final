extends SceneTree

# Verify the visible lamps as well as the CPU stop logic on a real Jagati approach.
class Street extends Node3D:
	func height_at(_x, _z, lower := false):
		assert(lower, "Signal poles should stand on the street under an overpass")
		return 0.


func _initialize():
	run.call_deferred()


func run():
	if DisplayServer.get_name() == "headless":
		push_error("The lamp colour test needs a graphical display.")
		quit(1)
		return
	var city = Street.new()
	root.add_child(city)
	var traffic = Node3D.new()
	city.add_child(traffic)
	var lights = preload("res://signals.gd").new()
	traffic.add_child(lights)
	lights.setup()
	var camera = Camera3D.new()
	root.add_child(camera)
	var line = Vector2(12765.8573, 4315.0934)
	var tile = Vector2i((line / lights.TILE).floor())
	var matches = []
	var rows = lights.tiles.read(tile).to_float32_array()
	for i in range(0, rows.size(), 6):
		var point = Vector2(rows[i], rows[i + 1])
		if point.distance_to(line) < .01:
			matches.append([point, Vector2(rows[i + 2], rows[i + 3]).normalized(), rows[i + 4], rows[i + 5]])
	if matches.size() != 1:
		push_error("Missing Jagati east approach")
		quit(1)
		return
	var arm = matches[0]
	var dir = arm[1]
	var p = arm[0] + dir.orthogonal() * (arm[2] + .3)
	var head = Vector3(p.x, 3.34, p.y)
	var toward = Vector3(dir.x, 0., dir.y)
	camera.look_at_from_position(head - toward * 4., head)
	lights.clock = -arm[3]
	var failures = 0
	# Sample green, amber, all-red, opposing green, then our next green.
	for step in [[4., 2], [8., 1], [2., 0], [4., 0], [13., 2]]:
		lights.advance(step[0])
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var frame = root.get_texture().get_image()
		for i in 3:
			var bulb = head + Vector3.UP * ((1 - i) * .46) - toward * .21
			var uv = camera.unproject_position(bulb) / root.get_visible_rect().size
			var color = frame.get_pixelv(Vector2i(uv * Vector2(frame.get_size())))
			var red = color.r > .65
			var green = color.g > .65
			if red != (i == step[1] and i != 2) or green != (i == step[1] and i != 0):
				push_error("Expected lamp %d, lamp %d rendered %s" % [step[1], i, color])
				failures += 1
		if lights.must_stop(arm[3], 12., 4.) != (step[1] != 2):
			push_error("Driver decision disagrees with lamp")
			failures += 1
	print("Traffic lamp rendering failures = ", failures)
	quit(failures)
