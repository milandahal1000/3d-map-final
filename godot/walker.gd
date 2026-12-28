extends CharacterBody3D

const GRAVITY := 24.0
const JUMP_HEIGHT := 1.10
const COYOTE_TIME := 0.10
const JUMP_BUFFER_TIME := 0.10
const RELEASE_FACTOR := 0.45
const FALL_MULTIPLIER := 1.65
const MAX_FALL_SPEED := 22.0
const GROUND_ACCELERATION := 36.0
const AIR_ACCELERATION := 15.0
const FOLLOW_DISTANCE := 4.2
const PICKUP_RANGE := 2.6

var fall
var fallen_bike: Node3D
var dropping := false
var impact_y: float
var last_vehicle
var feet := ShapeCast3D.new()
var grounded := false
var grace_ticks := 0
var buffered_ticks := 0
var jump_held := false
var can_cut := false
var avatar = preload("res://pedestrian.gd").new()
var bike = preload("res://motorbike.gd").new()
var cockpit: Node3D
var headlamp = SpotLight3D.new()
var shadow = MeshInstance3D.new()
var step_off := 0.
var first_person := false
var arm := FOLLOW_DISTANCE
var floor_y := 0.
var probe := PhysicsShapeQueryParameters3D.new()


func _ready():
	# Keep camera and water rays clear of the player.
	collision_layer = 0
	var collision = CollisionShape3D.new()
	collision.shape = CapsuleShape3D.new()
	collision.shape.radius = .32
	collision.shape.height = 1.79
	collision.position.y = .905
	add_child(collision)
	floor_snap_length = .12
	# Sweep the underside of the capsule, ending 3.5 cm below the soles.
	feet.shape = SphereShape3D.new()
	feet.shape.radius = .30
	feet.position.y = .41
	feet.target_position = Vector3.DOWN * .145
	feet.enabled = false
	add_child(feet)
	floor_constant_speed = true
	probe.shape = SphereShape3D.new()
	probe.shape.radius = .18
	add_child(avatar)
	avatar.add_child(bike)
	headlamp.spot_range = 32.
	headlamp.spot_angle = 26.
	headlamp.spot_angle_attenuation = 1.85
	headlamp.light_color = Color("ffe3ad")
	headlamp.light_energy = 0.
	headlamp.hide()
	add_child(headlamp)
	shadow.mesh = preload("res://markets.gd").contact_shadow()
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	hide()


func end_fall():
	if dropping:
		set_lean(1.)
		dropping = false
	avatar.rig.helmet(false)
	avatar.reset()
	velocity = Vector3.ZERO
	fall = null


func dismount():
	step_off = 0.
	if cockpit:
		cockpit.hide()
	headlamp.hide()
	bike.reset_pose()
	if fall:
		end_fall()
	last_vehicle = null
	if not bike.visible:
		return
	bike.parked_hit = Vector2.ZERO
	bike.hide()
	avatar.rig.helmet(false)
	bike.speed = 0.
	bike.steer = 0.
	velocity.x = 0.
	velocity.z = 0.
	avatar.rotation = Vector3.UP * avatar.rotation.y
	avatar.reset()


func set_lean(amount: float):
	fallen_bike.rotation.z = -1.37 * amount
	fallen_bike.position.y = impact_y + .24 * amount


func near_bike() -> bool:
	return fallen_bike != null and position.distance_squared_to(fallen_bike.global_position) <= PICKUP_RANGE ** 2


func toggle_bike(city, camera) -> bool:
	if fall:
		return false
	if bike.visible:
		dismount()
		step_off = .35
	elif grounded and (not fallen_bike or near_bike()) and bike.fits(city, position, camera.rotation.y):
		if fallen_bike:
			# Leave the bike down if a wall or railing separates it from the rider.
			var ray = PhysicsRayQueryParameters3D.create(position + Vector3.UP,
					fallen_bike.global_position + Vector3.UP * .45, 1)
			if get_world_3d().direct_space_state.intersect_ray(ray):
				return false
			fallen_bike.hide()
			fallen_bike.queue_free()
			fallen_bike = null
		buffered_ticks = 0
		jump_held = false
		grace_ticks = 0
		velocity = Vector3.ZERO
		avatar.rotation.y = camera.rotation.y
		bike.show()
		bike.mounting = 1.
		avatar.rig.helmet(true)
		bike.update_pose(city, Vector2.ZERO, 0.)
	else:
		return false
	follow(camera)
	return true


func place(x, z, city, camera, target = null):
	dismount()
	position = Vector3(x, city.height_at(x, z) + .02, z)
	floor_y = position.y
	velocity = Vector3.ZERO
	grounded = false
	grace_ticks = 0
	buffered_ticks = 0
	jump_held = false
	can_cut = false
	avatar.reset()
	if target != null:
		camera.look_at_from_position(position + Vector3.UP * 1.65, target)
		avatar.rotation.y = camera.rotation.y
		if not first_person:
			camera.rotation.x = clampf(camera.rotation.x - .18, -.38, -.11)
	follow(camera)
	show()


func jump():
	if bike.visible or fall:
		return
	buffered_ticks = roundi(JUMP_BUFFER_TIME * Engine.physics_ticks_per_second)
	jump_held = true


func release_jump():
	jump_held = false


func supported(city) -> bool:
	if not is_on_floor():
		return false
	feet.force_shapecast_update()
	for i in feet.get_collision_count():
		if feet.get_collision_normal(i).y >= cos(floor_max_angle):
			return true
	# Far from the origin a short shape sweep can miss the sloping triangle under
	# the capsule. Confirm its bottom sphere against the same plane as the floor hit.
	var normal = get_floor_normal()
	var gap = position.y + .33 - city.nearby_height(position)
	return normal.y >= cos(floor_max_angle) and absf(gap * normal.y - .32) < .025


func follow(camera, delta := 0.):
	var eye = position + Vector3.UP * (1.54 if bike.visible else 1.65)
	if bike.visible:
		eye.y += avatar.position.y * .52
		eye -= avatar.basis.x * avatar.rotation.z * .24
		headlamp.position = avatar.position - avatar.basis.z * .78 + Vector3.UP * .91
		headlamp.rotation = Vector3(-.108 + bike.lift * .36, avatar.rotation.y + bike.steer*.12, 0)
	headlamp.visible = bike.visible and headlamp.light_energy > .02
	if bike.visible and first_person:
		if not cockpit:
			cockpit = preload("res://cockpit.gd").new()
			camera.add_child(cockpit)
		cockpit.show()
		cockpit.ride(camera, bike, avatar.rotation.z)
	elif cockpit:
		cockpit.hide()
	if fall:
		eye.y -= .97 * (1. - fall.rise) * smoothstep(0., .4, fall.time)
	if first_person:
		avatar.hide()
		camera.position = eye
		return
	# Let the character rise in the frame during a jump.
	var pivot = position + Vector3.UP * (1.18 - .45 * maxf(position.y - floor_y, 0.))
	if bike.visible:
		pivot -= avatar.basis.x * avatar.rotation.z * .87
		pivot.y += .185 * bike.lift + .08 * smoothstep(5., 15., bike.speed)
	probe.transform.origin = pivot
	probe.motion = camera.basis.z * (FOLLOW_DISTANCE + .76 * smoothstep(4., 16., bike.speed))
	var safe = probe.motion.length() * get_world_3d().direct_space_state.cast_motion(probe)[0]
	# Pull in immediately at walls and ease back out into the street.
	arm = minf(safe, arm + 7. * delta) if delta else safe
	avatar.visible = arm >= 1.8
	camera.position = eye.lerp(pivot + camera.basis.z * arm, smoothstep(.4, 1.8, arm))


func crash(car, motion: Vector2):
	var relative = motion - car.forward * car.speed if car else motion
	var away = Vector2(position.x, position.z) - car.point if car else -motion
	var push = away.normalized()
	if bike.visible:
		# The dropped bike stays where it struck the vehicle.
		impact_y = global_position.y
		dropping = true
		fallen_bike = bike.model.duplicate()
		# Keep the wreck visible even while the player changes camera modes.
		get_parent().add_child(fallen_bike)
		fallen_bike.top_level = true
		fallen_bike.global_transform = Transform3D(Basis(Vector3.UP, avatar.rotation.y), global_position)
		bike.hide()
		bike.reset_pose()
		bike.speed = 0.
		bike.steer = 0.
		avatar.rotation = Vector3.UP * avatar.rotation.y
		push = (push + push.orthogonal() * .65).normalized()
	if not push:
		push = -relative.normalized()
	if car:
		car.hit()
	bike.parked_hit = Vector2.ZERO
	last_vehicle = car
	fall = preload("res://impact.gd").new(push, minf(relative.length(), 9.))
	velocity = Vector3.ZERO
	buffered_ticks = 0
	grace_ticks = 0
	jump_held = false
	can_cut = false


func contacts(city, old: Vector3, motion: Vector2):
	if last_vehicle and last_vehicle not in city.traffic.vehicles:
		last_vehicle = null
	var riding = bike.visible
	var radius = .4 if riding else .32
	var axle = -avatar.basis.z * bike.AXLE
	axle.y = 0.
	# Sweep the centre and both wheels, including during reverse and slow frames.
	var steps = maxi(1, ceili(old.distance_to(position) / .24))
	for i in range(1, steps + 1):
		var center = old.lerp(position, float(i) / steps)
		for offset in ([axle, Vector3.ZERO, -axle] if riding else [Vector3.ZERO]):
			var point = center + offset
			var car = city.traffic.contact(point, radius, motion)
			if car and (motion or car.speed > .1):
				position = old.lerp(position, float(i - 1) / steps)
				if car != last_vehicle:
					crash(car, motion)
				else:
					velocity = Vector3.ZERO
				return
			if motion:
				var person = city.crowd.contact(point, radius, motion)
				if person:
					city.crowd.hit(person, motion)
					if riding:
						bike.speed *= .67
	if motion:
		last_vehicle = null


func move(direction, camera, city, delta):
	if fall:
		fall.advance(avatar, delta)
		if dropping:
			set_lean(smoothstep(0., .4, fall.time))
		direction = Vector3(fall.velocity.x, 0., fall.velocity.y)
	var planar = Vector2(velocity.x, velocity.z)
	var target = Vector2(direction.x, direction.z)
	# Turn immediately on narrow streets. Preserve momentum in the air.
	if bike.visible or fall:
		planar = target
	elif grounded and target:
		planar = target.normalized() * move_toward(planar.length(), target.length(), GROUND_ACCELERATION * delta)
	else:
		var acceleration = GROUND_ACCELERATION if grounded else AIR_ACCELERATION
		planar = planar.move_toward(target, acceleration * delta)
	velocity.x = planar.x
	velocity.z = planar.y
	if buffered_ticks > 0 and (grounded or grace_ticks > 0):
		# Half a gravity tick compensates for integrating velocity before position.
		velocity.y = sqrt(2. * GRAVITY * JUMP_HEIGHT) + .5 * GRAVITY * delta
		buffered_ticks = 0
		grace_ticks = 0
		grounded = false
		can_cut = true
	if can_cut and not jump_held and velocity.y > 0.:
		velocity.y *= RELEASE_FACTOR
		can_cut = false
	var gravity = GRAVITY * (FALL_MULTIPLIER if velocity.y < 0. else 1.)
	velocity.y = maxf(velocity.y - gravity * delta, -MAX_FALL_SPEED)
	var old = position
	move_and_slide()
	if city.blocked(Vector2(position.x, position.z)):
		# Keep motion along a shoreline or bridge when only one axis is blocked.
		if not city.blocked(Vector2(old.x, position.z)):
			position.x = old.x
			velocity.x = 0.
		elif not city.blocked(Vector2(position.x, old.z)):
			position.z = old.z
			velocity.z = 0.
		else:
			position.x = old.x
			position.z = old.z
			velocity.x = 0.
			velocity.z = 0.
	if bike.visible and bike.parked_hit:
		crash(null, bike.parked_hit)
	elif not fall and "traffic" in city:
		for index in get_slide_collision_count():
			var collision = get_slide_collision(index)
			if bike.visible and collision.get_collider().is_in_group("parked_bikes") \
					and Vector3(planar.x, 0., planar.y).dot(collision.get_normal()) < -.2:
				crash(null, planar)
				break
		if not fall:
			contacts(city, old, planar)
	var was_grounded = grounded
	grounded = supported(city)
	if grounded:
		floor_y = position.y
		can_cut = false
	else:
		grace_ticks = roundi(COYOTE_TIME * Engine.physics_ticks_per_second) if was_grounded else maxi(0, grace_ticks - 1)
		buffered_ticks = maxi(0, buffered_ticks - 1)
	shadow.visible = grounded and not fall
	if shadow.visible:
		var up = get_floor_normal() if is_on_floor() else Vector3.UP
		var forward = avatar.basis.z.slide(up).normalized()
		var size = Vector3(1., 1., 1.) if bike.visible else Vector3(.8, 1., .36)
		shadow.transform = Transform3D(Basis(up.cross(forward), up, forward).scaled_local(size), up * .055)
	var travel = Vector2(position.x - old.x, position.z - old.z)
	var pace = travel.length() / delta
	if fall:
		if fall.rise >= 1.:
			end_fall()
	elif bike.visible:
		bike.update_pose(city, travel, delta)
	else:
		if pace > .1:
			avatar.rotation.y = lerp_angle(avatar.rotation.y, atan2(-travel.x, -travel.y), 1. - exp(-15. * delta))
		avatar.animate(delta, pace, grounded, velocity.y)
		if step_off > 0. and grounded and pace < .2:
			step_off = maxf(0., step_off - delta)
			var t = step_off / .35
			avatar.rotate_joint(avatar.rig.legs[1][0], Vector3(.55, .15, .96) * sin(PI * t))
			avatar.rotate_joint(avatar.rig.chest, Vector3(-.21, 0., .26) * t)
		else:
			step_off = 0.
	follow(camera, delta)
