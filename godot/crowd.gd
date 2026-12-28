extends Node3D

signal spoken(person, line: String)

const LIMIT := 22
const RANGE := 100.
const PERSON = preload("res://pedestrian.gd")
const OUTFITS = preload("res://models/crowd.res")

# Consecutive rows hold east, south, metres along a footpath and its total length.
const Store = preload("res://tile_store.gd")
var paths = Store.Graph.new("footpaths")
var people = Store.new("people")
var starts := {}
var pavement = Store.new("pavement")
var pavement_window = preload("res://stream_window.gd").new()
var paving = ShaderMaterial.new()
var pavement_tile := Vector2i.MAX
var walkers: Array[Walker] = []
var last := Vector2.INF
var refill := 0.
var speaker: Walker
var speech := []
var remaining := 0.
var offended: Walker
var apology := 0.
var bike_velocity := Vector3.ZERO
var last_warning := 0.
var rng := RandomNumberGenerator.new()


class Walker:
	var actor: Node3D
	var segment: int
	var progress: float
	var pace: float
	var pause := 0.
	var active := false
	var fall
	var returning := false
	var home: Vector3
	var look := 0.
	var waiting := -1
	var stride_speed := 0.


func _ready():
	paving.shader = preload("res://sidewalk.gdshader")
	pavement_window.install = draw_pavement
	rng.seed = 2071
	# Keep spare identities offstage, so respawning a neighbour does not
	# repeat the same person or regenerate skinned meshes during movement.
	for i in OUTFITS.get_item_list():
		var person = Walker.new()
		person.actor = PERSON.new()
		person.actor.appearance = i
		person.actor.outfit = OUTFITS.get_item_mesh(i)
		person.actor.phase = rng.randf()
		person.actor.breath = rng.randf() * TAU
		var height = rng.randf_range(.9, 1.07)
		var build = rng.randf_range(.87, 1.13)
		person.actor.scale = Vector3(build, height, build)
		person.actor.hide()
		add_child(person.actor)
		walkers.append(person)


func curb_point(p: Vector2) -> Vector3:
	return Vector3(p.x, get_parent().terrain_height(p.x, p.y) + .036, p.y)


func _process(_delta):
	pavement_window.pump(Time.get_ticks_usec() + 850)


func _exit_tree():
	pavement_window.close()


func draw_pavement(_tile, data: PackedByteArray):
	var strips = data.to_int32_array()
	var vertices := PackedVector3Array()
	var uv := PackedVector2Array()
	var city = get_parent()
	for k in range(0, strips.size(), 3):
		var i = strips[k]
		var first = strips[k + 1]
		var steps = strips[k + 2]
		var start = paths.row(i)
		var end = paths.row(i + 1)
		var a = Vector2(start.x, start.y)
		var b = Vector2(end.x, end.y)
		var side = a.direction_to(b).orthogonal() * .65
		var segment = a.distance_to(b) / steps
		var point = a.lerp(b, float(first) / steps)
		var left = curb_point(point + side)
		var right = curb_point(point - side)
		for j in range(first, mini(first + 16, steps)):
			var p = a.lerp(b, float(j + 1) / steps)
			var end_left = curb_point(p + side)
			var end_right = curb_point(p - side)
			if not city.rani_cut.has_point(p) and city.bridges.deck_height(p) == -INF:
				# Clockwise from above, so the renderer keeps the upward lighting normal.
				vertices.append_array([left, end_left, right, end_left, end_right, right])
				# Preserve the kerb and grate pattern around bends and at tile cuts.
				var u = start.z + j * segment
				var v = start.z + (j + 1) * segment
				uv.append_array([Vector2(0,u), Vector2(0,v), Vector2(1,u), Vector2(0,v), Vector2(1,v), Vector2(1,u)])
			left = end_left
			right = end_right
	if vertices.is_empty():
		return null
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	normals.fill(Vector3.UP)
	arrays[Mesh.ARRAY_NORMAL] = normals
	var sidewalk := MeshInstance3D.new()
	sidewalk.material_override = paving
	sidewalk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sidewalk.mesh = ArrayMesh.new()
	sidewalk.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	add_child(sidewalk)
	return sidewalk


func populate(here: Vector2):
	var tile = Vector2i((here / RANGE).floor())
	people.window(tile, 1, starts, true)
	if tile != pavement_tile:
		pavement_tile = tile
		pavement_window.street_tiles(tile, pavement)
	var candidates = []
	var occupied = []
	var empty = []
	var reset = here.distance_to(last) > RANGE
	for person in walkers:
		var p = person.actor.position
		var point = Vector2(p.x, p.z)
		# Recycle distant people behind a moving visitor before the street ahead empties.
		var behind = (point - here).dot(here - last) < 0. and not person.actor.visible
		if person.active and not reset and point.distance_to(here) < (35. if behind else RANGE):
			occupied.append(point)
		else:
			person.active = false
			if person == speaker:
				remaining = 0.
			if person == offended:
				offended = null
			person.look = 0.
			person.waiting = -1
			person.actor.greeting = 0.
			person.actor.hide()
			empty.append(person)
	last = here
	if occupied.size() >= LIMIT or empty.is_empty():
		return
	for x in range(-1, 2):
		for z in range(-1, 2):
			for row in starts.get(tile + Vector2i(x, z), []):
				var d = here.distance_to(Vector2(row.x, row.y))
				if d < RANGE and d > (4. if reset else 38.):
					candidates.append(row)
	candidates.sort_custom(func(a, b):
		return here.distance_squared_to(Vector2(a.x, a.y)) < here.distance_squared_to(Vector2(b.x, b.y)))
	for row in candidates:
		var point = Vector2(row.x, row.y)
		if occupied.any(func(p): return point.distance_squared_to(p) < 16.):
			continue
		occupied.append(point)
		var person = empty.pop_at(rng.randi_range(0, empty.size() - 1))
		if person.fall or person.returning:
			person.actor.reset()
			person.fall = null
			person.returning = false
		person.active = true
		person.segment = int(row.z)
		person.progress = row.w
		person.pace = rng.randf_range(1.03, 1.62) * (-1 if rng.randf() < .5 else 1)
		person.pause = 0.
		# Sample only existing pavement positions. A stop marker can lie in
		# the carriageway, so never move a walker directly onto its pole.
		for lane in get_parent().traffic.kerbs:
			var kerb = get_parent().traffic.kerbs[lane]
			var offset = point - kerb[0]
			if offset.length_squared() < 32. and offset.dot(kerb[1]) < 1.:
				person.waiting = lane
				person.pause = rng.randf_range(14., 32.)
				break
		var next = paths.row(person.segment + 1)
		var dir = (Vector2(next.x, next.y) - point) * person.pace
		person.actor.rotation.y = atan2(-dir.x, -dir.y)
		if empty.is_empty():
			break


func contact(at: Vector3, radius: float, motion: Vector2):
	for person in walkers:
		if not person.active or person.fall:
			continue
		var gap = person.actor.position - at
		var offset = Vector2(gap.x, gap.z)
		if absf(gap.y) < 1.8 and offset.length_squared() < (radius + .3) ** 2 and offset.dot(motion) >= 0.:
			return person
	return null


func say(person: Walker, en: String, ne: String, duration := 2.):
	speaker = person
	remaining = duration
	speech = [en, ne]
	spoken.emit(person, en)


func neighbour(at: Vector3):
	var best = 6.5
	var closest
	for person in walkers:
		if not person.active or person.fall or person.returning:
			continue
		var d = person.actor.position.distance_to(at)
		if d < best:
			closest = person
			best = d
	return closest


func interact(body):
	if body.fall:
		return
	if offended and offended.active and apology > 0. and offended.actor.position.distance_to(body.position) < 26.:
		say(offended, "Thanks. Please go slowly.", "धन्यवाद। बिस्तारै जानुहोला।", 3.)
		offended = null
		apology = 0.
	elif not body.bike.visible:
		var person = neighbour(body.position)
		if not person:
			return
		person.actor.greeting = 1.4
		person.look = 1.65
		person.pause = 1.7
		say(person, "Namaste!", "नमस्ते!", 1.9)
	else:
		return
	if not body.bike.visible:
		body.avatar.greeting = 1.4


func hit(person: Walker, motion: Vector2):
	offended = person
	apology = 8.
	person.actor.greeting = 0.
	person.waiting = -1
	say(person, "Watch out!", "हेरेर चलाउनुहोस्!", 3.)
	if not person.returning:
		person.home = person.actor.position
	person.returning = false
	person.fall = preload("res://impact.gd").new(motion, motion.length())
	person.actor.show()


func advance_fall(person: Walker, delta: float, city):
	var actor = person.actor
	var fall = person.fall
	fall.advance(actor, delta)
	if fall.velocity:
		var step = Vector3(fall.velocity.x, 0., fall.velocity.y) * delta
		var dest = actor.position + step
		dest.y = city.nearby_height(dest)
		# Leave space for the body at a wall or a railing. Stop at water,
		# a vehicle or a sudden drop off the side of a raised deck.
		var from = actor.position + Vector3.UP * .52
		var ray = PhysicsRayQueryParameters3D.create(from, from + step + step.normalized() * .68, 1)
		if (city.blocked(Vector2(dest.x, dest.z)) or absf(dest.y - actor.position.y) > .42
				or city.traffic.contact(dest, .4, fall.velocity)
				or not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()):
			fall.velocity = Vector2.ZERO
		else:
			actor.position = dest
	if fall.rise >= 1.:
		actor.reset()
		person.fall = null
		person.returning = true
		# Rejoin the closest point on this pavement, instead of retracing
		# the full distance if the impact was along the path.
		var a = paths.row(person.segment)
		var b = paths.row(person.segment + 1)
		var edge = Vector2(b.x - a.x, b.y - a.y).normalized()
		var gap = actor.position - person.home
		var progress = clampf(person.progress + edge.dot(Vector2(gap.x, gap.z)), a.z, b.z)
		var shift = edge * (progress - person.progress)
		person.home += Vector3(shift.x, 0, shift.y)
		person.progress = progress


func return_to_path(person: Walker, delta: float, city):
	var actor = person.actor
	var gap = person.home - actor.position
	gap.y = 0.
	if gap.length() < .08:
		person.returning = false
		return
	var step = gap.limit_length(2.3 * delta)
	var dest = actor.position + step
	if city.traffic.contact(dest, .4, Vector2(step.x, step.z)):
		actor.animate(delta, 0., true, 0.)
		return
	dest.y = city.nearby_height(dest)
	actor.position = dest
	actor.rotation.y = rotate_toward(actor.rotation.y, atan2(-gap.x, -gap.z), delta * 7.)
	actor.animate(delta, 2.3, true, 0.)


func boarding(person: Walker, traffic) -> bool:
	for car in traffic.vehicles:
		if car.served == person.waiting and car.dwell > 0. and car.dwell < 1.8:
			person.active = false
			person.actor.hide()
			person.waiting = -1
			return true
	return false


func advance(delta: float, focus: Vector3, walking: bool):
	remaining = maxf(0., remaining - delta)
	apology = maxf(0., apology - delta)
	last_warning = maxf(0., last_warning - delta)
	if apology <= 0.:
		offended = null
	var here = Vector2(focus.x, focus.z)
	refill -= delta
	if here.distance_to(last) > 16. or refill <= 0.:
		populate(here)
		refill = 2.
	var city = get_parent()
	for person in walkers:
		if not person.active:
			continue
		var actor = person.actor
		if person.fall:
			advance_fall(person, delta, city)
			continue
		if person.returning:
			return_to_path(person, delta, city)
			continue
		if person.waiting >= 0:
			if person.pause <= 0.:
				person.waiting = -1
			elif person.look <= 0. and boarding(person, city.traffic):
				continue
		var a = paths.row(person.segment)
		var total = a.w
		var speed = person.pace
		if person.pause > 0.:
			person.pause -= delta
			speed = 0.
		var to_player = focus - actor.position
		person.look = maxf(0., person.look - delta)
		if walking and bike_velocity.length_squared() > 12. and to_player.length_squared() < 78.:
			var future = to_player + bike_velocity * clampf(-to_player.dot(bike_velocity) / bike_velocity.length_squared(), 0., .85)
			if future.length_squared() < 3.6:
				person.look = .85
				speed = 0.
				if last_warning <= 0. and not offended and remaining <= 0.:
					say(person, "Slow down!", "बिस्तारै!", 1.45)
					last_warning = 4.
		if person.look > 0.:
			speed = 0.
		if walking and to_player.length_squared() < 1.6 and to_player.dot(-actor.basis.z) > 0.:
			speed = 0.
		person.progress = clampf(person.progress + speed * delta, 0., total)
		if speed and (person.progress == total or person.progress == 0.):
			person.pace *= -1.
			person.pause = rng.randf_range(.65, 1.9)
		var b = paths.row(person.segment + 1)
		while b.z < person.progress:
			person.segment += 1
			a = b
			b = paths.row(person.segment + 1)
		while a.z > person.progress:
			person.segment -= 1
			b = a
			a = paths.row(person.segment)
		var t = inverse_lerp(a.z, b.z, person.progress)
		var p = Vector2(lerpf(a.x, b.x, t), lerpf(a.y, b.y, t))
		var dir = Vector2(b.x - a.x, b.y - a.y).normalized() * signf(person.pace)
		var angle = atan2(-dir.x, -dir.y)
		if person.waiting >= 0:
			var towards = city.traffic.kerbs[person.waiting][1]
			angle = atan2(-towards.x, -towards.y)
		if person.look > 0.:
			angle = atan2(-to_player.x, -to_player.z)
		actor.rotation.y = rotate_toward(actor.rotation.y, angle, 5. * delta)
		# Walk on opposite sides when passing another person on the same path.
		p += Vector2(-dir.y, dir.x) * .29
		var y = city.height_at(p.x, p.y)
		if city.rani_cut.has_point(p):
			var deck = Geometry2D.get_closest_point_to_segment(p, city.bridge[0], city.bridge[1])
			if deck.distance_to(p) < 1.1:
				y = city.pins.rani_pokhari.y + .15
		actor.position = Vector3(p.x, y, p.y)
		person.stride_speed = absf(speed)


func present(focus: Vector3, delta: float):
	var camera = get_viewport().get_camera_3d()
	for person in walkers:
		if not person.active or person.fall or person.returning:
			continue
		var actor = person.actor
		var offset = focus - actor.position
		actor.visible = (not camera or offset.length_squared() < 144.
				or camera.is_position_in_frustum(actor.position - camera.basis.z * 2.))
		if actor.visible:
			actor.glance(offset, delta)
			actor.animate(delta, person.stride_speed, true, 0.)
			get_parent().contacts.pedestrian(actor.position, offset.length_squared())
