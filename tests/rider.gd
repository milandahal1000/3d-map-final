extends SceneTree

class OpenRoadBike extends "res://motorbike.gd":
	func fits(_city, _at: Vector3, _yaw: float, _motion := Vector2.ZERO) -> bool:
		return true


func _initialize():
	run.call_deferred()


func run():
	var rider = Node3D.new()
	root.add_child(rider)
	var bike = OpenRoadBike.new()
	rider.add_child(bike)
	# Throttle, braking and reverse must work with no access to a signal controller.
	for tick in 180:
		bike.drive(Vector3.FORWARD, false, false, rider, null, 1. / 60.)
	assert(bike.speed == bike.CRUISE)
	for tick in 60:
		bike.drive(Vector3.FORWARD, false, true, rider, null, 1. / 60.)
	assert(bike.speed == 0.)
	var motion = bike.drive(Vector3.BACK, false, false, rider, null, .1)
	assert(motion.z > 0.)
	print("Independent rider controls passed")
	quit()
