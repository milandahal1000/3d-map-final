extends SceneTree

# Use the same building generator as the geometry tests. Each block carries
# independent render and collision faces. No scene instances are serialized.
func _initialize():
	var city = preload("res://city.gd").new()
	# Share the game's extended approaches and bends with the footprint bake.
	var args = OS.get_cmdline_user_args()
	if args and args[0] == "--paths":
		var paths = []
		for deck in JSON.parse_string(FileAccess.get_file_as_string("res://map/bridges.json")):
			var curve = city.bridges.span_path(deck)
			var points = []
			for i in curve.point_count:
				var p = curve.get_point_position(i)
				points.append([p.x, -p.y])
			paths.append([points, deck.width * .5 + (.16 if deck.foot else .62)])
		var output = FileAccess.open(args[1], FileAccess.WRITE)
		output.store_string(JSON.stringify(paths))
		output.close()
		finish(city)
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://map/city.json"))
	city.grid = data.grid
	city.load_grid(JSON.parse_string(FileAccess.get_file_as_string("res://map/lalitpur.json")).grid,
		JSON.parse_string(FileAccess.get_file_as_string("res://map/north.json")).grid)
	var replaced = {"way/194744621": true, "way/257438046": true}
	var path = ProjectSettings.globalize_path("res://").path_join("../build/playable_core.json")
	var buildings = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not buildings:
		push_error("Run scripts/building_sites.py before baking building meshes")
		quit(1)
		return
	for key in data.valley:
		city.landmarks[key] = data.valley[key].pin
	for key in city.landmarks:
		if key != "hanuman_dhoka":
			replaced[city.landmarks[key][4]] = true
	var groups = {}
	for b in buildings:
		var center = Vector2.ZERO
		for i in b.outer.size() - 1:
			center += Vector2(b.outer[i][0], -b.outer[i][1])
		center /= b.outer.size() - 1
		groups.get_or_add(Vector2i((center / 104.).floor()), []).append(b)
	var file = FileAccess.open("res://map/stream_blocks.bin", FileAccess.WRITE)
	file.store_buffer("KTM1".to_ascii_buffer())
	file.store_32(0)
	var index = PackedInt32Array()
	for key in groups:
		for b in groups[key]:
			city.building(b, b.id in replaced)
		var surfaces = []
		for tool in city.blocks.values():
			var arrays = tool.commit_to_arrays()
			if arrays[Mesh.ARRAY_VERTEX] != null:
				surfaces.append(arrays)
		var raw = var_to_bytes([surfaces, city.wall_faces, city.tanks])
		var packed = raw.compress(FileAccess.COMPRESSION_DEFLATE)
		index.append_array([key.x, key.y, file.get_position(), packed.size(), raw.size()])
		file.store_buffer(packed)
		city.blocks.clear()
		city.wall_faces.clear()
		city.tanks.clear()
	var offset = file.get_position()
	file.store_buffer(index.to_byte_array())
	file.seek(4)
	file.store_32(offset)
	file.close()
	print("Baked ", groups.size(), " blocks")
	finish(city)


func finish(city):
	city.bridges.free()
	city.halos.free()
	city.districts.free()
	city.free()
	quit()
