extends SceneTree

# Exercise the same workshop assets, cell selection and transforms used by a ride.
const Markets = preload("res://markets.gd")
const Kit = preload("res://valley_kit.gd")


func height_at(x, z):
	return .03 * x - .02 * z


func _initialize():
	var items = {}
	Markets.ornaments(self, Vector2i.ZERO, items)
	assert(items.is_empty())
	var keys := {}
	for row in Markets.ASAN_SHRINES:
		keys[Vector2i((Vector2(row[0], row[1]) / 80.).floor())] = true
	for key in keys:
		Markets.ornaments(self, key, items)
	assert(items.Portal.size() == 4 and items.Tundal.size() == 20 and items.Gajura.size() == 2)
	for id in items:
		var mesh = Kit.mesh(id)
		assert(mesh.get_surface_count() == 1 and mesh.get_aabb().has_volume())
		for placement in items[id]:
			assert(placement.basis.determinant() > 0.)
	for i in Markets.ASAN_SHRINES.size():
		var row = Markets.ASAN_SHRINES[i]
		var base = Vector3(row[0], height_at(row[0], row[1]) + Markets.PLINTH, row[1])
		for j in 2:
			var door = items.Portal[2*i + j]
			assert(door.origin.is_equal_approx(base + door.basis.z * row[2] * .44))
		var cap = base + Vector3.UP * (2.5 + 1.25 * (row[3] - 1) + row[3] * Markets.ROOF_RISE)
		assert(items.Gajura[i].origin.is_equal_approx(cap))
	print("Asan shrine placements and imported meshes passed")
	quit()
