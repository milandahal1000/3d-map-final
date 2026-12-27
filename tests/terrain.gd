extends SceneTree

# Exercise the checked-in coarse DEM without bringing up the traffic simulation.
func _initialize():
	var city = preload("res://city.gd").new()
	city.ground.shader = city.GROUND
	var store = preload("res://tile_store.gd").new("terrain")
	var data = store.read(Vector2i(-1, -1))
	var width = data.decode_u32(0)
	var height = data.decode_u32(4)
	var samples = data.slice(8, 8 + width * height * 12).to_vector3_array()
	city.install_horizon(data)
	var triangles = 0
	var seen = {}
	for sector in city.get_children():
		var surface = sector.mesh.surface_get_arrays(0)
		var vertices = surface[Mesh.ARRAY_VERTEX]
		var normals = surface[Mesh.ARRAY_NORMAL]
		triangles += surface[Mesh.ARRAY_INDEX].size() / 3
		for i in vertices.size():
			var point = vertices[i]
			if seen.has(point):
				assert(seen[point] == normals[i], "Adjacent sectors must agree on lighting")
			seen[point] = normals[i]
	assert(city.get_child_count() > 1)
	assert(triangles == 2 * (width - 1) * (height - 1))
	assert(seen.size() == samples.size())
	for point in samples:
		assert(point in seen)
	print(city.get_child_count(), " horizon sectors, ", triangles, " triangles, all elevations preserved")
	city.rani_cut = Rect2(780, -500, 190, 140)
	city.pond_surface = city.add_ground(null)
	for row in [[900, 319], [1200, 79], [2400, 19], [800, 319]]:
		city.update_pond(Vector2(row[0], -416))
		var mesh = city.pond_surface.mesh
		assert(mesh.size == city.rani_cut.size and mesh.subdivide_width == row[1])
		city.update_pond(Vector2(row[0] + 5, -416))
		assert(mesh == city.pond_surface.mesh, "Reuse the water mesh within each distance band")
	city.districts.free()
	city.bridges.free()
	city.halos.free()
	city.free()
	print("Pond distance checks passed")
	quit()
