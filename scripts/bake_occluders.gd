extends SceneTree

# Extract only broad opaque triangles from the rendered facades. Collision
# walls include extra height and stand-ins for landmarks and cannot be used.
func _initialize():
	var blocks = preload("res://tile_store.gd").new("blocks")
	var output = FileAccess.open("res://map/stream_occluders.bin", FileAccess.WRITE)
	output.store_buffer("KTM1".to_ascii_buffer())
	output.store_32(0)
	var index = PackedInt32Array()
	var total = 0
	for key in blocks.index:
		var faces = PackedVector3Array()
		for surface in bytes_to_var(blocks.read(key))[0]:
			var p: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
			assert(surface[Mesh.ARRAY_INDEX] == null)
			for i in range(0, p.size(), 3):
				var cross = (p[i+1] - p[i]).cross(p[i+2] - p[i])
				if absf(cross.y) > .01 or cross.length_squared() < 54. * 54.:
					continue
				faces.append(p[i])
				faces.append(p[i+1])
				faces.append(p[i+2])
		if faces.is_empty():
			continue
		total += faces.size() / 3
		var raw = faces.to_byte_array()
		var packed = raw.compress(FileAccess.COMPRESSION_DEFLATE)
		index.append_array([key.x, key.y, output.get_position(), packed.size(), raw.size()])
		output.store_buffer(packed)
	var offset = output.get_position()
	output.store_buffer(index.to_byte_array())
	output.seek(4)
	output.store_32(offset)
	output.close()
	print(total, " wall triangles across ", index.size() / 5, " city blocks")
	quit()
