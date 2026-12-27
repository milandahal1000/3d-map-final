extends Node3D

const Kit = preload("res://valley_kit.gd")
var dog: Node3D
var tail: Node3D
var legs := []
var flock := []
var perch := Vector3.INF
var flight := 0.
var stride := 0.
var time := 0.
var trail := []
var last := Vector3.INF


func _ready():
	dog = Kit.place(self, "Hound")
	tail = Kit.place(dog, "Tail", Vector3(0., .47, .286))
	for i in 4:
		legs.append(Kit.place(dog, "Foreleg" if i < 2 else "Hindleg",
			Vector3(.088 * (1 if i % 2 else -1), .405, -.185 if i < 2 else .203)))
	for i in 8:
		var bird = Kit.place(self, "Pigeon")
		for side in [-1,1]:
			var wing = Kit.place(bird, "Wing", Vector3(side * .026, .17, -.038))
			wing.scale.x = side
		flock.append(bird)
	hide()


func advance(game, delta):
	if game.mode != "walk" or game.city.detail == 0:
		hide()
		last = Vector3.INF
		return
	var rider = game.walker
	var here = rider.position
	# Follow a delayed trail of the player's actual route instead of taking a
	# straight shortcut across a wall, river or the inside of a hairpin turn.
	if here.distance_to(last) > 36.:
		trail.clear()
		last = here
		dog.position = here
		dog.hide()
		perch = Vector3.INF
	if here.distance_to(perch) > 100.:
		var forward = -game.camera.basis.z
		forward.y = 0.
		perch = here + forward.normalized() * (7. if not perch.is_finite() else 36.)
		perch.y = game.city.height_at(perch.x, perch.z)
		flight = 6. if game.city.blocked(Vector2(perch.x, perch.z)) else 0.
	show()
	time += delta
	if rider.grounded and here.distance_to(last) > .34:
		trail.append(here)
		last = here
		# A fast motorbike can outrun the dog. Drop its trail only once
		# it is well behind, and let it rejoin when the rider slows.
		if trail.size() > 75:
			trail.clear()
			dog.hide()
		if not dog.visible and trail.size() == 1:
			dog.position = here
	var gait = 0.
	if trail.size() > 7 and (dog.visible or rider.velocity.length() < 9.):
		dog.show()
		var target = trail.front()
		var before = dog.position
		dog.position = before.move_toward(target, delta * minf(11., 2. + .4 * trail.size()))
		var travel = dog.position - before
		gait = minf(.57, travel.length() / maxf(delta, .001) * .24)
		stride += travel.length() * 5.7
		if travel.length_squared() > .000001:
			dog.rotation.y = rotate_toward(dog.rotation.y, atan2(-travel.x, -travel.z), delta * 9.)
		if dog.position.distance_to(target) < .12:
			trail.pop_front()
	for i in 4:
		legs[i].rotation.x = gait * sin(stride + (PI if i in [0,3] else 0.))
	tail.rotation.z = sin(time * 9.) * .46
	if here.distance_to(perch) < 4.1 or flight > 0.:
		flight += delta
	for i in flock.size():
		var bird = flock[i]
		bird.visible = flight < 6.
		if not bird.visible:
			continue
		var dir = Vector3.FORWARD.rotated(Vector3.UP, i * 2.4)
		var p = perch + dir * (.6 + (i%4)*.45)
		p.y = game.city.height_at(p.x, p.z)
		var t = maxf(0., flight - i * .049)
		bird.position = p + dir * (t * 4.8) + Vector3.UP * t * (2.5+.32*i)
		bird.rotation.y = i * 2.4 + (.24 * sin(time + i) if t == 0. else 0.)
		bird.rotation.x = .095 * sin(time * 4. + i) if t == 0. else .24
		for wing in bird.get_children():
			wing.rotation.z = (-1. if wing.position.x < 0. else 1.) * (sin(t * 25.) if t > 0. else -1.26)
