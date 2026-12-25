extends Node3D

const CRUISE := 10.
const TOP_SPEED := 16.
const REVERSE := 3.
const WHEEL_RADIUS := .31
const AXLE := .655

var speed := 0.
var steer := 0.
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
	if not get_world_3d().direct_space_state.intersect_shape(clearance, 1).is_empty():
		return false
	var center = Vector2(at.x, at.z)
	if city.blocked(center):
		return false
	var forward = Vector2(-heading.z.x, -heading.z.z)
	for end in [center + forward * AXLE, center - forward * AXLE]:
		if city.blocked(end):
			return false
		# Allow backing away if someone has moved up against the bike.
		for person in city.crowd.walkers:
			if person.active:
				var p = person.actor.position
				var gap = Vector2(p.x, p.z) - end
				if gap.length_squared() < .7 * .7 and gap.dot(motion) >= 0.:
					return false
		for car in city.traffic.vehicles:
			var gap = car.point - end
			if gap.length_squared() > 12. or gap.dot(motion) < 0.:
				continue
			if (absf(gap.dot(car.forward)) < city.traffic.HALF_LENGTH[car.kind] + .4
					and absf(gap.cross(car.forward)) < city.traffic.HALF_WIDTH[car.kind] + .4):
				return false
	return true


func drive(input: Vector3, boost: bool, brake: bool, camera, city, delta: float) -> Vector3:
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
	if speed > 0.:
		var dir = Vector2(-sin(yaw), -cos(yaw))
		var front = Vector2(global_position.x, global_position.z) + dir * .97
		speed = minf(speed, city.traffic.signals.rider_limit(front, dir, speed))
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
	var front = city.height_at(p.x + axle.x, p.z + axle.z)
	var rear = city.height_at(p.x - axle.x, p.z - axle.z)
	rider.rotation.x = lerp_angle(rider.rotation.x, atan2(front - rear, 2. * AXLE), 1. - exp(-16. * delta))
	rider.rotation.z = move_toward(rider.rotation.z, steer * .24 * smoothstep(1., 9., speed), delta * 1.6)
	spin = fposmod(spin - signf(speed) * travel.length() / WHEEL_RADIUS, TAU)
	var wheel = Basis(Vector3.RIGHT, spin)
	model.get_node("rear").basis = wheel
	model.get_node("front").basis = Basis(Vector3.UP, steer * .3) * wheel
	rider.ride(delta, speed)
