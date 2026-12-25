extends Node3D

# Two approaches alternate, each followed by amber and a short all-red interval.
const GREEN := 11.
const AMBER := 2.5
const HALF := 15.
const DARK := Color("242b30")
const GOLD := Color("f3b349")
const TILE := 160.
var stops := {}
var clock := 0.
var finish := ShaderMaterial.new()
var model: ArrayMesh
var tiles := {}
var active := {}
var last := Vector2i.MAX


func setup(lanes: PackedVector4Array):
	finish.shader = preload("res://signals.gdshader")
	finish.set_shader_parameter("timing", Vector3(GREEN, GREEN + AMBER, HALF))
	model = signal_mesh()
	for junction in JSON.parse_string(FileAccess.get_file_as_string("res://map/junctions.json")):
		var center = Vector2(junction.center[0], junction.center[1])
		var stagger = fposmod(center.x + center.y, HALF * 2.)
		for arm in junction.arms:
			var offset = fposmod(stagger + HALF * arm.phase, HALF * 2.)
			var point = Vector2(arm.point[0], arm.point[1])
			var dir = Vector2(arm.direction[0], arm.direction[1]).normalized()
			var tile = Vector2i((point / TILE).floor())
			if not tiles.has(tile):
				tiles[tile] = []
			tiles[tile].append([point, dir, arm.width * .5, offset])
			for hit in arm.lanes:
				var lane = int(hit[0])
				var start = lanes[lane]
				var end = lanes[int(start.w)]
				var length = Vector2(end.x - start.x, end.y - start.y).length()
				stops[lane] = Vector2(length - hit[1], offset)


func draw_tile(tile: Vector2i):
	var city = get_parent().get_parent()
	var batch = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.mesh = model
	batch.instance_count = tiles[tile].size()
	for i in batch.instance_count:
		var arm = tiles[tile][i]
		var dir = arm[1]
		var p = arm[0] + dir.orthogonal() * (arm[2] + .3)
		var base = Vector3(p.x, city.height_at(p.x, p.y), p.y)
		batch.set_instance_transform(i, Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.y)), base))
		# Compatibility multiplies the lamp vertex colour by the per-instance tint.
		batch.set_instance_color(i, Color.WHITE)
		batch.set_instance_custom_data(i, Color(arm[3], 0., 0.))
	var node = MultiMeshInstance3D.new()
	node.multimesh = batch
	node.material_override = finish
	add_child(node)
	return node


func _process(_delta):
	var camera = get_viewport().get_camera_3d()
	if not camera:
		return
	var p = camera.global_position
	var tile = Vector2i((Vector2(p.x, p.z) / TILE).floor())
	if tile == last:
		return
	last = tile
	var near = Rect2i(tile - Vector2i(1, 1), Vector2i(3, 3))
	for key in active.keys():
		if not near.has_point(key):
			active[key].queue_free()
			active.erase(key)
	for y in range(near.position.y, near.end.y):
		for x in range(near.position.x, near.end.x):
			var key = Vector2i(x, y)
			if tiles.has(key) and not active.has(key):
				active[key] = draw_tile(key)


# The player's bike is free-steering, so intersect its front wheel path with
# nearby inbound stop bars instead of relying on an NPC lane number.
func rider_limit(p: Vector2, forward: Vector2, speed: float) -> float:
	var limit := INF
	var tile = Vector2i((p / TILE).floor())
	for y in range(tile.y - 1, tile.y + 2):
		for x in range(tile.x - 1, tile.x + 2):
			for arm in tiles.get(Vector2i(x, y), []):
				var dir = arm[1]
				var cosine = dir.dot(forward)
				if cosine < .55:
					continue
				var delta = arm[0] - p
				var travel = delta.dot(dir) / cosine
				if travel < 0. or travel > 24. or absf(delta.cross(forward)) > arm[2] * cosine:
					continue
				if must_stop(arm[3], travel, speed):
					limit = minf(limit, sqrt(12. * maxf(0., travel - .45)))
	return limit


func advance(delta: float):
	clock = fposmod(clock + delta, HALF * 2.)
	finish.set_shader_parameter("clock", clock)


func must_stop(offset: float, gap: float, speed: float) -> bool:
	var phase = fposmod(clock + offset, HALF * 2.)
	# Clear the junction if the front bumper has passed the bar or braking on amber is too late.
	return gap >= 0. and phase >= GREEN and (phase >= GREEN + AMBER or gap >= speed * speed / 12.)


func part(surface, mesh: PrimitiveMesh, origin: Vector3, color: Color, lamp := 0.):
	var data = mesh.get_mesh_arrays()
	for i in data[Mesh.ARRAY_INDEX]:
		var v = data[Mesh.ARRAY_VERTEX][i]
		var n = data[Mesh.ARRAY_NORMAL][i]
		if lamp:
			v = v.rotated(Vector3.RIGHT, PI / 2.)
			n = n.rotated(Vector3.RIGHT, PI / 2.)
		surface.set_normal(n)
		surface.set_color(color)
		surface.set_uv(Vector2(lamp, 0.))
		surface.add_vertex(origin + v)


func signal_mesh():
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var post = CylinderMesh.new()
	post.radial_segments = 12
	post.top_radius = .067
	post.bottom_radius = .085
	post.height = 2.8
	part(surface, post, Vector3.UP * 1.4, DARK)
	post.top_radius = .09
	post.bottom_radius = .09
	post.height = .24
	for i in 5:
		part(surface, post, Vector3.UP * (.33 + i * .47), GOLD)
	var box = BoxMesh.new()
	box.size = Vector3(.4, .24, .4)
	part(surface, box, Vector3.UP * .12, Color("afa79a"))
	box.size = Vector3(.57, 1.5, .36)
	part(surface, box, Vector3.UP * 3.34, DARK)
	box.size = Vector3(.50, .05, .25)
	post.top_radius = .18
	post.bottom_radius = .18
	post.height = .045
	post.radial_segments = 20
	var bulbs = [Color("ff1b0d"), Color("ffaf06"), Color("14ff56")]
	for i in 3:
		var y = 3.8 - i * .46
		part(surface, box, Vector3(0, y + .212, .265), DARK)
		part(surface, post, Vector3(0, y, .19), bulbs[i], i + 1.)
	return surface.commit()
