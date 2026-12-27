extends SceneTree

const Lights = preload("res://vehicle_lights.gd")
const Fleet = preload("res://traffic.gd")
var lights = Lights.new()
var failures := 0


func _initialize():
	run.call_deferred()


func check(ok, message):
	if not ok:
		push_error(message)
		failures += 1


func sample(brakes: float) -> Color:
	lights.vehicle(Transform3D.IDENTITY, Fleet.BIKE, brakes, 1.)
	lights.submit()
	for i in 3:
		await RenderingServer.frame_post_draw
	var frame = root.get_texture().get_image()
	return frame.get_pixelv(frame.get_size() / 2)


func run():
	if DisplayServer.get_name() == "headless":
		push_error("Lamp visibility requires a graphical display")
		quit(1)
		return
	var street = MultiMeshInstance3D.new()
	root.add_child(street)
	street.add_child(lights)
	var camera = Camera3D.new()
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color.BLACK
	root.add_child(camera)
	lights.power = 1.
	var pose = Transform3D(Basis(Vector3.UP, .73), Vector3(15., 4., -1.))
	for kind in Fleet.MODELS.size():
		lights.vehicle(pose, kind, 1., 1.)
		var pair = kind in Fleet.TWO_WHEELERS
		check(lights.count == (2 if pair else 4), "Lamp count for model %d" % kind)
		var front = pose.affine_inverse() * lights.multimesh.get_instance_transform(0).origin
		var tail = pose.affine_inverse() * lights.multimesh.get_instance_transform(lights.count-1).origin
		check(front.z < -.5 and tail.z > .5 and front.y > .5 and tail.y > .5, "Lamp orientation")
		lights.submit()
	for i in Fleet.LIMIT:
		lights.vehicle(pose, Fleet.BUS, 1., 1.)
	lights.vehicle(pose, Fleet.BIKE, 1., 1.)
	lights.submit()
	check(lights.count == 0 and lights.multimesh.visible_instance_count == 4 * Fleet.LIMIT + 2,
			"Full traffic batch leaves two lenses for the rider")
	var tail = Lights.TAILS[Fleet.BIKE]
	camera.look_at_from_position(tail + Vector3.BACK * 3., tail)
	var idle = await sample(0.)
	var stopped = await sample(1.)
	check(idle.r > .05 and stopped.r > idle.r + .1 and stopped.r > stopped.g * 2., "Brake brightens red lens")
	var wall = MeshInstance3D.new()
	wall.mesh = BoxMesh.new()
	wall.position = tail + Vector3.BACK * 1.4
	root.add_child(wall)
	var covered = await sample(1.)
	check(covered.r < .025, "A wall hides the lamp")
	wall.hide()
	var front = Lights.LENSES[Fleet.BIKE] * Vector3(1., 1., -1.)
	camera.look_at_from_position(front + Vector3.FORWARD * 3., front)
	var headlight = await sample(0.)
	check(headlight.g > .2 and headlight.g > headlight.b, "Warm headlight visible from the front")
	lights.power = 0.
	var off = await sample(1.)
	check(off.r < .025, "Brake glow hidden from the front in daylight")
	print("Vehicle lamp failures = ", failures)
	quit(int(failures > 0))
