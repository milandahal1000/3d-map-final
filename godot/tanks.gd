extends RefCounted

# Radius and height in metres, from the moulded base to the screw lid.
const PROFILE = [
	[.51, 0.], [.56, .045],
	[.56, .18], [.59, .21], [.56, .24],
	[.56, .54], [.59, .57], [.56, .60],
	[.56, .90], [.59, .93], [.56, .96],
	[.56, 1.08], [.49, 1.18], [.24, 1.24], [.24, 1.32], [0., 1.32]
]
const PLASTIC = [Color("242729"), Color("343533"), Color("2a3338"), Color("303236")]


static func tank_mesh():
	var tool = SurfaceTool.new()
	var material = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = .58
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(material)
	tool.set_color(Color.WHITE)
	var previous = []
	for j in PROFILE.size():
		var ring = []
		for i in 12:
			var angle = i * TAU / 12.
			ring.append(Vector3(cos(angle) * PROFILE[j][0], PROFILE[j][1], sin(angle) * PROFILE[j][0]))
		if previous:
			tool.set_smooth_group(j)
			for i in 12:
				for p in [previous[i - 1], previous[i], ring[i]]:
					tool.add_vertex(p)
				if PROFILE[j][0] > 0.:
					for p in [previous[i - 1], ring[i], ring[i - 1]]:
						tool.add_vertex(p)
		previous = ring
	tool.generate_normals()
	tool.index()
	return tool.commit()


static func build(city, positions: PackedVector3Array):
	var cells = {}
	for p in positions:
		var key = Vector2i((Vector2(p.x, p.z) / 128.).floor())
		cells.get_or_add(key, []).append(p)
	var mesh = tank_mesh()
	for sites in cells.values():
		var tanks = MultiMesh.new()
		tanks.transform_format = MultiMesh.TRANSFORM_3D
		tanks.use_colors = true
		tanks.mesh = mesh
		tanks.instance_count = sites.size()
		for i in sites.size():
			var seed = hash(sites[i])
			var size = .88 + .02 * (seed % 11)
			tanks.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), sites[i]))
			tanks.set_instance_color(i, PLASTIC[seed % PLASTIC.size()])
		var node = MultiMeshInstance3D.new()
		node.multimesh = tanks
		node.visibility_range_end = 240.
		city.add_child(node)
