extends Node3D

const CRUISE := 10.
const TOP_SPEED := 16.
const REVERSE := 3.
const WHEEL_RADIUS := .31
const AXLE := .655

var speed := 0.
var steer := 0.
var parked_hit := Vector2.ZERO
var spin := 0.
var clearance = PhysicsShapeQueryParameters3D.new()
var model = preload("res://models/ride.glb").instantiate()


func _ready():
	add_child(model)
	clearance.shape = BoxShape3D.new()
	clearance.shape.size = Vector3(.8, .95, 1.94)
	clearance.collision_mask = 1
	hide()


func fits(city, at: Vector3, yaw: float, motion := Vector2.ZERO) -> bool:
	var heading = Basis(Vector3.UP, yaw)
	clearance.transform = Transform3D(heading, at + Vector3.UP * .84)
	var overlaps = get_world_3d().direct_space_state.intersect_shape(clearance, 1)
	if not overlaps.is_empty():
		if motion and overlaps[0].collider.is_in_group("parked_bikes"):
			parked_hit = motion
		return false
	var center = Vector2(at.x, at.z)
	if city.blocked(center):
		return false
	var forward = Vector2(-heading.z.x, -heading.z.z)
	for end in [center + forward * AXLE, center - forward * AXLE]:
		if city.blocked(end):
			return false
	# Check people and vehicles without side effects when mounting. In motion
	# the walker resolves impacts along the actual path after static collisions.
	if not motion:
		for offset in [-AXLE, 0., AXLE]:
			var point = at + Vector3(forward.x, 0, forward.y) * offset
			if city.crowd.contact(point, .4, motion) or city.traffic.contact(point, .4, motion):
				return false
	return true


func drive(input: Vector3, boost: bool, brake: bool, camera, city, delta: float) -> Vector3:
	parked_hit = Vector2.ZERO
	var target = TOP_SPEED if boost else CRUISE
	if input.z >= 0.:
		target = -input.z * REVERSE
	var acceleration = 5. if target else 3.
	if brake:
		target = 0.
		acceleration = 12.
	elif target * speed < 0.:
		acceleration = 8.
	speed = move_toward(speed, target, acceleration * delta)
	steer = move_toward(steer, -input.x, 5. * delta)
	var turn = steer * clampf(speed * .46, -1.55, 1.55) * delta
	var yaw = get_parent().rotation.y + turn
	var velocity = Vector3.FORWARD.rotated(Vector3.UP, yaw) * speed
	if speed and not fits(city, global_position + velocity * delta, yaw, Vector2(velocity.x, velocity.z)):
		speed = 0.
		return Vector3.ZERO
	get_parent().rotation.y = yaw
	camera.rotation.y += turn
	return velocity


func update_pose(city, travel: Vector2, delta: float):
	var rider = get_parent()
	var axle = Vector3.FORWARD.rotated(Vector3.UP, rider.rotation.y) * AXLE
	var p = global_position
	var front = city.nearby_height(p + axle)
	var rear = city.nearby_height(p - axle)
	rider.rotation.x = lerp_angle(rider.rotation.x, atan2(front - rear, 2. * AXLE), 1. - exp(-16. * delta))
	rider.rotation.z = move_toward(rider.rotation.z, steer * .24 * smoothstep(1., 9., speed), delta * 1.6)
	spin = fposmod(spin - signf(speed) * travel.length() / WHEEL_RADIUS, TAU)
	var wheel = Basis(Vector3.RIGHT, spin)
	model.get_node("rear").basis = wheel
	model.get_node("front").basis = Basis(Vector3.UP, steer * .3) * wheel
	rider.ride(delta, speed)
