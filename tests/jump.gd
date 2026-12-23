extends SceneTree

const DT := 1. / 60.
const RUN := Vector3.RIGHT * 5.
var body = preload("res://walker.gd").new()
var camera := Camera3D.new()
var failures := 0
var barrier := false


func _initialize():
	run.call_deferred()


func blocked(point):
	return barrier and point.x > -3.2


func height_at(_x, _z):
	return 0.


func check(ok, message):
	if not ok:
		push_error(message)
		failures += 1


func tick(direction := Vector3.ZERO):
	await physics_frame
	body.move(direction, camera, self, DT)


func start():
	body.place(-3.45, 0., self, camera)
	for i in 6:
		await tick()
	check(body.grounded, "Walker should settle on the left platform")


func flight(label, direction := Vector3.ZERO, tap := false, press_tick := -1):
	var takeoff = body.position.y
	var apex = 0.
	var states = []
	for elapsed in 60:
		if tap and elapsed == 4:
			body.release_jump()
		if elapsed == press_tick:
			body.release_jump()
			body.jump()
		await tick(direction)
		var state = body.avatar.state
		if states.is_empty() or states.back() != state:
			states.append(state)
		apex = maxf(apex, body.position.y - takeoff)
		if body.grounded:
			if label == "Held":
				var anim = body.avatar.State
				check(states == [anim.JUMP_START, anim.AIRBORNE, anim.FALL, anim.LAND], "Jump animation order")
			print("%s  %.3f m  %.3f s" % [label, apex, (elapsed + 1) * DT])
			if tap:
				check(apex > 0. and apex < body.JUMP_HEIGHT * .8, "Early release cuts the ascent")
			else:
				check(absf(apex - body.JUMP_HEIGHT) < .08, label + " apex")
			return elapsed + 1
	check(false, label + " did not land")
	return 0


func run():
	check(Engine.physics_ticks_per_second == 60, "Expected 60 Hz physics")
	# Platforms meet the y=0 plane with a 1.8 m gap between the two ledges.
	for side in [-1, 1]:
		var platform = StaticBody3D.new()
		var collision = CollisionShape3D.new()
		collision.shape = BoxShape3D.new()
		collision.shape.size = Vector3(10, 1, 5)
		platform.position = Vector3(5.9 * side, -.5, 0)
		platform.add_child(collision)
		root.add_child(platform)
	root.add_child(camera)
	root.add_child(body)

	await start()
	body.jump()
	var duration = await flight("Held")
	var rig = body.avatar.rig
	var squat = 0.
	for i in 14:
		await tick()
		check(body.grounded, "Holding Space repeated the jump")
		squat = maxf(squat, 92.3 - rig.get_bone_pose_position(rig.hips).y)
		for leg in rig.legs:
			var ankle = rig.get_bone_global_pose(leg[2])
			for z in [-19, 7]:
				var sole = ankle * Vector3(0, -9, z)
				check(absf(sole.y) < .1, "Keep heel and toe planted through impact")
	check(squat > 10. and body.avatar.state == body.avatar.State.IDLE, "Landing compresses and recovers")
	body.release_jump()
	body.jump()
	var short_duration = await flight("Tap", Vector3.ZERO, true)
	check(short_duration < duration, "Tap should have shorter airtime")

	for early in [3, 6, 7, 8]:
		body.release_jump()
		body.jump()
		await flight("Before buffer (%d ticks)" % early, Vector3.ZERO, false, duration - early)
		if early <= 6:
			await flight("Buffered (%d ticks)" % early)
		else:
			await tick()
			check(body.grounded, "Expired jump buffer triggered a jump")

	await start()
	for i in 28:
		await tick(RUN)
	check(body.grounded and body.position.x < -.9, "Takeoff on the left platform")
	body.jump()
	await flight("Running gap", RUN)
	check(body.position.x > .9, "Running jump should clear the gap")

	for delay in [3, 6, 7, 8]:
		await start()
		var direction = Vector3.RIGHT * 2.
		for i in 100:
			await tick(direction)
			if not body.grounded:
				break
		check(not body.grounded and body.velocity.y <= 0., "Stepping off should start a fall")
		# The first unsupported tick already elapsed since the last ground contact.
		for i in delay - 1:
			await tick(direction)
		body.jump()
		if delay <= 6:
			await flight("Coyote (%d ticks)" % delay, RUN)
			check(body.position.x > .9, "Coyote jump should clear the gap")
		else:
			for i in 90:
				await tick()
				check(-body.MAX_FALL_SPEED <= body.velocity.y and body.velocity.y < 0.,
					"Late jump or uncapped fall")
			check(is_equal_approx(body.velocity.y, -body.MAX_FALL_SPEED), "Terminal velocity")

	body.jump()
	await start()
	check(body.velocity == Vector3.ZERO, "Placement should clear fall velocity and queued jump")
	barrier = true
	for i in 20:
		await tick(Vector3(2, 0, 2))
	check(body.position.x <= -3.2 and body.position.z > .45 and body.grounded, "Slide along blocked edge")
	print("Jump test failures: ", failures)
	quit(int(failures > 0))
