extends Node3D

# Index the very same triangles used for walking so wheels, paint and feet agree.
const CELL := 4.
const STONE := Color("a38b74")
const COPING := Color("d7c4a4")
const RAIL := Color("35494b")
var tiles := {}
var surface: SurfaceTool
var collision := PackedVector3Array()


func index_triangle(a: Vector3, b: Vector3, c: Vector3):
	var p = Vector2(a.x, a.z)
	var u = Vector2(b.x, b.z) - p
	var v = Vector2(c.x, c.z) - p
	var area = u.cross(v)
	if absf(area) < .00001:
		return
	var lo = Vector2i((p.min(p + u).min(p + v) / CELL).floor())
	var hi = Vector2i((p.max(p + u).max(p + v) / CELL).floor())
	var triangle = [p, u, v, area, a.y, b.y - a.y, c.y - a.y]
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			var key = Vector2i(x, z)
			if not tiles.has(key):
				tiles[key] = []
			tiles[key].append(triangle)
	collision.append_array([a, b, c])


func deck_height(p: Vector2) -> float:
	var faces = tiles.get(Vector2i((p / CELL).floor()))
	if faces == null:
		return -INF
	var height := -INF
	for face in faces:
		var d = p - face[0]
		var u = d.cross(face[2]) / face[3]
		var v = face[1].cross(d) / face[3]
		if u >= -.0001 and v >= -.0001 and u + v <= 1.0001:
			height = maxf(height, face[4] + u * face[5] + v * face[6])
	return height


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color):
	surface.set_color(color)
	surface.set_normal((c - a).cross(b - a).normalized())
	for point in [a, b, c, a, c, d]:
		surface.add_vertex(point)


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


func build_span(city, path: Curve2D, width: float, foot: bool):
	var length = path.get_baked_length()
	var rise = minf(length * (.055 if foot else .038), 3.2)
	var arches = maxi(1, roundi(length / 23.))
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
		# Blend out the cross slope and the channel dip between the two bank heights.
		var lift = 4. * t * (1. - t) * rise
		var blend = smoothstep(0., minf(length * .5, 9.), minf(d, length - d))
		for j in range(across + 1):
			var p = center + dir.orthogonal() * radius * (1. - 2. * j / across)
			var ground = city.terrain_height(p.x, p.y)
			var grade = lerpf(ground, lerpf(start_y, end_y, t), blend)
			var y = maxf(ground + .35 * lift, grade + lift) + .012
			row.append(Vector3(p.x, y, p.y))
		# The elliptical vault drops into the riverbed at each pier.
		var x = 2. * (i % steps) / steps - 1.
		var drop = Vector3.DOWN * (.23 + (rise + 2.4) * (1. - sqrt(maxf(0., 1. - x * x))))
		if i % steps == 0 and i > 0 and i < steps * arches:
			pier(city, row[0], row[-1])
		if i > 0:
			for j in across:
				var a = previous[j]
				var b = row[j]
				var c = row[j + 1]
				var e = previous[j + 1]
				quad(a, b, c, e, pavement)
				index_triangle(a, b, c)
				index_triangle(a, c, e)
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


func build(city):
	var material = ShaderMaterial.new()
	material.shader = preload("res://bridge.gdshader")
	for deck in JSON.parse_string(FileAccess.get_file_as_string("res://map/bridges.json")):
		surface = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var path = Curve2D.new()
		for p in deck.path:
			path.add_point(Vector2(p[0], p[1]))
		build_span(city, path, deck.width, deck.foot)
		var node = MeshInstance3D.new()
		node.mesh = surface.commit()
		node.material_override = material
		node.visibility_range_end = 1200.
		node.set_meta("way", deck.id)
		add_child(node)
		node.add_child(city.collider(collision))
		collision.clear()
	surface = null
