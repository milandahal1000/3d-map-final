extends Node3D

var flame = StandardMaterial3D.new()


func setup(city):
	var brass = StandardMaterial3D.new()
	brass.albedo_color = Color("dfa548")
	brass.metallic = .56
	brass.roughness = .38
	flame.albedo_color = Color("ffc450")
	flame.emission_enabled = true
	flame.emission = Color("ffb448")
	# Two shared meshes per offering, with the flame bases at the height of the brass rim.
	var bowls = row(
		brass, [[.055, .021, .03], [.016, .017, .04], [.032, .074, .06], [.074, .074, .012]]
	)
	var flames = row(flame, [[.013, .024, .015], [.024, .018, .03], [.018, 0., .047]])
	var north = city.models.kal_bhairav[0].transform.rotated_local(Vector3.UP, PI)
	var asan = city.Markets.ASAN_SHRINES[0]
	var ledges = [
		north.translated_local(Vector3(0, .66, .96)),
		# Both dates retain these lower steps, below the damaged upper tiers.
		city.models.trailokya[0].transform.translated_local(Vector3(0, 3.31 / 5., 6.02)),
		city.models.maju_dega[0].transform.translated_local(Vector3(0, 7.44 / 9., 12.)),
		# West step between the two brass posts at the Asan shrine in markets.gd.
		Transform3D(
			Basis(Vector3.UP, -PI / 2.).scaled(Vector3.ONE * .8),
			Vector3(asan[0] - 1.56, city.height_at(asan[0], asan[1]) + city.Markets.PLINTH, asan[1])
		),
	]
	for bay in [73, 77]:
		var wheel = city.models.boudha[0].transform.rotated_local(Vector3.UP, bay * TAU / 150.)
		ledges.append(wheel.translated_local(Vector3(0, 1.877, 48.5)))
	for ledge in ledges:
		var light = OmniLight3D.new()
		light.light_color = Color("ff9b3a")
		light.omni_range = 4.5
		light.distance_fade_enabled = true
		light.distance_fade_begin = 85.
		light.distance_fade_length = 20.
		light.position = ledge * Vector3(0, .54, .38)
		add_child(light)
		for mesh in [bowls, flames]:
			var group = MeshInstance3D.new()
			group.mesh = mesh
			group.transform = ledge
			if mesh == flames:
				group.translate_object_local(Vector3.UP * bowls.get_aabb().end.y)
			group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			group.visibility_range_end = 105.
			add_child(group)


func row(material, profile):
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(material)
	var level = 0.
	for part in profile:
		var shape = CylinderMesh.new()
		shape.radial_segments = 10
		shape.rings = 0
		shape.bottom_radius = part[0]
		shape.top_radius = part[1]
		shape.height = part[2]
		for i in range(-4, 5):
			var height = 1. + .2 * sin(i * 4.) if material == flame else 1.
			var offset = Vector3(i * .17, (level + shape.height * .5) * height, 0)
			var scale_y = Basis.IDENTITY.scaled(Vector3(1, height, 1))
			tool.append_from(shape, 0, Transform3D(scale_y, offset))
		level += shape.height
	return tool.commit()


func set_brightness(amount: float):
	visible = amount > 0.
	flame.emission_energy_multiplier = amount * 2.
	for node in get_children():
		if node is OmniLight3D:
			node.light_energy = amount * 4.
