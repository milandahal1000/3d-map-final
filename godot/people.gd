extends Node3D

signal spoken(person,line: String)

const OUTFITS = preload("res://models/crowd.res")
const Pedestrian = preload("res://pedestrian.gd")
const Impact = preload("res://impact.gd")
var walkers := []
var world
var refill := 0.
var saying := ""
var remaining := 0.
var offended
var apology := 0.
var frame := 0


class Walker:
	var actor: Node3D
	var a: Vector2
	var b: Vector2
	var at: Vector2
	var active := false
	var speed := 1.3
	var fall
	var pause := 0.
	var returning := false

	func place(start,finish,p,world):
		a = start
		b = finish
		at = p
		active = true
		fall = null
		pause = 0.
		returning = false
		actor.reset()
		actor.position = world.point(at)
		actor.show()


func _ready():
	for i in 14:
		var person = Walker.new()
		var actor = Pedestrian.new()
		actor.appearance = (i*7)%OUTFITS.get_item_list().size()
		actor.outfit = OUTFITS.get_item_mesh(actor.appearance)
		actor.phase = fmod(i*.37,1.)
		actor.scale *= .91+.025*(i%7)
		actor.hide()
		person.actor = actor
		person.speed = .96+.12*(i%6)
		add_child(actor)
		walkers.append(person)


func fill(here):
	var sites = []
	for cell in world.street:
		if (Vector2(cell)*128.+Vector2(64,64)).distance_to(here)>155.:
			continue
		for path in world.street[cell].get("walk",[]):
			var a = Vector2(path[0],path[1])
			var b = Vector2(path[2],path[3])
			var d = a.lerp(b,.5).distance_to(here)
			if d<73. and d>5.:
				sites.append([d,a,b])
	sites.sort_custom(func(a,b): return a[0]<b[0])
	var used = []
	for w in walkers:
		if w.active and w.at.distance_to(here)>93.:
			w.active = false
			w.actor.hide()
		if w.active:
			used.append(w.a)
			used.append(w.b)
	for w in walkers:
		if w.active:
			continue
		while sites:
			var p = sites.pop_front()
			if p[1] in used or p[2] in used:
				continue
			w.place(p[1],p[2],p[1].lerp(p[2],.25+.1*(w.actor.appearance%6)),world)
			used.append(w.a)
			used.append(w.b)
			break


func displaced_driver(agent):
	# Reuse a pedestrian slot and place the driver on the closest walkable path.
	var cab = agent.cab()
	var slot = null
	for w in walkers:
		if not w.active:
			slot = w
			break
		if w.fall or w.pause>0. or w==offended or w.at.distance_to(cab)<12.:
			continue
		if not slot or w.at.distance_to(cab)>slot.at.distance_to(cab):
			slot = w
	if not slot:
		return
	var distance = 24.
	var path = []
	for cell in world.street:
		if (Vector2(cell)*128.+Vector2(64,64)).distance_to(cab)>120.:
			continue
		for row in world.street[cell].get("walk",[]):
			var a = Vector2(row[0],row[1])
			var b = Vector2(row[2],row[3])
			var p = Geometry2D.get_closest_point_to_segment(cab,a,b)
			var d = p.distance_to(cab)
			if d<distance and not agent.contact(p,.55):
				distance = d
				path = [a,b,p]
	if path.is_empty():
		return
	slot.place(path[0],path[1],path[2],world)
	slot.pause = 2.5
	slot.actor.rotation.y = atan2(slot.at.x-cab.x,slot.at.y-cab.y)
	say(slot,"Hey! That's my ride!")


func say(w,line):
	saying = line
	remaining = 2.25
	spoken.emit(w,line)


func talk(here):
	if offended and offended.active and apology>0. and offended.at.distance_to(here)<25.:
		say(offended,"Thanks. Please go slowly.")
		offended = null
		return true
	for w in walkers:
		if w.active and not w.fall and w.at.distance_to(here)<5.:
			w.pause = 1.6
			w.actor.greeting = 1.38
			say(w,"Hello!")
			return true
	return false


func hit(w,push):
	offended = w
	apology = 8.
	w.fall = Impact.new(push,push.length())
	say(w,"Watch out!")


func advance(dt,here,velocity):
	apology -= dt
	remaining -= dt
	refill -= dt
	if refill<=0.:
		fill(here)
		refill = .8
	frame += 1
	for w in walkers:
		if not w.active:
			continue
		var actor = w.actor
		var distance = w.at.distance_to(here)
		if w.fall:
			w.fall.advance(actor,dt)
			var next = w.at+w.fall.velocity*dt
			if w.fall.velocity:
				var ray = PhysicsRayQueryParameters3D.create(actor.position+Vector3.UP*.42,world.point(next+w.fall.velocity.normalized()*.6)+Vector3.UP*.42)
				if get_world_3d().direct_space_state.intersect_ray(ray):
					w.fall.velocity = Vector2.ZERO
				else:
					w.at = next
			if w.fall.rise>=1.:
				w.fall = null
				w.returning = true
				actor.reset()
		else:
			w.pause = maxf(0.,w.pause-dt)
			var travel = w.speed
			var goal = w.b
			if w.returning:
				goal = Geometry2D.get_closest_point_to_segment(w.at,w.a,w.b)
				if goal.distance_to(w.at)<.05:
					w.returning = false
			if w.pause or distance<.79:
				goal = here
				travel = 0.
			if remaining<=0. and velocity.length()>4. and distance<9.:
				if Geometry2D.get_closest_point_to_segment(w.at,here,here+velocity*.8).distance_to(w.at)<1.64:
					say(w,"Slow down!")
			var dir = goal-w.at
			actor.rotation.y = rotate_toward(actor.rotation.y,atan2(-dir.x,-dir.y),dt*6.)
			w.at = w.at.move_toward(goal,travel*dt)
			if w.at.distance_to(w.b)<.04:
				var temp = w.a
				w.a = w.b
				w.b = temp
			var stride = 1 if distance<17. else 4
			if (frame+actor.appearance)%stride==0:
				actor.animate(dt*stride,travel,true,0.)
		actor.position = world.point(w.at)
