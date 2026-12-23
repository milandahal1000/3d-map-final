extends Node3D

# Two approaches alternate, each followed by amber and a short all-red interval.
const GREEN := 11.
const AMBER := 2.5
const HALF := 15.
const DARK := Color("242b30")
const GOLD := Color("f3b349")
var stops := {}
var clock := 0.
var finish := ShaderMaterial.new()


func setup(city, lanes: PackedVector4Array):
	finish.shader = preload("res://signals.gdshader")
	finish.set_shader_parameter("timing", Vector3(GREEN, GREEN + AMBER, HALF))
	var model = signal_mesh()
	for junction in JSON.parse_string(FileAccess.get_file_as_string("res://map/junctions.json")):
		var center = Vector2(junction.center[0], junction.center[1])
		var stagger = fposmod(center.x + center.y, HALF * 2.)
		for arm in junction.arms:
			var offset = stagger + HALF * arm.phase
			var point = Vector2(arm.point[0], arm.point[1])
			var dir = Vector2(arm.direction[0], arm.direction[1]).normalized()
			var pole = point + dir.orthogonal() * (arm.width * .5 + .3)
			var signal_head = MeshInstance3D.new()
			signal_head.mesh = model
			signal_head.material_override = finish
			signal_head.set_instance_shader_parameter("offset", offset)
			signal_head.visibility_range_end = 270.
			signal_head.position = Vector3(pole.x, city.height_at(pole.x, pole.y), pole.y)
			signal_head.rotation.y = atan2(-dir.x, -dir.y)
			add_child(signal_head)
			for hit in arm.lanes:
				var lane = int(hit[0])
				var start = lanes[lane]
				var end = lanes[int(start.w)]
				var length = Vector2(end.x - start.x, end.y - start.y).length()
				stops[lane] = Vector2(length - hit[1], offset)


func advance(delta: float):
	clock = fposmod(clock + delta, HALF * 2.)
	finish.set_shader_parameter("clock", clock)


func must_stop(offset: float, gap: float, speed: float) -> bool:
	var phase = fposmod(clock + offset, HALF * 2.)
	# Clear the junction if the front bumper has passed the bar or braking on amber is too late.
	return gap >= 0. and phase >= GREEN and (phase >= GREEN + AMBER or gap >= speed * speed / 12.)


func part(surface, mesh: PrimitiveMesh, origin: Vector3, color: Color, lamp := 0.):
	var data = mesh.get_mesh_arrays()
	for i in data[Mesh.ARRAY_INDEX]:
		var v = data[Mesh.ARRAY_VERTEX][i]
		var n = data[Mesh.ARRAY_NORMAL][i]
		if lamp:
			v = v.rotated(Vector3.RIGHT, PI / 2.)
			n = n.rotated(Vector3.RIGHT, PI / 2.)
		surface.set_normal(n)
		surface.set_color(color)
		surface.set_uv(Vector2(lamp, 0.))
		surface.add_vertex(origin + v)


func signal_mesh():
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var post = CylinderMesh.new()
	post.radial_segments = 12
	post.top_radius = .067
	post.bottom_radius = .085
	post.height = 2.8
	part(surface, post, Vector3.UP * 1.4, DARK)
	post.top_radius = .09
	post.bottom_radius = .09
	post.height = .24
	for i in 5:
		part(surface, post, Vector3.UP * (.33 + i * .47), GOLD)
	var box = BoxMesh.new()
	box.size = Vector3(.4, .24, .4)
	part(surface, box, Vector3.UP * .12, Color("afa79a"))
	box.size = Vector3(.57, 1.5, .36)
	part(surface, box, Vector3.UP * 3.34, DARK)
	box.size = Vector3(.50, .05, .25)
	post.top_radius = .18
	post.bottom_radius = .18
	post.height = .045
	post.radial_segments = 20
	var bulbs = [Color("ff1b0d"), Color("ffaf06"), Color("14ff56")]
	for i in 3:
		var y = 3.8 - i * .46
		part(surface, box, Vector3(0, y + .212, .265), DARK)
		part(surface, post, Vector3(0, y, .19), bulbs[i], i + 1.)
	return surface.commit()
