extends SceneTree

# Compare an unlit wall/floor junction with an open stretch of the same floor.
func _initialize():
	run.call_deferred()


func patch(image: Image, center: Vector2i, half_width: int) -> float:
	var light := 0.
	for x in range(center.x - half_width, center.x + half_width):
		light += image.get_pixel(x, center.y).get_luminance()
	return light / (2 * half_width)


func run():
	if DisplayServer.get_name() == "headless":
		push_error("Contact shading needs a graphical display")
		quit(1)
		return
	var cam = Camera3D.new()
	root.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.5, 4), Vector3(0, .2, 0))
	for floor_mesh in [true, false]:
		var node = MeshInstance3D.new()
		node.mesh = BoxMesh.new()
		node.mesh.size = Vector3(12, .2, 12) if floor_mesh else Vector3(2., 2., .2)
		node.position = Vector3(0, -.1, 0) if floor_mesh else Vector3(0, 1., -.1)
		node.material_override = StandardMaterial3D.new()
		node.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		root.add_child(node)
	var pass_node = MeshInstance3D.new()
	pass_node.mesh = QuadMesh.new()
	pass_node.mesh.size = Vector2(2., 2.)
	var material = ShaderMaterial.new()
	material.shader = preload("res://contact_shade.gdshader")
	pass_node.material_override = material
	root.add_child(pass_node)
	var scale = Vector2(root.size) / root.get_visible_rect().size
	var corner = Vector2i(scale * cam.unproject_position(Vector3(0, 0, .05)))
	var floor_point = Vector2i(scale * cam.unproject_position(Vector3(0, 0, 1.5)))
	var width = root.size.x / 20
	var diff := Vector2.ZERO
	for enabled in [false, true]:
		pass_node.visible = enabled
		for i in 3:
			await RenderingServer.frame_post_draw
		var frame = root.get_texture().get_image()
		var values = Vector2(patch(frame, corner, width), patch(frame, floor_point, width))
		diff += values * (-1. if enabled else 1.)
	print("Occlusion at wall and on open floor ", diff)
	if diff.x < .035 or absf(diff.y) > .01:
		push_error("Expected a darker wall junction and unchanged open floor")
		quit(1)
		return
	quit()
