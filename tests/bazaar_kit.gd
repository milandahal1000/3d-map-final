extends SceneTree

# Orthographic contact sheet. Use a 3:2 window for two rows of three bays.
func _initialize():
	run.call_deferred()


func run():
	# A background window may process input without drawing. Submit each
	# frame explicitly and include presentation in the benchmark.
	RenderingServer.render_loop_enabled = false
	var rows = preload("res://bazaar/rows.gd").new()
	root.add_child(rows)
	rows.register_parts()
	rows.rng.seed = 23
	for i in 6:
		var frame = Transform3D(Basis(Vector3.UP,-.269),Vector3((i%3-1)*10.,0,11.4 if i>=3 else -11.4))
		rows.shopfront(frame,i,i)
		rows.storey(frame.translated_local(Vector3.UP*3.83),i,i)
		rows.put("roof_"+rows.ROOFS[[1,0,2,2,3,1][i]],frame,Vector3.UP*7.236)
	rows.finish()
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("18262f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ede2d9")
	env.ambient_light_energy = .85
	var camera = Camera3D.new()
	camera.environment = env
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 21.9
	camera.rotation.x = -.50
	camera.position = Vector3(.43,4.15,-2.)+camera.basis.z*42.
	root.add_child(camera)
	var sun = DirectionalLight3D.new()
	sun.rotation = Vector3(-.6,-.9,0)
	sun.light_color = Color("ffdbac")
	sun.light_energy = .88
	root.add_child(sun)
	for i in 6:
		await process_frame
		RenderingServer.force_draw(true)
	var path = ProjectSettings.globalize_path("res://../screenshots/bazaar/kit.png")
	var err = root.get_texture().get_image().save_png(path)
	print("Kit capture ", error_string(err))
	quit(int(err!=OK))
