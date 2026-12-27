extends RefCounted


var tiles := {}
var active := {}
var mesh := SphereMesh.new()


func _init():
	for p in FileAccess.get_file_as_bytes("res://map/stones.bin").to_vector2_array():
		var key = Vector2i((p / 96.).floor())
		tiles.get_or_add(key, []).append(p)
	mesh.radius = 1.
	mesh.height = 2.
	mesh.radial_segments = 10
	mesh.rings = 5
	var material = ShaderMaterial.new()
	material.shader = preload("res://stones.gdshader")
	material.set_shader_parameter("relief", preload("res://map/relief.png"))
	mesh.material = material


func stream(city, here):
	var center = Vector2i((here / 96.).floor())
	var area = Rect2i(center - Vector2i(2, 2), Vector2i(5, 5))
	for key in active.keys():
		if not area.has_point(key):
			active[key].queue_free()
			active.erase(key)
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var key = Vector2i(x, y)
			if tiles.has(key) and not active.has(key):
				active[key] = scatter(city, tiles[key], hash(key))


func scatter(city, sites, seed_value):
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	var stones = MultiMesh.new()
	stones.transform_format = MultiMesh.TRANSFORM_3D
	stones.mesh = mesh
	stones.instance_count = sites.size() * 8
	var i = 0
	for site in sites:
		var radius = rng.randf_range(.18, .61)
		var angle = rng.randf() * TAU
		for j in 8:
			# Circles of successively smaller stones scattered around a larger one.
			var span = radius if j == 0 else radius * rng.randf_range(.12, .49)
			var distance = 0. if j == 0 else rng.randf_range(radius, .97)
			var p = site + Vector2.from_angle(angle) * distance
			var scale = Vector3(1., rng.randf_range(.36, .78), rng.randf_range(.53, .95)) * span
			var basis = Basis.IDENTITY.scaled(scale).rotated(Vector3.UP, rng.randf() * TAU)
			stones.set_instance_transform(i, Transform3D(basis, Vector3(p.x, city.terrain_height(p.x, p.y), p.y)))
			i += 1
			angle += rng.randf_range(1.6, 3.)
	var node = MultiMeshInstance3D.new()
	node.multimesh = stones
	node.visibility_range_end = 120.
	city.add_child(node)
	return node
