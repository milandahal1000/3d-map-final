extends RefCounted

# Assemble fittings into one indexed, vertex-coloured surface per rigid part.
var builder = SurfaceTool.new()
static var primitives := {}
static var paint: StandardMaterial3D

func _init():
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)


func piece(id: String, at: Vector3, size: Vector3, tone: String, turn := Basis.IDENTITY):
	if not primitives.has(id):
		var source
		match id:
			"bar":
				source = CylinderMesh.new()
				source.radial_segments = 12
				source.rings = 0
				source.height = 1.
			"ring":
				source = TorusMesh.new()
				source.inner_radius = .378
				source.outer_radius = .5
				source.rings = 24
				source.ring_segments = 7
			"ball":
				source = SphereMesh.new()
				source.radial_segments = 12
				source.rings = 6
			_:
				source = BoxMesh.new()
		primitives[id] = source.get_mesh_arrays()
	var data = primitives[id]
	builder.set_color(Color(tone))
	for j in data[Mesh.ARRAY_INDEX]:
		builder.set_normal((turn*(data[Mesh.ARRAY_NORMAL][j]/size)).normalized())
		builder.add_vertex(at+turn*(data[Mesh.ARRAY_VERTEX][j]*size))


func rod(a: Vector3,b: Vector3,w: float,color: String):
	piece("bar",(a+b)*.5,Vector3(w,a.distance_to(b),w),color,Basis(Quaternion(Vector3.UP,(b-a).normalized())))


func box(at: Vector3,size: Vector3,tone: String,turn := Basis.IDENTITY):
	piece("box",at,size,tone,turn)


func finish(parent):
	if not paint:
		paint = StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.roughness = .54
	builder.index()
	builder.set_material(paint)
	var node = MeshInstance3D.new()
	node.mesh = builder.commit()
	parent.add_child(node)
	return node
