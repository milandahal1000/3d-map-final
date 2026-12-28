extends SceneTree

const Kit = preload("res://valley_kit.gd")
var camera := Camera3D.new()
var failed := false


func _initialize():
	run.call_deferred()


func check(ok, message):
	if not ok:
		push_error(message)
		failed = true


func sample(target: Vector3, side: float):
	camera.look_at_from_position(target + Vector3(side, 0., 1.65), target)
	for i in 4:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func difference(a, b):
	# Stay inside the glass, clear of the jamb and handle.
	var center = a.get_size() / 2
	var extent = a.get_height() / 20
	var delta := 0.
	var count := 0
	for y in range(center.y-extent, center.y+extent):
		for x in range(center.x-extent, center.x+extent):
			delta += absf(a.get_pixel(x,y).r - b.get_pixel(x,y).r)
			count += 1
	return delta / count


func run():
	if DisplayServer.get_name() == "headless":
		push_error("Run the shop test on a graphical display")
		quit(1)
		return
	root.add_child(camera)
	var shader = ShaderMaterial.new()
	shader.shader = preload("res://fixture.gdshader")
	var batch = MultiMeshInstance3D.new()
	batch.material_override = shader
	root.add_child(batch)
	var instances = MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.instance_count = 1
	batch.multimesh = instances
	for i in 3:
		var name = ["Chiya", "Kirana", "Dhaka"][i]
		instances.mesh = Kit.mesh(name)
		var pose = Transform3D(Basis(Vector3.UP,.42*i).scaled_local(Vector3(.84+.15*i,1.,1.)), Vector3.ZERO)
		instances.set_instance_transform(0,pose)
		var panel = pose * Vector3(-1.04,1.47,.147)
		batch.set_instance_shader_parameter("store_kind",float(i+1))
		shader.set_shader_parameter("electricity",1.)
		var a = await sample(panel,-.40)
		var b = await sample(panel,.40)
		shader.set_shader_parameter("electricity",0.)
		var off = await sample(panel,.40)
		var turn = difference(a,b)
		var power = difference(b,off)
		check(turn > .023, name + " needs a moving view through the glass")
		check(power > .035, name + " needs to respond to load shedding")
		print(name, "  view change ", snappedf(turn,.001), "  light change ", snappedf(power,.001))
	batch.hide()
	# A shorter street-facing block uses the shared facade shader instead of the kit.
	var facade = ShaderMaterial.new()
	facade.shader = preload("res://facade.gdshader")
	facade.set_shader_parameter("masonry", preload("res://map/masonry.png"))
	facade.set_shader_parameter("shop_signs", preload("res://map/shop_signs.png"))
	facade.set_shader_parameter("core", Vector4(-1.,-1.,2.,2.))
	facade.set_shader_parameter("electricity",.6)
	var wall = SurfaceTool.new()
	wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	wall.set_normal(Vector3.BACK)
	wall.set_color(Color(.73,.66,.57,7./255.))
	wall.set_uv2(Vector2(2.,1.))
	for corner in [Vector2.ZERO,Vector2.UP,Vector2(1.,-1.),Vector2(1.,-1.),Vector2.RIGHT,Vector2.ZERO]:
		wall.set_uv(Vector2(corner.x,-corner.y))
		wall.add_vertex(Vector3(corner.x-.5,-corner.y-.345,0.)*3.)
	var shop = MeshInstance3D.new()
	shop.mesh = wall.commit()
	shop.material_override = facade
	root.add_child(shop)
	var turn = difference(await sample(Vector3.ZERO,-.47),await sample(Vector3.ZERO,.47))
	print("Facade view change ", snappedf(turn,.001))
	check(turn > .016, "An open shop bay should show depth")
	quit(int(failed))
