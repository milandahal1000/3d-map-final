extends SceneTree

const Traffic = preload("res://traffic.gd")
const Forest = preload("res://forest.gd")
const Grass = preload("res://grass.gd")
var failures = 0


func check(ok, why):
	if not ok:
		push_error(why)
		failures += 1


func _initialize():
	run.call_deferred()


func run():
	var camera = Camera3D.new()
	root.add_child(camera)
	var planes = camera.get_frustum()
	check(Traffic.in_view(planes, Vector3.FORWARD * 50., 2.), "Car in front")
	check(not Traffic.in_view(planes, Vector3.BACK * 50., 2.), "Cull behind viewer")
	check(not Traffic.in_view(planes, Vector3(200., 0., -30.), 4.), "Cull beyond side plane")
	check(Traffic.in_view(planes, Vector3.RIGHT * 2., 5.), "Keep bus intersecting near plane")
	var forest = Forest.new()
	forest.levels = [forest.build_tree(0), forest.build_tree(1), forest.build_tree(2)]
	var tris = []
	for mesh in forest.levels:
		tris.append(mesh.get_faces().size() / 3)
	check(tris[0] > tris[1] and tris[1] > tris[2] and tris[2] == 4, "Tree geometry levels")
	var grove = Node3D.new()
	root.add_child(grove)
	var one = forest.tree(Vector3(9, 7, -12), 13., RandomNumberGenerator.new())
	forest.add_group(grove, [one])
	for lod in grove.get_children():
		var batch = lod.multimesh
		check(batch.instance_count == 1, "One instance per mapped tree")
		if DisplayServer.get_name() != "headless":
			check(batch.get_instance_transform(0).is_equal_approx(one[0]), "Packed transform at each LOD")
			# Compare the packed upload with the renderer's per-item setter.
			# Compatibility stores the custom channels at reduced precision.
			var packed = batch.get_instance_custom_data(0)
			batch.set_instance_custom_data(0, one[1])
			check(packed.is_equal_approx(batch.get_instance_custom_data(0)), "Packed colour at each LOD")
	var grass = Grass.new()
	grass.sparse = grass.blades(12)
	var node = grass.acquire()
	grass.spare.append(node)
	check(grass.acquire() == node and grass.get_child_count() == 1, "Reuse grass tile")
	grass.free()
	var city = preload("res://city.gd").new()
	city.occluder_store = preload("res://tile_store.gd").new("occluders")
	var key = city.occluder_store.index.keys()[0]
	var block = bytes_to_var(preload("res://tile_store.gd").new("blocks").read(key))
	var walls = city.occluder_store.read(key).to_vector3_array()
	check(root.use_occlusion_culling and walls.size() > 0, "Occlusion enabled with walls")
	for p in walls:
		check(p in block[0][0][Mesh.ARRAY_VERTEX], "Occluder stays on a rendered facade")
	city.bridges.free()
	city.halos.free()
	city.districts.free()
	city.free()
	print("Tree triangles ", tris, ", rendering failures = ", failures)
	quit(int(failures > 0))
