extends SceneTree

const Fleet = preload("res://traffic.gd")
var failed := false


class FlatStreet extends Node3D:
	func height_at(_x, _z, _road):
		return 0.


func _initialize():
	run.call_deferred()


func check(ok: bool, message: String):
	if not ok:
		failed = true
		push_error(message)


func check_axles(mesh: Mesh, kind: int):
	var arrays = mesh.surface_get_arrays(0)
	var positions = arrays[Mesh.ARRAY_VERTEX]
	var pivots = arrays[Mesh.ARRAY_TEX_UV]
	var body := 0
	var front := 0
	var rear := 0
	var radius = Fleet.WHEEL_RADIUS[kind]
	var max_error := 0.
	for i in positions.size():
		var pivot = pivots[i]
		if pivot.x <= .1:
			body += 1
			continue
		var point = Vector2(positions[i].y, positions[i].z)
		max_error = maxf(max_error, absf(pivot.x - radius))
		max_error = maxf(max_error, point.distance_to(pivot) - radius)
		if pivot.y < 0.:
			front += 1
		else:
			rear += 1
	check(mesh.get_surface_count() == 1 and mini(front, rear) > 100 and body > 100,
			"Vehicle %d needs two rolling axles and a fixed body in one surface" % kind)
	check(max_error < .003, "Vehicle %d axle error %.4f m" % [kind, max_error])


func sample(batch: MultiMesh, turns: float) -> Image:
	batch.set_instance_color(0, Color(1., 1., 1., turns))
	for i in 3:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func run():
	if DisplayServer.get_name() == "headless":
		push_error("Wheel motion requires a graphical display")
		quit(1)
		return
	var fleet = Fleet.new()
	var street = FlatStreet.new()
	street.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(street)
	street.add_child(fleet)
	for kind in Fleet.MODELS.size():
		check_axles(fleet.batches[kind].mesh, kind)
	var batch = fleet.batches[Fleet.HATCHBACK]
	batch.set_instance_transform(0, Transform3D.IDENTITY)
	batch.set_instance_custom_data(0, Color.STEEL_BLUE)
	batch.visible_instance_count = 1
	var camera = Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.
	var axle = Vector3(0., Fleet.WHEEL_RADIUS[0], -Fleet.AXLE[0])
	camera.look_at_from_position(axle + Vector3.RIGHT * 3., axle)
	var sun = DirectionalLight3D.new()
	root.add_child(sun)
	sun.look_at(Vector3(-1., -.4, 0.))
	# Rotate half the gap between two spokes. A second frame at that phase
	# must stay still, and the door above the wheel must never move.
	var start = await sample(batch, 0.)
	var rolled = await sample(batch, 1. / 12.)
	var stopped = await sample(batch, 1. / 12.)
	var changed := 0
	var outside := 0
	var size = start.get_size()
	for y in range(0, size.y, 3):
		for x in range(0, size.x, 3):
			if absf(start.get_pixel(x, y).r - rolled.get_pixel(x, y).r) > .06:
				if Vector2(x, y).distance_to(Vector2(size) * .5) > size.y * .29:
					outside += 1
				else:
					changed += 1
	check(changed > size.y * size.y * .0004 and outside == 0, "Only wheel spokes should move")
	check(rolled.get_data() == stopped.get_data(), "Stopped wheels should be stationary")
	print("Checked %d models, %d samples moved on wheel, %d outside" % [Fleet.MODELS.size(), changed, outside])
	quit(int(failed))
