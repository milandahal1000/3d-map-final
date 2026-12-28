extends RefCounted

# Metre-high prototypes. UV2 carries the surface type and local light exposure.
enum { BARK, SPRAY, CROWN, CANOPY_CARD, TRUNK_CARD }
const LOD_END = [94., 268., 1050.]
var mesh := SurfaceTool.new()
var material := ShaderMaterial.new()
var levels := []
var mask: PackedByteArray
var stride: int
var corner: Vector2
var active := {}
var last := Vector2i.MAX


func point(p, normal, uv, kind, exposure):
	mesh.set_uv(uv)
	mesh.set_uv2(Vector2(kind, exposure))
	mesh.set_normal(normal)
	mesh.add_vertex(p)


func limb(a: Vector3, b: Vector3, r1: float, r2: float, sides: int, trunk := false):
	# Use level rings for the main trunk so adjacent sections share their edges.
	var axis = Vector3.UP if trunk else (b - a).normalized()
	var shade = .78 + a.y * .28 if trunk else .82
	var end_shade = .78 + b.y * .28 if trunk else 1.
	var radial = Vector3.RIGHT.cross(axis).normalized()
	for i in sides:
		var u = float(i) / sides
		var v = float(i + 1) / sides
		var n = radial.rotated(axis, u * TAU)
		var m = radial.rotated(axis, v * TAU)
		point(a + n * r1, n, Vector2(u, 1), BARK, shade)
		point(b + n * r2, n, Vector2(u, 0), BARK, end_shade)
		point(b + m * r2, m, Vector2(v, 0), BARK, end_shade)
		point(b + m * r2, m, Vector2(v, 0), BARK, end_shade)
		point(a + m * r1, m, Vector2(v, 1), BARK, shade)
		point(a + n * r1, n, Vector2(u, 1), BARK, shade)


func leaves(base: Vector3, reach: Vector3, side: Vector3, kind: int, exposure: float):
	for uv in [Vector2.DOWN, Vector2.ZERO, Vector2.RIGHT, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
		var p = base + side * (uv.x * 2. - 1.) + reach * (1. - uv.y)
		# Orient normals around the crown so each spray catches light as a volume.
		var normal = (p - Vector3.UP * .55).normalized()
		point(p, normal, uv, kind, exposure)


func build_tree(lod: int):
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	if lod == 2:
		# Camera-facing impostor. The canopy can tilt towards an aerial view.
		leaves(Vector3.DOWN * .05, Vector3.UP * .57, Vector3.RIGHT * .022, TRUNK_CARD, .83)
		leaves(Vector3.UP * .22, Vector3.UP * .87, Vector3.RIGHT * .54, CANOPY_CARD, 1.1)
		mesh.index()
		var card = mesh.commit()
		card.custom_aabb = AABB(Vector3(-.66, -.08, -.66), Vector3(1.32, 1.38, 1.32))
		return card
	var rng = RandomNumberGenerator.new()
	rng.seed = 2071
	var trunk = Vector3.DOWN * .06
	var radius = .045
	if lod == 0:
		for i in 6:
			var root = Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 6.) * (.069 + .009 * sin(i * 4.))
			limb(root - Vector3.UP * .006, Vector3.UP * (.055 + .014 * sin(i * 5.)), .007, .018, 5)
	for i in 7:
		var pos = Vector3(sin(i * 1.9) * .018, .09 + i * .105, sin(i * 2.8) * .031)
		var next = .027 - i * .0034
		limb(trunk, pos, radius, next, 9 if lod == 0 else 4, true)
		trunk = pos
		radius = next
		if i < 2:
			continue
		for j in 3:
			var angle = (i * 3 + j) * 2.4 + rng.randf_range(-.2, .2)
			var out = Vector3.RIGHT.rotated(Vector3.UP, angle)
			var spread = [.25, .27, .24, .17, .074][i - 2] * rng.randf_range(.77, 1.2)
			var end = pos + out * spread + Vector3.UP * rng.randf_range(.09, .19)
			var elbow = pos.lerp(end, .48) + Vector3.UP * rng.randf_range(-.04, .06)
			var thick = radius * .72
			if lod == 0:
				limb(pos, elbow, thick, thick * .61, 5)
				limb(elbow, end, thick * .68, .003, 4)
			else:
				limb(pos, end, thick, .003, 3)
			var shade = .57 + end.y * .62
			if lod == 1:
				for side in [Vector3.UP, out]:
					leaves(end - side * .188, side * .427, out.cross(Vector3.UP) * .246, CROWN, shade)
				continue
			for k in 4:
				var axis = out.rotated(Vector3.UP, (k - 1.5) * 1.26)
				var twig = end + axis * .084 + Vector3.UP * (.02 if k % 2 else .069)
				limb(end, twig, .004, .0015, 3)
				for l in 2:
					var aim = axis.rotated(Vector3.UP, -.65 if l else .65)
					var rise = -.077 if l else .127
					var reach = aim * .151 + Vector3.UP * rise
					var side = aim.cross(Vector3.UP).rotated(reach.normalized(), k * 1.18) * .111
					leaves(twig, reach, side, SPRAY, shade)
	mesh.index()
	return mesh.commit()


func use_mask(bounds: Rect2, district: String, prototype):
	material = prototype.material
	levels = prototype.levels
	corner = bounds.position
	stride = ceili(bounds.size.x / 64.)
	mask = FileAccess.get_file_as_bytes("res://map/%s_trees.bin" % district).decompress(
		stride * ceili(bounds.size.y / 8.), FileAccess.COMPRESSION_DEFLATE)


var mapped
var local := {}


func plant(city):
	material.shader = preload("res://foliage.gdshader")
	material.set_shader_parameter("foliage", preload("res://map/foliage.png"))
	levels = [build_tree(0), build_tree(1), build_tree(2)]
	use_mask(city.lalitpur.bounds, "lalitpur", self)
	mapped = preload("res://tile_store.gd").new("trees")


func stream_mapped(city, here):
	var center = Vector2i((here / 110.).floor())
	var radius = [2, 4, 6, 8][city.detail]
	var area = Rect2i(center - Vector2i(radius, radius), Vector2i.ONE * (2 * radius + 1))
	for key in local.keys():
		if not area.has_point(key):
			local[key].queue_free()
			local.erase(key)
	var rng = RandomNumberGenerator.new()
	for x in range(area.position.x, area.end.x):
		for z in range(area.position.y, area.end.y):
			var key = Vector2i(x, z)
			if key in local or not key in mapped.index:
				continue
			rng.seed = hash(key)
			var group = []
			for p in mapped.read(key).to_vector3_array():
				var y = city.terrain_height(p.x, p.y)
				if city.bridges.deck_height(Vector2(p.x, p.y)) == -INF:
					group.append(tree(Vector3(p.x, y, p.y), p.z, rng))
			var parent = Node3D.new()
			city.add_child(parent)
			if group:
				add_group(parent, group)
			local[key] = parent


func tree(origin: Vector3, height: float, rng: RandomNumberGenerator):
	var detail = Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
	var width = rng.randf_range(.66, 1.02) if detail.g < .82 else .49
	if detail.g < .09:
		width = 1.1
	var rotation = Basis(Vector3.UP, rng.randf() * TAU)
	var basis = rotation.scaled_local(Vector3(width, 1., width * rng.randf_range(.81, 1.16)) * height)
	return [Transform3D(basis, origin), detail]


func add_group(parent, group: Array, far := 1050.):
	# One buffer of transform rows and tint per grove, shared by all LOD uploads.
	var data := PackedFloat32Array()
	data.resize(group.size() * 16)
	for i in group.size():
		var pose: Transform3D = group[i][0]
		for row in 3:
			var k = i * 16 + row * 4
			data[k] = pose.basis.x[row]
			data[k + 1] = pose.basis.y[row]
			data[k + 2] = pose.basis.z[row]
			data[k + 3] = pose.origin[row]
		var color: Color = group[i][1]
		for j in 4:
			data[i * 16 + 12 + j] = color[j]
	for lod in levels.size():
		var node = MultiMeshInstance3D.new()
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = levels[lod]
		mm.instance_count = group.size()
		mm.buffer = data
		if lod == 2:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.multimesh = mm
		node.material_override = material
		node.visibility_range_begin = LOD_END[lod - 1] if lod else 0.
		node.visibility_range_end = minf(far, LOD_END[lod])
		parent.add_child(node)


func stream(city, here: Vector2):
	var origin = corner
	var tile := Vector2i(((here - origin) / 128.).floor())
	if last == tile:
		return
	last = tile
	if mapped:
		stream_mapped(city, here)
	var area := Rect2i(tile - Vector2i(6, 6), Vector2i(13, 13))
	for key in active.keys():
		if not area.has_point(key):
			if active[key]:
				active[key].queue_free()
			active.erase(key)
	for z in range(maxi(0, area.position.y), area.end.y):
		for x in range(maxi(0, area.position.x), area.end.x):
			var key = Vector2i(x, z)
			if not active.has(key):
				active[key] = grove(city, key, origin)


func grove(city, tile: Vector2i, origin: Vector2):
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(tile)
	var group := []
	for row in range(tile.y * 16, tile.y * 16 + 16):
		for column in range(tile.x * 2, mini(stride, tile.x * 2 + 2)):
			var index := row * stride + column
			if index >= mask.size() or not mask[index]:
				continue
			for bit in 8:
				if mask[index] & (128 >> bit):
					var x = origin.x + (column * 8 + bit) * 8 + rng.randf_range(1., 7.)
					var z = origin.y + row * 8 + rng.randf_range(1., 7.)
					var p = Vector3(x, city.terrain_height(x, z), z)
					if city.bridges.deck_height(Vector2(p.x, p.z)) == -INF:
						group.append(tree(p, rng.randf_range(6., 14.), rng))
	if group.is_empty():
		return null
	var parent = Node3D.new()
	city.add_child(parent)
	add_group(parent, group, 640.)
	return parent
