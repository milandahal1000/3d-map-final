extends SceneTree

func _initialize():
	validate.call_deferred()


func validate():
	var street = preload("res://bazaar/street.tscn").instantiate()
	root.add_child(street)
	street.set_process(false)
	var rows = street.rows
	for prefix in ["shop_", "upper_", "roof_", "window_"]:
		var count = 0
		for key in rows.meshes:
			if key.begins_with(prefix):
				count += 1
				assert(rows.batches.has(key), "Unused part "+key)
				var mesh = rows.meshes[key]
				assert(mesh.get_surface_count()==1 and mesh.get_aabb().has_volume())
		print(prefix, " count ", count)
		assert(count=={"shop_":6,"upper_":6,"roof_":4,"window_":4}[prefix])
	for side in [-1,1]:
		var end = 0.
		for bay in rows.bays:
			if bay[3]==side:
				assert(is_equal_approx(bay[0],end))
				end = bay[1]
		assert(is_equal_approx(end,100.))
	for i in 401:
		var s = i*.25
		street.track(s)
		var x = street.bike.position.x
		assert(x-rows.wall_at(-1,s)>2.6 and rows.wall_at(1,s)-x>2.6)
		assert(street.camera.position.is_finite())
	assert(rows.bays.size()==40)
	for n in rows.HEIGHTS:
		assert(n>=2 and n<=5)
	for i in 61:
		street.clock = i*.1
		street.pedestrians(.1)
		for ped in street.walkers:
			for parked in street.footprints:
				assert(ped.position.distance_to(parked.position)>1.17)
	street.automated = false
	for code in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_C,KEY_R]:
		var event = InputEventKey.new()
		event.keycode = code
		event.pressed = true
		street._unhandled_input(event)
		street._process(.1)
		if code==KEY_C:
			assert(street.riding and street.bike.visible)
		elif code==KEY_R:
			assert(street.touring and street.distance_m>0.)
		else:
			assert(street.fixed_view and street.bike.visible==(code==KEY_1))
	print("OK, both rows span 100 m, 401 centreline samples clear and all camera shortcuts work")
	quit()
