extends RefCounted

# Import once. Never instance the whole Blender library at a play location.
static var meshes := {}


static func mesh(id: String) -> Mesh:
	if meshes.is_empty():
		var scene = preload("res://models/valley_kit.glb").instantiate()
		for piece in scene.find_children("*", "MeshInstance3D", true, false):
			meshes[String(piece.name)] = piece.mesh
		scene.free()
	return meshes[id]


static func place(parent, id: String, at := Vector3.ZERO):
	var item = MeshInstance3D.new()
	item.mesh = mesh(id)
	item.position = at
	parent.add_child(item)
	return item
