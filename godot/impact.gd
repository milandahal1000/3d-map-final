extends RefCounted

# Position follows the ground. Vertical motion is relative to that surface,
# so a landing never switches between an overpass and the road below.
var time := 0.
var lift := 0.
var vertical: float
var velocity: Vector2
var rise := 0.
var rest := 0.
var direction: Vector2


func _init(push: Vector2, speed: float):
	direction = push.normalized()
	var force = clampf(speed, 0., 18.)
	velocity = direction * (.7 + force * .59)
	vertical = .9 + force * .21


func advance(actor, delta: float):
	time += delta
	vertical -= 15. * delta
	lift = maxf(0., lift + vertical * delta)
	if lift == 0.:
		vertical = 0.
		velocity = velocity.move_toward(Vector2.ZERO, 10. * delta)
		if not velocity:
			rest += delta
	rise = clampf((rest - .85) / .82, 0., 1.)
	actor.rotation.y = lerp_angle(actor.rotation.y, atan2(direction.x, direction.y), minf(1., delta * 16.))
	actor.fall_pose(time, rise, lift)
