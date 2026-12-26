extends Node3D

const LIMIT := 22
const RANGE := 100.
const PERSON = preload("res://pedestrian.gd")

# Consecutive rows hold east, south, metres along a footpath and its total length.
var paths: PackedVector4Array
var starts := {}
var sidewalk := MeshInstance3D.new()
var pavement_tile := Vector2i.MAX
var walkers: Array[Walker] = []
var last := Vector2.INF
var refill := 0.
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


func _ready():
	var paving = StandardMaterial3D.new()
	paving.albedo_color = Color("bba78e")
	paving.cull_mode = BaseMaterial3D.CULL_DISABLED
	sidewalk.material_override = paving
	sidewalk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sidewalk)
	rng.seed = 2071
	paths = FileAccess.get_file_as_bytes("res://map/footpaths.bin").to_vector4_array()
	var next = 0.
	for i in paths.size() - 1:
		var p = paths[i]
		if p.z == 0.:
			next = rng.randf_range(2., 14.)
		while next < paths[i + 1].z:
			var point = sample_path(i, next)
			var tile = Vector2i((point / RANGE).floor())
			if not starts.has(tile):
				starts[tile] = []
			starts[tile].append(Vector4(point.x, point.y, i, next))
			next += 18.
	# Keep spare identities offstage, so respawning a neighbour does not
	# repeat the same person or regenerate skinned meshes during movement.
	for i in preload("res://pedestrian_model.gd").PALETTES.size() * 4:
		var person = Walker.new()
		person.actor = PERSON.new()
		person.actor.appearance = i
		person.actor.phase = rng.randf()
		person.actor.breath = rng.randf() * TAU
		var height = rng.randf_range(.9, 1.07)
		var build = rng.randf_range(.87, 1.13)
		person.actor.scale = Vector3(build, height, build)
		person.actor.hide()
		add_child(person.actor)
		walkers.append(person)


func sample_path(i: int, progress: float) -> Vector2:
	var a = paths[i]
	var b = paths[i + 1]
	var t = inverse_lerp(a.z, b.z, progress)
	return Vector2(lerpf(a.x, b.x, t), lerpf(a.y, b.y, t))


func curb_point(p: Vector2) -> Vector3:
	return Vector3(p.x, get_parent().terrain_height(p.x, p.y) + .036, p.y)


func draw_pavement(tile: Vector2i):
	# Draw the same paths the NPCs follow. Use the spawn index to find long
	# segments crossing a tile even when both endpoints lie outside it.
	if tile == pavement_tile:
		return
	pavement_tile = tile
	var segments = {}
	for x in range(-2, 3):
		for z in range(-2, 3):
			for sample in starts.get(tile + Vector2i(x, z), []):
				var index = int(sample.z)
				while index > 0 and paths[index].z > 0. and paths[index].z > sample.w - 18.:
					index -= 1
				while index < paths.size() - 1 and paths[index].z < sample.w + 18.:
					if paths[index].z == paths[index].w:
						break
					segments[index] = true
					index += 1
	var vertices := PackedVector3Array()
	var city = get_parent()
	for i in segments:
		var a = Vector2(paths[i].x, paths[i].y)
		var b = Vector2(paths[i + 1].x, paths[i + 1].y)
		var side = a.direction_to(b).orthogonal() * .65
		var steps = ceili(a.distance_to(b) / 1.8)
		var left = curb_point(a + side)
		var right = curb_point(a - side)
		for j in steps:
			var p = a.lerp(b, float(j + 1) / steps)
			var end_left = curb_point(p + side)
			var end_right = curb_point(p - side)
			if not city.rani_cut.has_point(p) and city.bridges.deck_height(p) == -INF:
				vertices.append_array([left, right, end_left, end_left, right, end_right])
			left = end_left
			right = end_right
	sidewalk.mesh = null
	if vertices.is_empty():
		return
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	normals.fill(Vector3.UP)
	arrays[Mesh.ARRAY_NORMAL] = normals
	sidewalk.mesh = ArrayMesh.new()
	sidewalk.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func populate(here: Vector2):
	var tile = Vector2i((here / RANGE).floor())
	draw_pavement(tile)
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
		var next = paths[person.segment + 1]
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


func hit(person: Walker, motion: Vector2):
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
		var a = paths[person.segment]
		var b = paths[person.segment + 1]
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


func advance(delta: float, focus: Vector3, walking: bool):
	var here = Vector2(focus.x, focus.z)
	refill -= delta
	if here.distance_to(last) > 16. or refill <= 0.:
		populate(here)
		refill = 2.
	var city = get_parent()
	var camera = get_viewport().get_camera_3d()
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
		var total = paths[person.segment].w
		var speed = person.pace
		if person.pause > 0.:
			person.pause -= delta
			speed = 0.
		var to_player = focus - actor.position
		if walking and to_player.length_squared() < 1.6 and to_player.dot(-actor.basis.z) > 0.:
			speed = 0.
		person.progress = clampf(person.progress + speed * delta, 0., total)
		if speed and (person.progress == total or person.progress == 0.):
			person.pace *= -1.
			person.pause = rng.randf_range(.65, 1.9)
		while paths[person.segment + 1].z < person.progress:
			person.segment += 1
		while paths[person.segment].z > person.progress:
			person.segment -= 1
		var p = sample_path(person.segment, person.progress)
		var a = paths[person.segment]
		var b = paths[person.segment + 1]
		var dir = Vector2(b.x - a.x, b.y - a.y).normalized() * signf(person.pace)
		var angle = atan2(-dir.x, -dir.y)
		actor.rotation.y = rotate_toward(actor.rotation.y, angle, 5. * delta)
		# Walk on opposite sides when passing another person on the same path.
		p += Vector2(actor.basis.z.z, -actor.basis.z.x) * .29
		var y = city.height_at(p.x, p.y)
		if city.rani_cut.has_point(p):
			var deck = Geometry2D.get_closest_point_to_segment(p, city.bridge[0], city.bridge[1])
			if deck.distance_to(p) < 1.1:
				y = city.pins.rani_pokhari.y + .15
		actor.position = Vector3(p.x, y, p.y)
		actor.visible = (not camera or here.distance_to(p) < 12.
				or camera.is_position_in_frustum(actor.position - camera.basis.z * 2.))
		if actor.visible:
			actor.animate(delta, absf(speed), true, 0.)
