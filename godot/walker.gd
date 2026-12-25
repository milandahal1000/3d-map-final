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

var feet := ShapeCast3D.new()
var grounded := false
var grace_ticks := 0
var buffered_ticks := 0
var jump_held := false
var can_cut := false
var avatar = preload("res://pedestrian.gd").new()
var bike = preload("res://motorbike.gd").new()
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
	hide()


func dismount():
	if not bike.visible:
		return
	bike.hide()
	avatar.rig.helmet(false)
	bike.speed = 0.
	bike.steer = 0.
	velocity.x = 0.
	velocity.z = 0.
	avatar.rotation = Vector3.UP * avatar.rotation.y
	avatar.reset()


func toggle_bike(city, camera) -> bool:
	if bike.visible:
		dismount()
	elif grounded and bike.fits(city, position, camera.rotation.y):
		buffered_ticks = 0
		jump_held = false
		grace_ticks = 0
		velocity = Vector3.ZERO
		avatar.rotation.y = camera.rotation.y
		bike.show()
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
	if bike.visible:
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
	var gap = position.y + .33 - city.height_at(position.x, position.z)
	return normal.y >= cos(floor_max_angle) and absf(gap * normal.y - .32) < .025


func follow(camera, delta := 0.):
	var eye = position + Vector3.UP * (1.54 if bike.visible else 1.65)
	if first_person:
		avatar.hide()
		camera.position = eye
		return
	# Let the character rise in the frame during a jump.
	var pivot = position + Vector3.UP * (1.18 - .45 * maxf(position.y - floor_y, 0.))
	probe.transform.origin = pivot
	probe.motion = camera.basis.z * FOLLOW_DISTANCE
	var safe = FOLLOW_DISTANCE * get_world_3d().direct_space_state.cast_motion(probe)[0]
	# Pull in immediately at walls and ease back out into the street.
	arm = minf(safe, arm + 7. * delta) if delta else safe
	avatar.visible = arm >= 1.8
	camera.position = eye.lerp(pivot + camera.basis.z * arm, smoothstep(.4, 1.8, arm))


func move(direction, camera, city, delta):
	var planar = Vector2(velocity.x, velocity.z)
	var target = Vector2(direction.x, direction.z)
	# Turn immediately on narrow streets. Preserve momentum in the air.
	if bike.visible:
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
	var was_grounded = grounded
	grounded = supported(city)
	if grounded:
		floor_y = position.y
		can_cut = false
	else:
		grace_ticks = roundi(COYOTE_TIME * Engine.physics_ticks_per_second) if was_grounded else maxi(0, grace_ticks - 1)
		buffered_ticks = maxi(0, buffered_ticks - 1)
	var travel = Vector2(position.x - old.x, position.z - old.z)
	var pace = travel.length() / delta
	if bike.visible:
		bike.update_pose(city, travel, delta)
	else:
		if pace > .1:
			avatar.rotation.y = lerp_angle(avatar.rotation.y, atan2(-travel.x, -travel.y), 1. - exp(-15. * delta))
		avatar.animate(delta, pace, grounded, velocity.y)
	follow(camera, delta)
