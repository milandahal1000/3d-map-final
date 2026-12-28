extends SceneTree

# Exercise the real controller and skeletons on an unobstructed, level test road.
class Street extends Node3D:
	var traffic = preload("res://traffic.gd").new()
	var detail = 1
	var crowd = preload("res://crowd.gd").new()

	func blocked(_p):
		return false

	func nearby_height(_p):
		return 0.

	func height_at(_x, _z, _lower := false):
		return 0.


var failures := 0
var city = Street.new()
var body = preload("res://walker.gd").new()
var camera = Camera3D.new()
var dt := 1. / 60.


func check(ok, message):
	if not ok:
		failures += 1
		push_error(message)


func _initialize():
	run.call_deferred()


func launch(speed):
	var person = city.crowd.walkers[0]
	body.place(0., 0., city, camera)
	body.grounded = true
	camera.rotation = Vector3.ZERO
	person.active = false
	check(body.toggle_bike(city, camera), "Mount on open ground")
	person.active = true
	person.actor.position = Vector3(0., 0., -signf(speed) * 1.38)
	person.segment = 0
	person.progress = 10.
	var start = person.actor.position
	body.bike.speed = speed
	body.move(Vector3.FORWARD * speed, camera, city, dt)
	check(person.fall != null and body.bike.visible, "Contact topples pedestrian and slows bike")
	if not person.fall:
		return 0.
	check(city.crowd.offended == person and city.crowd.apology > 0., "Pedestrian responds to impact")
	city.crowd.interact(body)
	check(not city.crowd.offended and city.crowd.speech[0].begins_with("Thanks"), "Rider can apologise once")
	var first = person.fall
	body.contacts(city, body.position, Vector2(0., -speed))
	check(first == person.fall, "No repeated kick while down")
	var distance = 0.
	for i in 300:
		if person.fall:
			city.crowd.advance_fall(person, dt, city)
			distance = maxf(distance, (start.z - person.actor.position.z) * signf(speed))
		elif person.returning:
			city.crowd.return_to_path(person, dt, city)
		if i == 36:
			var rig = person.actor.rig
			check(rig.get_bone_pose_position(rig.hips).y < 40., "Pedestrian is down")
	check(not person.fall and not person.returning, "Pedestrian recovers")
	return distance


func run():
	root.add_child(city)
	city.add_child(city.traffic)
	city.add_child(city.crowd)
	city.add_child(body)
	city.add_child(camera)
	var floor_body = StaticBody3D.new()
	var shape = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(80, 1, 80)
	shape.position.y = -.5
	floor_body.add_child(shape)
	city.add_child(floor_body)
	await physics_frame
	await physics_frame
	city.crowd.paths.pages[0] = PackedVector4Array([Vector4(0, -10, 0, 20), Vector4(0, 10, 20, 20)])
	var person = city.crowd.walkers[0]
	person.active = true
	person.actor.position = body.position + Vector3.FORWARD * 2.
	city.crowd.interact(body)
	check(person.actor.greeting > 0. and body.avatar.greeting > 0., "Both walkers greet")
	person.actor.animate(dt, 0., true, 0.)
	var animals = preload("res://animals.gd").new()
	city.add_child(animals)
	var game = {"city": city, "camera": camera, "walker": body, "mode": "walk"}
	body.grounded = true
	for i in 90:
		body.position = Vector3.FORWARD * i * .065
		animals.advance(game, dt)
	check(animals.dog.visible and animals.dog.position.z > body.position.z + 2., "Dog follows at a distance")
	check(animals.flight > 0. and animals.flock[0].position.y > 0., "Flock takes flight")
	body.position = Vector3(200, 0, 100)
	animals.advance(game, dt)
	check(not animals.dog.visible and animals.flight == 0., "Jump resets local animals")
	city.detail = 0
	animals.advance(game, dt)
	check(not animals.visible, "Low detail hides animals")
	var bus = city.traffic.Driver.new()
	bus.kind = city.traffic.BUS
	person.waiting = city.traffic.kerbs.keys().front()
	city.traffic.vehicles.append(bus)
	check(not city.crowd.boarding(person, city.traffic), "Keep waiting for the right stop")
	bus.served = person.waiting
	bus.dwell = 1.2
	check(city.crowd.boarding(person, city.traffic) and not person.active, "Board a stopped bus")
	city.traffic.vehicles.clear()
	var slow = launch(3.)
	var fast = launch(16.)
	check(slow > 0. and fast > slow * 3., "Impact distance increases with speed")
	check(launch(-3.) > 0., "Backing into someone pushes them behind the bike")
	print("Pedestrian travel at 3 and 16 m/s: %.2f and %.2f m" % [slow, fast])
	city.crowd.walkers[0].active = false
	var traffic = city.traffic
	for kind in traffic.MODELS.size():
		body.place(0., 0., city, camera)
		body.grounded = true
		traffic.vehicles.clear()
		check(body.toggle_bike(city, camera), "Remount")
		var car = traffic.Driver.new()
		car.kind = kind
		car.forward = Vector2.UP
		car.point = Vector2(0, -traffic.HALF_LENGTH[kind] - 1.15)
		car.speed = 3.
		car.pace = 1.
		traffic.vehicles.append(car)
		check(traffic.contact(Vector3(0, 6, -1), .4, Vector2.UP) == null, "Separate deck levels")
		var start = car.point
		body.bike.speed = 10.
		body.move(Vector3.FORWARD * 10., camera, city, dt)
		check(body.fall and body.fallen_bike and not body.bike.visible, "Rider thrown clear")
		var impact = body.fallen_bike.global_position
		check(not body.toggle_bike(city, camera), "Cannot remount while down")
		traffic.last = start
		traffic.refill = 10.
		for tick in 180:
			traffic.advance(dt, body.position, true)
			body.move(Vector3.ZERO, camera, city, dt)
		check(car.point == start and car.speed == 0., "Vehicle held during recovery")
		check(not body.fall and body.fallen_bike and not body.bike.visible, "Recover on foot")
		body.place(10., 0., city, camera)
		body.grounded = true
		check(not body.toggle_bike(city, camera), "Cannot summon a crashed bike from afar")
		check(body.fallen_bike.global_position.is_equal_approx(impact + Vector3.UP * .24),
				"Bike stays at the crash after moving away")
		body.place(1.9, 0., city, camera)
		body.grounded = true
		check(body.toggle_bike(city, camera) and not body.fallen_bike and body.bike.visible,
				"Pick up and ride from nearby open ground")
		for tick in 110:
			traffic.advance(dt, Vector3(10, 0, 0), false)
		check(car.stopped == 0. and car.speed > 0., "Driver resumes after hold")
	print("Impact failures = ", failures)
	quit(failures)
