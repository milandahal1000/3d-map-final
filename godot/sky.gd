extends WorldEnvironment

var sun = DirectionalLight3D.new()
var clouds = ShaderMaterial.new()
var drops = GPUParticles3D.new()
var glow := []
var game
var quality := 1
var period := 0
var shift := 0.
var fog_color = Color.WHITE


func _ready():
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	clouds.shader = preload("res://valley_sky.gdshader")
	clouds.set_shader_parameter("cloud_layer",preload("res://map/valley_sky.png"))
	environment.sky.sky_material = clouds
	environment.sky.radiance_size = Sky.RADIANCE_SIZE_64
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.fog_enabled = true
	environment.fog_sky_affect = 0.
	sun.directional_shadow_max_distance = 58.
	sun.shadow_bias = .18
	sun.shadow_normal_bias = 1.35
	sun.shadow_blur = 1.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)
	var rain = ParticleProcessMaterial.new()
	rain.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(10,1,10)
	rain.direction = Vector3(.1,-1,0)
	rain.spread = 1.
	rain.initial_velocity_min = 16.
	rain.initial_velocity_max = 20.
	drops.process_material = rain
	drops.amount = 1150
	drops.lifetime = .85
	var streak = BoxMesh.new()
	streak.size = Vector3(.007,.19,.007)
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(.71,.81,.92,.38)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	streak.material = mat
	drops.draw_pass_1 = streak
	drops.visibility_aabb = AABB(Vector3(-14,-24,-14),Vector3(28,30,28))
	add_child(drops)
	for i in 5:
		var light = OmniLight3D.new()
		light.omni_range = 13.
		light.light_color = Color("ffd398")
		light.light_energy = 3.8
		light.hide()
		add_child(light)
		glow.append(light)


func apply():
	var rain = game.rain
	var day = [1.,.52,.074][period]
	var n = [0.,.41,1.][period]
	var sky = [Color("538bc2"),Color("343467"),Color("0d1731")][period]
	var haze = [Color("cee0e9"),Color("a7a2cf"),Color("484968")][period]
	fog_color = haze.lerp(Color("97a7b2"),rain*.55)
	clouds.set_shader_parameter("zenith",sky)
	clouds.set_shader_parameter("horizon",fog_color)
	clouds.set_shader_parameter("ground_haze",fog_color.darkened(.24))
	clouds.set_shader_parameter("ground",fog_color.darkened(.74))
	clouds.set_shader_parameter("day",day)
	clouds.set_shader_parameter("dusk",float(period==1))
	clouds.set_shader_parameter("rain",rain)
	sun.rotation = Vector3(-[.93,.23,.66][period],-.92,0.)
	clouds.set_shader_parameter("sun_direction",sun.basis.z)
	sun.light_energy = [1.08,.98,.18][period]*(1.-.7*rain)
	sun.light_color = [Color("fff2d9"),Color("ffb077"),Color("b6ceff")][period]
	sun.shadow_enabled = quality>0
	environment.fog_light_color = fog_color.lerp(Color("7065a3"),.38 if period==1 else 0.)
	environment.fog_light_energy = .38+.6*day
	environment.fog_density = [.007,.004,.0028][quality]+rain*.004
	environment.ambient_light_energy = [.69,.61,.33][period]
	environment.ambient_light_color = [Color("dae4ff"),Color("8f93c0"),Color("99acde")][period]
	game.tiles.material.set_shader_parameter("night",n)
	game.traffic.surface.set_shader_parameter("night",n)
	game.fleet.car_paint.set_shader_parameter("night",n)
	game.fleet.night = period>0 or rain>0.
	RenderingServer.global_shader_parameter_set("rainfall_strength",rain)
	drops.emitting = rain>0.
	game.tiles.material.set_shader_parameter("baked",.92 if quality==0 else .22)
	game.tiles.quality = quality
	game.tiles.radius = [2,2,3][quality]
	game.tiles.centers = Vector2i.MAX
	game.camera.far = [145.,247.,380.][quality]
	get_viewport().scaling_3d_scale = [.68,.92,1.][quality]
	shift = 0.


func track(dt):
	drops.position = game.camera.position+Vector3.UP*9.
	shift -= dt
	if shift>0.:
		return
	shift = .9
	var points = []
	if period and quality>0:
		for rows in game.tiles.street.values():
			for row in rows.get("lamps",[]):
				var p = Vector2(row[0],row[1])
				if p.distance_squared_to(game.here)<1800.:
					points.append(p)
		points.sort_custom(func(a,b):return a.distance_squared_to(game.here)<b.distance_squared_to(game.here))
	for i in glow.size():
		glow[i].visible = i<points.size()
		if glow[i].visible:
			glow[i].position = game.tiles.point(points[i])+Vector3.UP*5.2
