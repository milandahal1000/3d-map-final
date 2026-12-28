extends Node3D

# Index the very same triangles used for walking so wheels, paint and feet agree.
const CELL := 4.
const CLEARANCE := 7.5
const STAIRS := 14.4
const LANDING := 1.2
const APPROACH := STAIRS + 1.0
# Additional metres needed at the two free ends to clear side roads that
# run past the ends of the mapped span. Shared elevated junctions stay open.
const SIDE_ROAD_OFFSETS = {
	"way/112448812": Vector2(2.75, 5.5),
	"way/188440142": Vector2(8.75, 6.75),
	"way/219847705": Vector2(7.25, 5.0),
}
const STONE := Color("a38b74")
const COPING := Color("d7c4a4")
const RAIL := Color("35494b")
var tiles := {}
var decks := []
var active := {}
var sky_paths := {}
var material := ShaderMaterial.new()
var deck_id: int
var coverage := {}
var surface: SurfaceTool
var collision := PackedVector3Array()


func index_triangle(a: Vector3, b: Vector3, c: Vector3, over_road: bool):
	var p = Vector2(a.x, a.z)
	var u = Vector2(b.x, b.z) - p
	var v = Vector2(c.x, c.z) - p
	var area = u.cross(v)
	if absf(area) < .00001:
		return
	var lo = Vector2i((p.min(p + u).min(p + v) / CELL).floor())
	var hi = Vector2i((p.max(p + u).max(p + v) / CELL).floor())
	var triangle = [p, u, v, area, a.y, b.y - a.y, c.y - a.y, over_road, deck_id]
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			var key = Vector2i(x, z)
			if not tiles.has(key):
				tiles[key] = []
			tiles[key].append(triangle)
			coverage[key] = true
	collision.append_array([a, b, c])


func deck_height(p: Vector2, lower := false) -> float:
	var faces = tiles.get(Vector2i((p / CELL).floor()))
	if faces == null:
		return -INF
	var height := -INF
	for face in faces:
		if lower and face[7]:
			continue
		var d = p - face[0]
		var u = d.cross(face[2]) / face[3]
		var v = face[1].cross(d) / face[3]
		if u >= -.0001 and v >= -.0001 and u + v <= 1.0001:
			height = maxf(height, face[4] + u * face[5] + v * face[6])
	return height


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, strip := -1):
	surface.set_color(color)
	surface.set_normal((c - a).cross(b - a).normalized())
	if strip < 0:
		surface.set_uv(Vector2.ZERO)
		for point in [a, b, c, a, c, d]:
			surface.add_vertex(point)
		return
	# Four rows of the same trim sheet serve every generated flight.
	var points = [a, b, c, d]
	for i in [0, 1, 2, 0, 2, 3]:
		surface.set_uv(Vector2(.997 if i >= 2 else .003, (strip + (.98 if i in [1, 2] else .02)) * .25))
		surface.add_vertex(points[i])


func beam(a: Vector3, b: Vector3, side: Vector3, up: Vector3, color: Color):
	quad(a - side, b - side, b + side, a + side, color)
	quad(a + side, b + side, b + side + up, a + side + up, color)
	quad(a + side + up, b + side + up, b - side + up, a - side + up, color)
	quad(a - side + up, b - side + up, b - side, a - side, color)
	quad(a - side, a + side, a + side + up, a - side + up, color)
	quad(b + side, b - side, b - side + up, b + side + up, color)


func rail(a: Vector3, b: Vector3, post: bool):
	var along = Vector3(b.x - a.x, 0., b.z - a.z).normalized()
	var side = along.cross(Vector3.UP)
	var up = Vector3.UP
	beam(a - up * .06, b - up * .06, side * .14, up * .21, COPING)
	for h in [.52, .97]:
		beam(a + up * h, b + up * h, side * .049, up * .07, RAIL)
	if post:
		beam(a - along * .08, a + along * .08, side * .08, up * 1.09, STONE)
		beam(a - along * .11 + up * 1.08, a + along * .11 + up * 1.08, side * .11, up * .07, COPING)
	collision.append_array([a, b, b + up, a, b + up, a + up])


func pier(city, left: Vector3, right: Vector3):
	var along = Vector3(left.z - right.z, 0., right.x - left.x).normalized()
	var floor_y = minf(city.terrain_height(left.x, left.z), city.terrain_height(right.x, right.z)) - 1.5
	var cap_y = minf(left.y, right.y) - .95
	var overhang = along.cross(Vector3.UP) * .1
	var a = Vector3(left.x, floor_y, left.z) + overhang
	var b = Vector3(right.x, floor_y, right.z) - overhang
	beam(a, b, along * .62, Vector3.UP * (cap_y - floor_y), STONE.darkened(.21))
	a.y = cap_y
	b.y = cap_y
	beam(a, b, along * .78, Vector3.UP * .24, COPING)


# Short mapped spans can end inside the carriageway below. Continue the
# approaches beyond its edges before lowering the deck to ground level.
func approach_extension(deck, end: int, gap: float) -> float:
	if deck.get("raised", [false, false])[end]:
		return 0.
	var ramp = APPROACH if deck.foot else 22.
	return maxf(0., ramp - gap) + SIDE_ROAD_OFFSETS.get(deck.id, Vector2.ZERO)[end]


func span_path(deck) -> Curve2D:
	var path = Curve2D.new()
	for pair in deck.path:
		path.add_point(Vector2(pair[0], pair[1]))
	if deck.under or deck.has("raised"):
		var length = path.get_baked_length()
		var start = approach_extension(deck, 0, deck.under[0] if deck.under else length)
		var end = approach_extension(deck, 1, length - deck.under[1] if deck.under else length)
		var last = path.point_count - 1
		# The south exit at Ratna Park turns along the pavement. Extending
		# the overpass straight ahead would descend inside way/146198722.
		if deck.id == "way/301779941":
			var turn = path.sample_baked(length - 2.25)
			path.set_point_position(last, turn)
			path.add_point(turn + Vector2(1., .465).normalized() * STAIRS)
			return path
		if end > 0.:
			var b = path.get_point_position(last)
			path.add_point(b + path.get_point_position(last - 1).direction_to(b) * end)
		if start > 0.:
			var a = path.get_point_position(0)
			path.add_point(a + path.get_point_position(1).direction_to(a) * start, Vector2.ZERO, Vector2.ZERO, 0)
	return path


func clearance_zone(deck) -> Vector2:
	var start = approach_extension(deck, 0, deck.under[0])
	var raised = deck.get("raised", [false, false])
	var low = 0. if raised[0] else deck.under[0] + start
	var high = span_path(deck).get_baked_length() if raised[1] else deck.under[1] + start
	return Vector2(low, high)


# Flights are straight even on a multi-point span. The stair cross-section
# has a smooth collision plane through the step noses for capsule movement.
func flight(city, start: Vector2, end: Vector2, side: Vector3):
	var base = Vector3(start.x, city.terrain_height(start.x, start.y) + .012, start.y)
	var top = Vector3(end.x, city.terrain_height(end.x, end.y) + CLEARANCE + .012, end.y)
	var risers = 2 * ceili((top.y - base.y) / .36)
	var tread = (STAIRS - LANDING) / risers
	var prev = base
	var post = base
	var drop = Vector3.DOWN * .38
	for i in range(1, risers + 2):
		var landing = i == risers / 2 + 1
		var count = i if i <= risers / 2 else i - 1
		var at = (count * tread + (LANDING if i > risers / 2 else 0.)) / STAIRS
		var next = base.lerp(top, at)
		next.y = lerpf(base.y, top.y, float(count) / risers)
		var nose = Vector3(prev.x, next.y, prev.z)
		if landing:
			# Support the landing outside the surveyed traffic envelope.
			var mid = (prev + next) * .5
			var base_y = city.terrain_height(mid.x, mid.z) - .35
			var axis = (next - prev).normalized()
			var foot = Vector3(mid.x, base_y, mid.z)
			var cap = mid - Vector3.UP * .57
			beam(foot - side * .42, foot + side * .42, axis * .29, cap - foot, STONE)
			beam(cap - side * .88, cap + side * .88, axis * .44, Vector3.UP * .22, COPING)
			var corners = [side * .42 + axis * .29, side * .42 - axis * .29,
					-side * .42 - axis * .29, -side * .42 + axis * .29]
			for j in 4:
				var u = corners[j - 1]
				var v = corners[j]
				collision.append_array([foot + u, foot + v, cap + v, foot + u, cap + v, cap + u])
		if not landing:
			quad(prev + side, nose + side, nose - side, prev - side, STONE, 1)
		quad(nose + side, next + side, next - side, nose - side, COPING, 2 if landing else 0)
		index_triangle(prev + side, next + side, next - side, true)
		index_triangle(prev + side, next - side, prev - side, true)
		quad(prev + side + drop, prev - side + drop, next - side + drop, next + side + drop, STONE)
		var rail_end = landing or i == risers / 2 or i == risers + 1 or post.distance_squared_to(next) > 2.25
		for edge in [side, -side]:
			quad(prev + edge + drop, next + edge + drop, next + edge, nose + edge, STONE)
			if rail_end:
				rail(post + edge, next + edge, true)
		if rail_end:
			post = next
		prev = next


func pillar(city, center: Vector3, side: Vector3):
	var floor_y = city.terrain_height(center.x, center.z)
	var foot = Vector3(center.x, floor_y, center.z)
	var across = side.normalized()
	var along = across.cross(Vector3.UP)
	var up = Vector3.UP
	var height = center.y - floor_y
	# Octagonal concrete shaft with a buried footing, two bands at road
	# level and a flared head. Collision follows the same sides as the mesh.
	var concrete = Color("b2a896")
	var base = Color("70695e")
	var yellow = Color("e3aa47")
	var heights = [-.45, .26, .4, .63, .82, 1.01, 1.20, height - 1.63, height - .90]
	var radii = [.62, .62, .46, .46, .46, .46, .46, .46, .51]
	var colors = [base, STONE, RAIL, yellow, RAIL, yellow, concrete, STONE]
	var prev := PackedVector3Array()
	for ring in heights.size():
		var row := PackedVector3Array()
		var width = side.length() * .78 if ring == heights.size() - 1 else radii[ring]
		for j in 8:
			var angle = (j + .5) * TAU / 8.
			row.append(foot + up * heights[ring] + across * (cos(angle) * width)
					+ along * (sin(angle) * radii[ring]))
		if ring:
			for j in 8:
				var a = prev[j - 1]
				var b = prev[j]
				var c = row[j]
				var d = row[j - 1]
				quad(a, b, c, d, colors[ring - 1])
				collision.append_array([a, b, c, a, c, d])
		prev = row
	var cap = center - up * .92
	beam(cap - side * .94, cap + side * .94, along * .51, up * .33, COPING)
	for sign in [-1., 1.]:
		var pad = cap + side * (sign * .61) + up * .33
		beam(pad - across * .23, pad + across * .23, along * .21, up * .16, RAIL)


func skybridge(city, path: Curve2D, deck, raised: Array):
	var length = path.get_baked_length()
	var radius = deck.width * .5 + .16
	var first = 0. if raised[0] else STAIRS
	var last = length if raised[1] else length - STAIRS
	var steps = ceili(last - first)
	var bays = ceili((last - first) / 18.)
	var zone = clearance_zone(deck) if deck.under else Vector2.INF
	var prev := Vector3.ZERO
	var old_side := Vector3.ZERO
	for i in range(steps + 1):
		var t = float(i) / steps
		var d = lerpf(first, last, t)
		var p = path.sample_baked(d)
		var dir = path.sample_baked(maxf(d - .25, 0.)).direction_to(path.sample_baked(minf(d + .25, length)))
		var side = Vector3(dir.y, 0., -dir.x) * radius
		var arch = .48 * t * (1. - t)
		var center = Vector3(p.x, city.terrain_height(p.x, p.y) + CLEARANCE + .012 + arch, p.y)
		if i == 0 and not raised[0]:
			flight(city, path.sample_baked(0.), p, side)
		if i == steps and not raised[1]:
			flight(city, path.sample_baked(length), p, -side)
		# Place columns on the exact deck rows. Do not put one in the
		# carriageway or duplicate it at a branching walkway over a junction.
		var end_pier = (i == 0 and not raised[0]) or (i == steps and not raised[1])
		var bay = roundi(t * bays)
		var interior = bay > 0 and bay < bays and i == roundi(float(bay) * steps / bays)
		if end_pier or (interior and (d < zone.x - 1. or d > zone.y + 1.)):
			pillar(city, center, side)
		if i:
			var a = prev + old_side
			var b = center + side
			var c = center - side
			var e = prev - old_side
			quad(a, b, c, e, COPING, 2)
			index_triangle(a, b, c, true)
			index_triangle(a, c, e, true)
			var down = Vector3.DOWN * .46
			quad(a + down, e + down, c + down, b + down, STONE)
			quad(a + down, a, b, b + down, STONE, 3)
			quad(c + down, c, e, e + down, STONE, 3)
			# Leave enough room to turn into branches at shared landings.
			if (not raised[0] or d > radius + 1.) and (not raised[1] or length - d > radius):
				rail(a, b, i % 2 == 1)
				rail(e, c, i % 2 == 1)
		prev = center
		old_side = side


func build_span(city, path: Curve2D, deck):
	var width = deck.width
	var foot = deck.foot
	var length = path.get_baked_length()
	var raised = deck.get("raised", [false, false])
	var elevated = not deck.under.is_empty() or deck.has("raised")
	if elevated and foot:
		skybridge(city, path, deck, raised)
		return
	var zone = clearance_zone(deck) if deck.under else Vector2(length, 0.)
	var rise = minf(length * (.055 if foot else .038), 3.2)
	var arches = 1 if elevated else maxi(1, roundi(length / 23.))
	var steps = maxi(10, ceili(length / arches))
	var across = 2 * ceili(width / 3.)
	var radius = width * .5 + (.16 if foot else .62)
	var pavement = Color("b4997e") if foot else Color("595755")
	var previous := PackedVector3Array()
	var old_drop := Vector3.ZERO
	var first = path.get_point_position(0)
	var last = path.get_point_position(path.point_count - 1)
	var start_y = city.terrain_height(first.x, first.y)
	var end_y = city.terrain_height(last.x, last.y)
	for i in range(steps * arches + 1):
		var t = float(i) / (steps * arches)
		var d = t * length
		var center = path.sample_baked(d)
		var dir = path.sample_baked(maxf(0., d - 1.)).direction_to(path.sample_baked(minf(length, d + 1.)))
		var row := PackedVector3Array()
		var approach = 0.
		if elevated:
			# Leave a full row beyond the traffic envelope on each side.
			var entry = 1. if raised[0] else smoothstep(0., zone.x - 1., d)
			var exit = 1. if raised[1] else smoothstep(0., length - zone.y - 1., length - d)
			approach = entry * exit
		# Blend out the cross slope and the channel dip between the two bank heights.
		var lift = 4. * t * (1. - t) * rise
		var blend = smoothstep(0., minf(length * .5, 9.), minf(d, length - d))
		for j in range(across + 1):
			var p = center + dir.orthogonal() * radius * (1. - 2. * j / across)
			var ground = city.terrain_height(p.x, p.y)
			var grade = lerpf(ground, lerpf(start_y, end_y, t), blend)
			var y = maxf(ground + .35 * lift, grade + lift) + .012
			if elevated:
				y = maxf(y, ground + .012 + approach * CLEARANCE + lift * .32)
			row.append(Vector3(p.x, y, p.y))
		# The elliptical vault drops into the riverbed at each pier.
		var x = 2. * (i % steps) / steps - 1.
		var drop = Vector3.DOWN * (.23 + (rise + 2.4) * (1. - sqrt(maxf(0., 1. - x * x))))
		if elevated:
			# Keep the underside shallow everywhere over traffic, including skew crossings.
			drop = Vector3.DOWN * (.35 + .36 * x * x + (1. - approach) * 1.6)
		if i % steps == 0 and i > 0 and i < steps * arches:
			pier(city, row[0], row[-1])
		if i > 0:
			var over_road = foot or (deck.under and d >= zone.x - 1. and d <= zone.y + 2.)
			for j in across:
				var a = previous[j]
				var b = row[j]
				var c = row[j + 1]
				var e = previous[j + 1]
				quad(a, b, c, e, pavement)
				index_triangle(a, b, c, over_road)
				index_triangle(a, c, e, over_road)
			quad(previous[0] + old_drop, previous[-1] + old_drop, row[-1] + drop, row[0] + drop, STONE)
			for side in [0, -1]:
				var a = previous[side]
				var b = row[side]
				quad(a, b, b + drop, a + old_drop, STONE)
				var trim = Vector3.UP * .16
				var tint = COPING.darkened(.08 if i % 2 else 0.)
				# A projecting stone rim traces each arch.
				var out = Vector3(dir.y, 0., -dir.x) * (.035 if side == 0 else -.035)
				quad(a + old_drop + out, b + drop + out, b + drop + trim + out, a + old_drop + trim + out, tint)
				# Leave the corners of intersecting roads open.
				if i > 1 and i < steps * arches:
					rail(a, b, i % 3 == 2)
		previous = row
		old_drop = drop


func build(_city):
	material.shader = preload("res://bridge.gdshader")
	material.set_shader_parameter("trim", preload("res://map/bridge_trim.png"))
	for deck in JSON.parse_string(FileAccess.get_file_as_string("res://map/bridges.json")):
		var path = span_path(deck)
		var area = Rect2(path.get_point_position(0), Vector2.ZERO)
		for i in path.point_count:
			area = area.expand(path.get_point_position(i))
		decks.append([area.grow(deck.width), deck])


func crosses_skybridge(a: Vector2, b: Vector2) -> bool:
	for id in sky_paths:
		var path = sky_paths[id]
		var width = decks[id][1].width * .5 + 1.3
		for i in range(1, path.point_count):
			var pair = Geometry2D.get_closest_points_between_segments(a, b,
					path.get_point_position(i - 1), path.get_point_position(i))
			if pair[0].distance_squared_to(pair[1]) < width * width:
				return true
	return false


func finish_mesh() -> ArrayMesh:
	# Each span gets its own 16-bit position bounds. Keep navigation and
	# collision coordinates at full precision, independent of the render mesh.
	surface.index()
	return surface.commit(null, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)


func stream(here: Vector2):
	var city = get_parent()
	# Multiple adjoining spans can belong to a single OSM way.
	for id in decks.size():
		var entry = decks[id]
		var area = entry[0]
		var deck = entry[1]
		var distance = here.distance_to(here.clamp(area.position, area.end))
		if active.has(id):
			if distance > 820.:
				for key in active[id][1]:
					tiles[key] = tiles[key].filter(func(t): return t[8] != id)
					if tiles[key].is_empty():
						tiles.erase(key)
				active[id][0].queue_free()
				active.erase(id)
				sky_paths.erase(id)
			continue
		if distance > 640.:
			continue
		coverage = {}
		deck_id = id
		surface = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var path = span_path(deck)
		if deck.foot and (deck.under or deck.has("raised")):
			sky_paths[id] = path
		build_span(city, path, deck)
		var node = MeshInstance3D.new()
		node.mesh = finish_mesh()
		node.material_override = material
		node.visibility_range_end = 1200.
		node.set_meta("way", deck.id)
		add_child(node)
		node.add_child(city.collider(collision))
		collision.clear()
		active[id] = [node, coverage]
	surface = null
