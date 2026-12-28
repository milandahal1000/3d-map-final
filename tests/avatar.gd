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
	rig.helmet(false)
	check(not rig.has_node("Helmet"), "Walkers skip helmet geometry")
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
		rig.helmet(true)
		var helmet = rig.get_node("Helmet")
		var shell = helmet.mesh.surface_get_arrays(0)
		check(helmet.visible and helmet.skin == rig.binding, "Helmet uses the rider skeleton")
		for i in shell[Mesh.ARRAY_VERTEX].size():
			check(shell[Mesh.ARRAY_BONES][4 * i] == rig.head, "Helmet follows head")
		var body_data = rig.get_node("Body").mesh.surface_get_arrays(0)
		for i in body_data[Mesh.ARRAY_VERTEX].size():
			if body_data[Mesh.ARRAY_BONES][4 * i] == rig.head:
				check(helmet.mesh.get_aabb().has_point(body_data[Mesh.ARRAY_VERTEX][i]), "Helmet fits hair and face")
		rig.helmet(false)
		check(not helmet.visible, "Dismount hides helmet")

	var body = rig.get_node("Body").mesh
	rig.dress(0)
	check(body == rig.get_node("Body").mesh, "Changing clothes preserves the body")
	check(hash(rig.get_node("Top").mesh.surface_get_arrays(0)) == outfits[0], "Swapped to first outfit")
	rig.set_appearance(0)
	check(hash(rig.get_node("Body").mesh.surface_get_arrays(0)) == portraits[0], "Repeatable seed")
	var looks = {}
	var library = preload("res://models/crowd.res")
	check(library.get_item_list().size() == 4 * rig.PALETTES.size(), "One baked look for every outfit")
	for id in 4 * rig.PALETTES.size():
		rig.set_appearance(id)
		var outfit = hash(rig.get_node("Top").mesh.surface_get_arrays(0))
		check(not looks.has(outfit), "Every active clothing combination is unique")
		looks[outfit] = true
		check_baked(rig, library.get_item_mesh(id), id)
		check(rig.get_node("Body").mesh.get_aabb().size.is_finite(), "Headwear geometry")
	print(looks.size(), " distinct crowd outfits")
	rig.set_appearance(0)
	avatar.blink_in = 0.
	avatar.update_blink(.07)
	check(rig.get_bone_pose_scale(rig.eyes).y < .1, "Eyelids close")
	avatar.update_blink(.12)
	check(rig.get_bone_pose_scale(rig.eyes) == Vector3.ONE and avatar.blink_in > 2., "Eyes reopen")
	check_stride()
	check_motion(avatar)
	check_rider(avatar)
	print("Avatar test failures: ", failures)
	quit(int(failures > 0))


func check_baked(rig, mesh, id):
	check(mesh and mesh.get_surface_count() == 2, "Crowd materials %d" % id)
	if not mesh or mesh.get_surface_count() != 2:
		return
	var groups = [["Body", "Shoes"], ["Trousers", "Top"]]
	for surface in 2:
		var data = mesh.surface_get_arrays(surface)
		var offset = 0
		var indices = 0
		for part in groups[surface]:
			var source = rig.get_node(part).mesh.surface_get_arrays(0)
			var size = source[Mesh.ARRAY_VERTEX].size()
			var channels = [Mesh.ARRAY_VERTEX, Mesh.ARRAY_COLOR, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]
			if surface == 1:
				channels.append_array([Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2])
			for channel in channels:
				var stride = 4 if channel in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS] else 1
				var section = data[channel].slice(offset * stride, (offset + size) * stride)
				check(section == source[channel], "Baked %d %s channel %d" % [id, part, channel])
			# Repacking unit normals in the library introduces small rounding errors.
			var normals = source[Mesh.ARRAY_NORMAL]
			for i in size:
				if normals[i].dot(data[Mesh.ARRAY_NORMAL][offset+i]) < .9999:
					check(false, "Baked %d %s changed a surface normal" % [id, part])
					break
			indices += source[Mesh.ARRAY_INDEX].size()
			offset += size
		check(data[Mesh.ARRAY_INDEX].size() == indices, "Full-detail triangle count %d" % id)
		if surface == 1:
			check(data[Mesh.ARRAY_TEX_UV] and data[Mesh.ARRAY_TEX_UV2], "Cloth coordinates %d" % id)


func check_stride():
	var library = preload("res://models/crowd.res")
	var cycles := []
	for id in [0, 7, 17, 29]:
		var actor = preload("res://pedestrian.gd").new()
		actor.appearance = id
		actor.outfit = library.get_item_mesh(id)
		actor.scale = Vector3.ONE * (.9 + id * .005)
		root.add_child(actor)
		var rig = actor.rig
		actor.glance(Vector3(-1., 0., -1.), .4)
		check(actor.gaze > .4 and actor.gaze < .75, "Head turns towards a passer-by")
		actor.glance(Vector3.BACK, 1.)
		check(absf(actor.gaze) < .01, "Head returns forward after passing")
		actor.motion = 1.
		var dt = 1. / 60.
		var speed = 1.32
		var last_z = 0.
		var slide = 0.
		var height_error = 0.
		for frame in 180:
			actor.animate(dt, speed, true, 0.)
			var foot = rig.get_bone_global_pose(rig.legs[0][2])
			var t = fposmod(actor.phase + .26, 1.)
			if t < .52:
				var heel = foot * Vector3(0., -9., 7.)
				var toe = foot * Vector3(0., -9., -19.)
				height_error = maxf(height_error, absf(minf(heel.y, toe.y)))
				if frame and t > .12 and t < .39:
					slide = maxf(slide, absf((foot.origin.z - last_z) * actor.scale.z - speed * dt * 100.))
			last_z = foot.origin.z
		print("Gait ", id, "  stance error ", height_error, " cm  slide ", slide, " cm/frame")
		check(height_error < .05 and slide < .01, "Stance follows the pavement for %d" % id)
		cycles.append(actor.phase)
		actor.free()
	check(absf(cycles[0] - cycles[1]) > .03, "Different walkers have individual cadence")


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


func check_rider(avatar):
	var rig = avatar.rig
	for speed in [0., 1., 5., 12., -3.]:
		avatar.ride(1. / 60., speed)
		check(avatar.state == avatar.State.RIDE, "Motorbike pose")
		for i in 2:
			var side = i * 2 - 1
			var palm = rig.get_bone_global_pose(rig.arms[i][1]) * (Vector3.DOWN * 32.)
			check(palm.distance_to(Vector3(side * 31.8, 105.6, -39.1)) < .1, "Hand on grip")
			var knee = rig.get_bone_global_pose(rig.legs[i][1]).origin
			check(knee.x * side > 20., "Knee clears bike frame")
			var boot = rig.get_bone_global_pose(rig.legs[i][2])
			var sole = boot * Vector3(0, -9, -5)
			if i == 1 or absf(speed) >= 2.:
				check(sole.distance_to(Vector3(side * 22.5, 29.8, 5.8)) < .1, "Boot on foot peg")
			elif speed == 0.:
				check(absf(sole.y) < .1, "Left foot touches ground at rest")
	avatar.reset()
	check(avatar.state == avatar.State.IDLE, "Dismount returns to standing")
