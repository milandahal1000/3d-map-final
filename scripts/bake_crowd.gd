extends SceneTree

# Preserve the editable player model. A crowd member only needs one skinned
# instance with two materials, including cheaper index buffers for distant poses.
const Model = preload("res://pedestrian_model.gd")
const OUT = "res://models/crowd.res"


func _initialize():
	var rig = Model.new()
	var library = MeshLibrary.new()
	var triangles = 0
	var lod_count = 0
	var identity := []
	for i in rig.get_bone_count():
		# The vertex positions already use skeleton space in the rest pose.
		identity.append(Transform3D.IDENTITY)
	for id in Model.PALETTES.size() * 4:
		rig.set_appearance(id)
		var mesh = ImporterMesh.new()
		for group in [["Body", "Shoes"], ["Trousers", "Top"]]:
			var joined = SurfaceTool.new()
			joined.begin(Mesh.PRIMITIVE_TRIANGLES)
			for part in group:
				joined.append_from(rig.get_node(part).mesh, 0, Transform3D.IDENTITY)
			var arrays = joined.commit_to_arrays()
			assert(arrays[Mesh.ARRAY_WEIGHTS].size() == arrays[Mesh.ARRAY_VERTEX].size() * 4)
			triangles += arrays[Mesh.ARRAY_INDEX].size() / 3
			mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.generate_lods(60., 25., identity)
		for surface in 2:
			lod_count += mesh.get_surface_lod_count(surface)
		library.create_item(id)
		library.set_item_mesh(id, mesh.get_mesh())
	rig.free()
	if lod_count == 0 or ResourceSaver.save(library, OUT, ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("Could not bake the crowd library")
		quit(1)
		return
	print("Crowd bake: ", library.get_item_list().size(), " looks, ", triangles,
		" full-detail triangles, ", lod_count, " additional LOD buffers")
	quit()
