extends CharacterBody3D

const FOLLOW_DISTANCE := 4.2
var avatar = preload("res://pedestrian.gd").new()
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
	floor_snap_length = .32
	floor_constant_speed = true
	probe.shape = SphereShape3D.new()
	probe.shape.radius = .18
	add_child(avatar)
	hide()


func place(x, z, city, camera, target = null):
	position = Vector3(x, city.height_at(x, z) + .02, z)
	floor_y = position.y
	velocity = Vector3.ZERO
	if target != null:
		camera.look_at_from_position(position + Vector3.UP * 1.65, target)
		avatar.rotation.y = camera.rotation.y
		if not first_person:
			camera.rotation.x = clampf(camera.rotation.x - .18, -.38, -.11)
	follow(camera)
	show()


func jump():
	if is_on_floor():
		velocity.y = 5.8


func follow(camera, delta := 0.):
	if first_person:
		avatar.hide()
		camera.position = position + Vector3.UP * 1.65
		return
	# Let the character rise in the frame during a jump.
	var pivot = position + Vector3.UP * (1.18 - .45 * maxf(position.y - floor_y, 0.))
	probe.transform.origin = pivot
	probe.motion = camera.basis.z * FOLLOW_DISTANCE
	var safe = FOLLOW_DISTANCE * get_world_3d().direct_space_state.cast_motion(probe)[0]
	# Pull in immediately at walls and ease back out into the street.
	arm = minf(safe, arm + 7. * delta) if delta else safe
	avatar.visible = arm >= 1.8
	var eye = position + Vector3.UP * 1.65
	camera.position = eye.lerp(pivot + camera.basis.z * arm, smoothstep(.4, 1.8, arm))


func move(direction, camera, city, delta):
	velocity.x = direction.x
	velocity.z = direction.z
	velocity.y = -3. if is_on_floor() and velocity.y <= 0. else velocity.y - 18. * delta
	var old = position
	move_and_slide()
	if city.blocked(Vector2(position.x, position.z)):
		position.x = old.x
		position.z = old.z
	if is_on_floor():
		floor_y = position.y
	var travel = Vector2(position.x - old.x, position.z - old.z)
	var pace = travel.length() / delta
	if pace > .1:
		avatar.rotation.y = lerp_angle(avatar.rotation.y, atan2(-travel.x, -travel.y), 1. - exp(-15. * delta))
	avatar.animate(delta, pace, is_on_floor(), velocity.y)
	follow(camera, delta)
