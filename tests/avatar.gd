extends SceneTree

var failures := 0


func _initialize():
	run.call_deferred()


func check(ok, message):
	if not ok:
		push_error(message)
		failures += 1


func run():
	var avatar = preload("res://pedestrian.gd").new()
	root.add_child(avatar)
	var rig = avatar.rig
	check(rig is Skeleton3D and rig.get_bone_count() >= 13, "Articulated skeleton")
	var outfits = []
	var portraits = []
	for id in 4:
		rig.set_appearance(id)
		var triangles = 0
		var bounds = rig.get_node("Body").mesh.get_aabb()
		for part in ["Body", "Top", "Trousers", "Shoes"]:
			var node = rig.get_node(part)
			check(node.get_node(node.skeleton) == rig, part + " uses the player skeleton")
			check(node.skin and node.skin.get_bind_count() == rig.get_bone_count(), part + " skin bindings")
			var mesh = node.mesh
			bounds = bounds.merge(mesh.get_aabb())
			triangles += mesh.get_faces().size() / 3
			for surface in mesh.get_surface_count():
				var arrays = mesh.surface_get_arrays(surface)
				check(arrays[Mesh.ARRAY_BONES] and arrays[Mesh.ARRAY_WEIGHTS], part + " has skin weights")
		var height = bounds.size.y * rig.scale.y
		print("Seed %d   %.2f m   %d triangles" % [id, height, triangles])
		check(height > 1.55 and height < 1.90, "Adult height")
		check(triangles > 0 and triangles < 8000, "Triangle budget")
		var top = hash(rig.get_node("Top").mesh.surface_get_arrays(0))
		var face = hash(rig.get_node("Body").mesh.surface_get_arrays(0))
		check(top not in outfits and face not in portraits, "Distinct outfit and appearance")
		outfits.append(top)
		portraits.append(face)

	var body = rig.get_node("Body").mesh
	rig.dress(0)
	check(body == rig.get_node("Body").mesh, "Changing clothes preserves the body")
	check(hash(rig.get_node("Top").mesh.surface_get_arrays(0)) == outfits[0], "Swapped to first outfit")
	rig.set_appearance(0)
	check(hash(rig.get_node("Body").mesh.surface_get_arrays(0)) == portraits[0], "Repeatable seed")
	check_motion(avatar)
	print("Avatar test failures: ", failures)
	quit(int(failures > 0))


func check_motion(avatar):
	var dt = 1. / 60.
	var states = avatar.State
	avatar.reset()
	for i in 6:
		avatar.animate(dt, 0., false, -1.)
	check(avatar.state == states.FALL, "Walk-off goes straight to fall")
	avatar.animate(dt, 0., true, 0.)
	check(avatar.state == states.IDLE, "Small step down skips landing")
	for i in 12:
		avatar.animate(dt, 2., true, 0.)
	check(avatar.state == states.WALK and avatar.run == 0., "Walk at 2 m/s")
	for i in 12:
		avatar.animate(dt, 3.5, true, 0.)
	check(is_equal_approx(avatar.run, .5), "Blend strides at intermediate speed")
	for i in 12:
		avatar.animate(dt, 5., true, 0.)
	check(avatar.state == states.RUN and avatar.run == 1., "Run at 5 m/s")
	avatar.animate(dt, 0., true, 0.)
	check(avatar.run > .8 and avatar.motion > .8, "Do not snap to idle")
	for i in 10:
		avatar.animate(dt, 0., true, 0.)
	check(avatar.motion == 0. and avatar.run == 0., "Return to idle within 0.2 s")
