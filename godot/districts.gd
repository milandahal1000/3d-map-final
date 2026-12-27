extends Node3D

const VIEW_DISTANCE = 2500.

# Outer blocks use the same façade material as the old city. Each compressed tile
# contains consecutive float32 arrays of positions, normals, colours, UV and UV2.
var tiles: Array
var window = preload("res://stream_window.gd").new()
var active = window.active
var index := {}
var path: String
var chunks := {}
var last = Vector2.INF
var mask: PackedByteArray
var size: Vector2i
var stride: int
var bounds: Rect2
var building_count := 0


func setup(data, prefix := ""):
	var r = data.grid.region
	bounds = Rect2(r[0], r[1], r[2], r[3])
	size = Vector2i(data.mask_size[0], data.mask_size[1])
	stride = ceili(size.x / 8.)
	mask = FileAccess.get_file_as_bytes("res://map/" + prefix + "blocked.bin").decompress(
		stride * size.y, FileAccess.COMPRESSION_DEFLATE
	)
	setup_blocks(data.tiles, prefix)


func setup_blocks(records, prefix):
	path = "res://map/" + prefix + "blocks.bin"
	window.install = load_tile
	tiles = records
	for id in tiles.size():
		var tile = tiles[id]
		index[id] = Vector3i(tile[4], tile[5], tile[6])
		var cell = Vector2i(floori(tile[0] / 512.), floori(tile[1] / 512.))
		var end = Vector2i(floori(tile[2] / 512.), floori(tile[3] / 512.))
		for x in range(cell.x, end.x + 1):
			for z in range(cell.y, end.y + 1):
				chunks.get_or_add(Vector2i(x, z), []).append(id)
		building_count += int(tile[7])


func blocked(point: Vector2) -> bool:
	if not bounds.has_point(point) or mask.is_empty():
		return true
	var pixel = Vector2i((point - bounds.position) / bounds.size * Vector2(size))
	return (mask[pixel.y * stride + (pixel.x >> 3)] & (128 >> (pixel.x & 7))) != 0


func read(id):
	return preload("res://tile_store.gd").unpack(FileAccess.open(path, FileAccess.READ), index[id])


func _exit_tree():
	window.close()


func _process(_delta):
	window.pump(Time.get_ticks_usec() + 1400)


func load_tile(id, data: PackedByteArray):
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	var unit = data.size() / 14
	arrays[Mesh.ARRAY_VERTEX] = data.slice(0, 3 * unit).to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL] = data.slice(3 * unit, 6 * unit).to_vector3_array()
	arrays[Mesh.ARRAY_COLOR] = data.slice(6 * unit, 10 * unit).to_color_array()
	arrays[Mesh.ARRAY_TEX_UV] = data.slice(10 * unit, 12 * unit).to_vector2_array()
	arrays[Mesh.ARRAY_TEX_UV2] = data.slice(12 * unit).to_vector2_array()
	var node = MeshInstance3D.new()
	node.mesh = ArrayMesh.new()
	node.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	node.material_override = get_parent().facade
	add_child(node)
	update_collision(id, node)
	return node


func update_collision(id, node):
	var tile = tiles[id]
	var near = last.clamp(Vector2(tile[0], tile[1]), Vector2(tile[2], tile[3]))
	var distance = last.distance_to(near)
	if distance < 180. and not node.get_child_count():
		node.add_child(get_parent().collider(node.mesh.get_faces()))
	elif distance > 360. and node.get_child_count():
		node.get_child(0).free()


func stream(pos: Vector3):
	var here = Vector2(pos.x, pos.z)
	if here.distance_squared_to(last) < 48. * 48.:
		return
	last = here
	var city = get_parent()
	var radius = [750., 1200., 1750., 2300.][city.detail]
	var ahead = here + city.view_ahead.limit_length(240.)
	var cell = Vector2i((here / 512.).floor())
	var n = ceili((radius + 240.) / 512.)
	window.begin()
	for x in range(cell.x - n, cell.x + n + 1):
		for z in range(cell.y - n, cell.y + n + 1):
			for id in chunks.get(Vector2i(x, z), []):
				if window.wanted.has(id):
					continue
				var tile = tiles[id]
				var lo = Vector2(tile[0], tile[1])
				var hi = Vector2(tile[2], tile[3])
				var dist = here.distance_to(here.clamp(lo, hi))
				var priority = minf(dist, ahead.distance_to(ahead.clamp(lo, hi)))
				if priority < radius or (dist < radius + 180. and id in active):
					window.request(id, self, priority, dist < 225.)
					if id in active:
						update_collision(id, active[id])
	window.commit()
