extends RefCounted


static func build(city):
	var tiles := {}
	for p in FileAccess.get_file_as_bytes("res://map/stones.bin").to_vector2_array():
		var key = Vector2i((p / 96.).floor())
		if not tiles.has(key):
			tiles[key] = []
		tiles[key].append(p)
	var mesh = SphereMesh.new()
	mesh.radius = 1.
	mesh.height = 2.
	mesh.radial_segments = 10
	mesh.rings = 5
	var material = ShaderMaterial.new()
	material.shader = preload("res://stones.gdshader")
	material.set_shader_parameter("relief", preload("res://map/relief.png"))
	mesh.material = material
	var rng = RandomNumberGenerator.new()
	rng.seed = 2071
	for sites in tiles.values():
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
