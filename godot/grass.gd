extends Node3D

# Stream 8 m tiles. Each instance covers one square metre of the mapped grass.
const SIDE = 8
const OUTER = 12
const TURNS = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]
var mask: PackedByteArray
var origin: Vector2i
var stride: int
var active := {}
var last := Vector2i.MAX
var last_lod := Vector2.INF
var dense: ArrayMesh
var sparse: ArrayMesh
var material := ShaderMaterial.new()


func _ready():
	var extent = get_parent().grid.surface
	origin = Vector2i(extent[0], extent[1])
	stride = ceili(extent[2] / 8.)
	mask = FileAccess.get_file_as_bytes("res://map/grass.bin").decompress(
		stride * int(extent[3]), FileAccess.COMPRESSION_DEFLATE
	)
	if mask.size() != stride * int(extent[3]):
		push_error("Cannot read grass mask")
		set_process(false)
		return
	material.shader = preload("res://grass.gdshader")
	dense = blades(46)
	sparse = blades(OUTER)


func blades(count):
	# Both levels start with the same clumps. Extra blades shrink away before a tile changes mesh.
	var rng = RandomNumberGenerator.new()
	rng.seed = 2071
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var index = 0
	for i in count:
		var center = Vector2(rng.randf_range(.03, .97), rng.randf_range(.03, .97))
		var length = rng.randf_range(.10, .24)
		var dry = rng.randf()
		var reach = rng.randf_range(15., 22.) if i < OUTER else rng.randf_range(5., 7.8)
		for j in rng.randi_range(7, 12):
			var axis = Vector2.from_angle(rng.randf() * TAU)
			var point = center + axis * rng.randf_range(.0, .048)
			var base = Vector3(point.x, -.009, point.y)
			var height = length * rng.randf_range(.65, 1.24)
			var bend = Vector3(axis.x, 0., axis.y) * height * rng.randf_range(.26, .91)
			var width = Vector3(-axis.y, 0., axis.x) * rng.randf_range(.004, .012)
			var knee = base + bend * .28 + Vector3.UP * height * .61
			var tip = base + bend + Vector3.UP * height
			tool.set_color(Color(dry, rng.randf(), reach / 24.))
			tool.set_normal((Vector3.UP + bend * 2.).normalized())
			tool.set_uv2(point)
			tool.set_uv(Vector2.ZERO)
			if count == OUTER:
				# A single triangle keeps the same projected area beyond 8 m.
				tool.add_vertex(base - width * 1.25)
				tool.add_vertex(base + width * 1.25)
				tool.set_uv(Vector2(1., 0.))
				tool.add_vertex(tip)
				for k in 3:
					tool.add_index(index + k)
				index += 3
				continue
			tool.add_vertex(base - width)
			tool.add_vertex(base + width)
			tool.set_uv(Vector2(.61, 0.))
			tool.add_vertex(knee - width * .64)
			tool.add_vertex(knee + width * .64)
			tool.set_uv(Vector2(1., 0.))
			tool.add_vertex(tip)
			for k in [0, 1, 2, 2, 1, 3, 2, 3, 4]:
				tool.add_index(index + k)
			index += 5
	return tool.commit()


func make_tile(tile: Vector2i):
	var positions = []
	var city = get_parent()
	for j in SIDE:
		var offset = (tile.y * SIDE + j) * stride + tile.x
		if tile.x < 0 or tile.x >= stride or offset < 0 or offset >= mask.size():
			continue
		var row = mask[offset]
		if row == 0:
			continue
		for i in SIDE:
			if row & (128 >> i):
				positions.append(origin + tile * SIDE + Vector2i(i, j))
	if positions.is_empty():
		return null
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	# Compatibility multiplies blade reach (COLOR.b) by the instance colour.
	mm.use_colors = true
	mm.mesh = sparse
	mm.instance_count = positions.size()
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(tile)
	for i in positions.size():
		var p = positions[i]
		var y = city.height_at(p.x, p.y)
		var dx = city.height_at(p.x + 1, p.y) - y
		var dz = city.height_at(p.x, p.y + 1) - y
		var twist = city.height_at(p.x + 1, p.y + 1) - y - dx - dz
		var slope = Basis(Vector3(1., dx, 0.), Vector3.UP, Vector3(0., dz, 1.))
		mm.set_instance_transform(i, Transform3D(slope, Vector3(p.x, y, p.y)))
		var turn = TURNS[rng.randi() % 4]
		mm.set_instance_custom_data(i, Color(turn.x, turn.y, twist, rng.randf()))
		mm.set_instance_color(i, Color.WHITE)
	var node = MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _process(_delta):
	var camera = get_viewport().get_camera_3d()
	if not camera:
		return
	var pos = camera.global_position
	visible = pos.y - get_parent().height_at(pos.x, pos.z) < 26.
	if not visible:
		return
	var eye = Vector2(pos.x, pos.z) - Vector2(origin)
	var here = Vector2i((eye / SIDE).floor())
	if last == here and last_lod.distance_squared_to(eye) < 1.:
		return
	last_lod = eye
	if last != here:
		last = here
		var around = Rect2i(here - Vector2i(3, 3), Vector2i(7, 7))
		for tile in active.keys():
			if not around.has_point(tile):
				if active[tile]:
					active[tile].queue_free()
				active.erase(tile)
		for j in range(-3, 4):
			for i in range(-3, 4):
				var tile = here + Vector2i(i, j)
				if not tile in active:
					active[tile] = make_tile(tile)
	for tile in active:
		var node = active[tile]
		if not node:
			continue
		# Leave one metre for movement between checks, beyond each shader fade.
		var local = eye - Vector2(tile * SIDE)
		var d2 = local.distance_squared_to(local.clampf(0., SIDE))
		node.visible = d2 < 23. * 23.
		var mesh = dense if d2 < 9. * 9. else sparse
		if node.multimesh.mesh != mesh:
			node.multimesh.mesh = mesh
