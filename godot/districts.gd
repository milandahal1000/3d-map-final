extends Node3D

const VIEW_DISTANCE = 2500.

# Outer blocks use the same façade material as the old city. Each compressed tile
# contains consecutive float32 arrays of positions, normals, colours, UV and UV2.
var tiles: Array
var active := {}
var source: FileAccess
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
	source = FileAccess.open("res://map/" + prefix + "blocks.bin", FileAccess.READ)
	tiles = data.tiles
	for tile in tiles:
		building_count += int(tile[7])


func blocked(point: Vector2) -> bool:
	if not bounds.has_point(point) or mask.is_empty():
		return true
	var pixel = Vector2i((point - bounds.position) / bounds.size * Vector2(size))
	return (mask[pixel.y * stride + (pixel.x >> 3)] & (128 >> (pixel.x & 7))) != 0


func load_tile(tile):
	source.seek(int(tile[4]))
	var data = source.get_buffer(int(tile[5])).decompress(int(tile[6]), FileAccess.COMPRESSION_DEFLATE)
	if data.size() != int(tile[6]):
		push_error("Cannot read city block at offset " + str(tile[4]))
		return null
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
	return node


func stream(pos: Vector3):
	var here = Vector2(pos.x, pos.z)
	if here.distance_squared_to(last) < 80. * 80.:
		return
	last = here
	for id in tiles.size():
		var tile = tiles[id]
		var near = here.clamp(Vector2(tile[0], tile[1]), Vector2(tile[2], tile[3]))
		var distance = here.distance_to(near)
		var node = active.get(id)
		if distance > 2300.:
			if node and distance > VIEW_DISTANCE:
				node.queue_free()
				active.erase(id)
			continue
		if not node:
			node = load_tile(tile)
			if not node:
				continue
			active[id] = node
		if distance < 180. and not node.get_child_count():
			node.add_child(get_parent().collider(node.mesh.get_faces()))
		elif distance > 360. and node.get_child_count():
			node.get_child(0).queue_free()
