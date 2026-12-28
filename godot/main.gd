extends Node3D

const City = preload("res://city.gd")
const Geo = preload("res://view_coordinates.gd")
var city = City.new()
var water = preload("res://water.gd").new()
var nature_time := 0.
var street_time := 0.
var camera = Camera3D.new()
var sun = DirectionalLight3D.new()
var solar_disc = DirectionalLight3D.new()
var shafts: MeshInstance3D
var contact_shade: MeshInstance3D
var night_fill = DirectionalLight3D.new()
var env = Environment.new()

const Hud = preload("res://hud.gd")
const SPAWNS = {
	"kasthamandap": [-51, -12, 7],
	"maju_dega": [-36, -19, 10],
	"trailokya": [-2, -20, 7],
	"narayan": [-9, -79, 6.5],
	"jagannath": [50, -92, 5],
	"kal_bhairav": [59, -110, 2.5],
	"taleju": [110, -135, 16],
	"hanuman_dhoka": [42, -111, 5],
	"basantapur_tower": [96, 33, 13],
	"gaddi_baithak": [25, 29, 6],
	"kumari_ghar": [-5, -9, 5],
	"dharahara": [472, 341, 26],
	"sundhara": [578, 357.8, -2.8],
	"rani_pokhari": [848, -427.68, 4.2],
	"ratna_park": [859.34, -285.15, 1.6],
	"tundikhel": [895, 317, 18],
	"indra_chowk": [299.6, -232.5, 3.7],
	"asan": [561.25, -392.1, 4.7],
	"thamel": [490.29, -1154.43, 2.8]
}
var stops = SPAWNS.duplicate()
var bhaktapur_walks := []
var lalitpur_walks := []
var district_landing := Vector2.INF
var walker = preload("res://walker.gd").new()
var animals = preload("res://animals.gd").new()
var people_audio = preload("res://people_audio.gd").new()
var engines = preload("res://engines.gd").new()
var free_cursor := false
var hud = Hud.new()
var photo = preload("res://photo.gd").new()
var smoothing = ColorRect.new()
var sites = {}
var selected = "kasthamandap"
var mode = "fly"
var previous_period := City.Period.BEFORE
var speed = 12.0
var radius = 50.0
var orbit_angle = 0.0
var elevation = 0.46
var dragging = false
var pressed_at = Vector2.ZERO
var tour_time = 0.0
var tour_start = Vector3.ZERO
var tour_focus = Vector3.ZERO
var hour = 8.5
var rain := 0.
var rain_time := 0.
var rainfall = MultiMeshInstance3D.new()
var load_shedding := false
var butter_lamps = preload("res://butter_lamps.gd").new()
const FrameBudget = preload("res://frame_budget.gd")
var budget = FrameBudget.new()
const PRESETS = [
	{"scale": 0, "aa": 0, "shadows": 0, "detail": 0},
	{"scale": FrameBudget.AUTO, "aa": 1, "shadows": 1, "detail": 1},
	{"scale": 3, "aa": 3, "shadows": 2, "detail": 2},
	{"scale": 3, "aa": 3, "shadows": 3, "detail": 3},
]
var options: Dictionary
var nepali = false
var start_site := ""
var start_preset := 1
var start_modern := false


func _ready():
	city.detail = start_preset
	add_child(city)
	# Allow the offline capture script to build the first reflection map.
	if ResourceLoader.exists("res://map/street_probe.png"):
		var probe = load("res://map/street_probe.png")
		for surface in [city.ground, city.facade, city.traffic.surface, walker.avatar.rig.helmet_material()]:
			surface.set_shader_parameter("street_probe", probe)
			surface.set_shader_parameter("probe_enabled", true)
	add_child(camera)
	add_child(water)
	water.setup(city)
	# The sky disc needs a bright radiance even when direct light is weak at sunrise.
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(sun)
	solar_disc.sky_mode = DirectionalLight3D.SKY_MODE_SKY_ONLY
	solar_disc.light_angular_distance = .53
	add_child(solar_disc)
	shafts = camera_effect(preload("res://sunbeams.gdshader"), 126)
	# A depth-only pass for the Compatibility renderer, before transparent lights and rain.
	contact_shade = camera_effect(preload("res://contact_shade.gdshader"), -2)
	# Soft directional fill keeps stairs and roof profiles visible during an outage.
	night_fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	night_fill.rotation_degrees = Vector3(-48., -36., 0.)
	night_fill.light_color = Color("a7c4ff")
	add_child(night_fill)
	var world = WorldEnvironment.new()
	world.environment = env
	add_child(world)
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky = ShaderMaterial.new()
	sky.shader = preload("res://valley_sky.gdshader")
	sky.set_shader_parameter("cloud_layer", preload("res://map/valley_sky.png"))
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 4.
	# Cool shadows and a gentler shoulder for the late-afternoon sun.
	# Use the environment's existing colour pass at every graphics preset.
	var grade = GradientTexture1D.new()
	grade.gradient = Gradient.new()
	grade.gradient.offsets = PackedFloat32Array([0., .13, .36, .62, .85, 1.])
	grade.gradient.colors = PackedColorArray([Color("03050b"), Color("1a1e25"),
			Color("555b60"), Color("a09f9b"), Color("e1dad0"), Color("fffaf4")])
	grade.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	env.adjustment_color_correction = grade
	env.ssao_radius = 1.25
	env.ssao_intensity = 2.3
	env.fog_height = 42.
	env.fog_enabled = true
	env.fog_sky_affect = .12
	# The vertex shader places the drops around the camera across the entire map.
	rainfall.layers = City.HIDE_FROM_MIRROR
	rainfall.multimesh = MultiMesh.new()
	rainfall.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	rainfall.multimesh.mesh = QuadMesh.new()
	rainfall.multimesh.instance_count = 16384
	rainfall.material_override = ShaderMaterial.new()
	rainfall.material_override.shader = preload("res://rain.gdshader")
	# Draw nearby drops after the photo lens samples the opaque scene.
	rainfall.material_override.render_priority = 127
	rainfall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rainfall.extra_cull_margin = 16384.
	city.add_child(rainfall)
	city.add_child(butter_lamps)
	butter_lamps.setup(city)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_bias = .035
	sun.directional_shadow_blend_splits = true
	camera.fov = 54.
	camera.far = 32000.
	camera.position = Vector3(-9, 29, 46)
	camera.look_at(Vector3(-51, 8, -31))
	for item in JSON.parse_string(FileAccess.get_file_as_string("res://map/landmarks.json")):
		sites[item.id] = item
	for path in ["res://map/walks.json", "res://map/districts.json", "res://map/bhaktapur_walks.json", "res://map/lalitpur_walks.json"]:
		for item in JSON.parse_string(FileAccess.get_file_as_string(path)):
			sites[item.id] = item
			if path == "res://map/bhaktapur_walks.json":
				bhaktapur_walks.append(item.id)
			if path == "res://map/lalitpur_walks.json":
				lalitpur_walks.append(item.id)
			if "spawn" in item:
				stops[item.id] = item.spawn
			var x = item.target[0]
			var z = item.target[1]
			city.pins[item.id] = Vector3(x, city.height_at(x, z), z)
	stops.merge(city.entries)
	if start_site in stops:
		selected = start_site
		var point = stops[selected]
		camera.position = Vector3(point[0], 0., point[1])
	city.stream(camera.position)
	get_window().focus_exited.connect(sync_mouse.bind(false))
	get_window().focus_entered.connect(sync_mouse)
	add_child(walker)
	city.add_child(animals)
	add_child(engines)
	add_child(people_audio)
	people_audio.setup(city.crowd, walker.avatar)
	# Smooth the scene before drawing text, map markers and controls.
	smoothing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	smoothing.material = ShaderMaterial.new()
	smoothing.material.shader = preload("res://smooth.gdshader")
	add_child(smoothing)
	smoothing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(hud)
	add_child(photo)
	hud.setup(self)
	light()
	graphics(start_preset)
	if start_modern:
		set_period(City.Period.MODERN)
	if start_site in stops:
		switch_mode("walk")
	print(
		"Indexed ", city.count, " buildings and ", city.models.size(), " landmarks in ", Time.get_ticks_msec(), " ms"
	)
	if "--capture" in OS.get_cmdline_user_args():
		capture()


# Render focus, sunbeams and nearby rain in that order, before the interface.
func camera_effect(shader: Shader, priority: int) -> MeshInstance3D:
	var effect = MeshInstance3D.new()
	effect.layers = City.HIDE_FROM_MIRROR
	effect.mesh = QuadMesh.new()
	effect.mesh.size = Vector2(2., 2.)
	effect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effect.extra_cull_margin = 16384.
	var material = ShaderMaterial.new()
	material.shader = shader
	material.render_priority = priority
	effect.material_override = material
	camera.add_child(effect)
	effect.hide()
	return effect


func light():
	# NOAA solar equations at noon on 1 April 2015, 85.3066° E, UTC+05:45.
	# Keep the same lighting when comparing dates. Local solar noon is about 12:08.
	var ha = deg_to_rad((hour - 12. - 8.153 / 60.) * 15.)
	var lat = deg_to_rad(27.7039)
	var dec = deg_to_rad(4.2423)
	var dir = Vector3(
		-sin(ha) * cos(dec),
		sin(lat) * sin(dec) + cos(lat) * cos(dec) * cos(ha),
		sin(lat) * cos(dec) * cos(ha) - cos(lat) * sin(dec)
	)
	# Rotate true north to the local UTM grid.
	var grid_angle = Geo.heading(0., 0., Vector3.FORWARD)
	sun.look_at(-dir.rotated(Vector3.UP, deg_to_rad(grid_angle)), Vector3.UP)
	var high = maxf(dir.y, 0.)
	var day = smoothstep(-.18, .09, dir.y)
	var dusk = smoothstep(-.16, .01, dir.y) * (1. - smoothstep(.01, .32, high))
	var night = 1. - smoothstep(-.11, .04, dir.y)
	sun.visible = dir.y > 0.
	sun.light_energy = (.16 + .65 * sqrt(high)) * smoothstep(0., .05, high) * lerpf(1., .36, rain)
	sun.light_color = Color("ffad6d").lerp(Color("fff5d9"), high)
	night_fill.visible = night > 0.
	night_fill.light_energy = night * lerpf(.19, .105, rain)
	env.ambient_light_color = Color("708bb8").lerp(Color("ebf1ff"), day)
	env.ambient_light_sky_contribution = lerpf(.36, .72, day)
	env.ambient_light_energy = lerpf(.41, .435 + high * .15, day)
	env.tonemap_exposure = lerpf(1.33, 1.04, day)
	env.adjustment_enabled = true
	env.adjustment_contrast = lerpf(1.045, 1.09, dusk)
	env.adjustment_saturation = lerpf(1.065, .88, rain)
	env.adjustment_brightness = lerpf(1., 1.065, dusk)
	sun.light_color = sun.light_color.lerp(Color("ffab61"), dusk * .64)
	sun.light_energy *= 1. + .27 * dusk
	env.glow_intensity = lerpf(.78, .33, day)
	env.glow_hdr_threshold = lerpf(.48, .95, day)
	env.glow_bloom = lerpf(.056, .013, day)
	env.fog_height_density = lerpf(.00065, .0019, rain)
	sun.shadow_blur = lerpf(1.55, 2.5, rain)
	# Keep successive ridges readable on clear days. Rain still obscures
	# the horizon and the lower valley keeps its layer of ground haze.
	env.fog_density = lerpf(.000153, .0024, rain)
	var haze = Color("f0c29d").lerp(Color("b5bfc5"), minf(high * 1.6, 1.))
	env.fog_light_color = Color("283756").lerp(haze.lerp(Color("b4bbc5"), rain), day)
	var sky = env.sky.sky_material
	var zenith = Color("080f29").lerp(Color("5988b5").lerp(Color("4c5e70"), rain), day)
	var horizon = Color("d7d8d9").lerp(Color("a6b1bc"), rain)
	solar_disc.basis = sun.basis
	solar_disc.light_color = sun.light_color
	var clear = 1. - smoothstep(.05, .4, rain)
	solar_disc.light_energy = lerpf(1.15, 3.8, clear)
	solar_disc.visible = sun.visible and rain < .4
	var beams = shafts.material_override
	beams.set_shader_parameter("sun_direction", sun.basis.z)
	beams.set_shader_parameter("sunlight", sun.light_color)
	beams.set_shader_parameter("strength", .76 * smoothstep(0., .1, high) * (1. - .64 * high) * clear)
	horizon = Color("485273").lerp(horizon, day).lerp(Color("ffa776"), dusk * lerpf(.83, .2, rain))
	sky.set_shader_parameter("zenith", zenith)
	sky.set_shader_parameter("horizon", horizon)
	sky.set_shader_parameter("ground_haze", env.fog_light_color)
	sky.set_shader_parameter("ground", Color("10182c").lerp(Color("988474"), day))
	sky.set_shader_parameter("sun_direction", sun.basis.z)
	sky.set_shader_parameter("day", day)
	sky.set_shader_parameter("dusk", dusk)
	sky.set_shader_parameter("rain", rain)
	RenderingServer.global_shader_parameter_set("rainfall_strength", rain)
	for surface in [city.ground, city.facade, city.traffic.surface, walker.avatar.rig.helmet_material()]:
		surface.set_shader_parameter("probe_horizon", horizon)
		surface.set_shader_parameter("probe_zenith", zenith)
		surface.set_shader_parameter("probe_day", day)
	for surface in [city.ground, city.facade]:
		surface.set_shader_parameter("basin_light", env.fog_light_color)
	city.ground.set_shader_parameter("sky_high", zenith)
	city.ground.set_shader_parameter("monsoon", rain)
	city.ground.set_shader_parameter("wet_sky", horizon)
	city.facade.set_shader_parameter("monsoon", rain)
	rainfall.visible = rain > 0.
	rainfall.multimesh.visible_instance_count = roundi(rainfall.multimesh.instance_count * rain)
	rainfall.material_override.set_shader_parameter("daylight", day)
	city.electricity(0. if load_shedding else night)
	butter_lamps.set_brightness(night)
	city.traffic.surface.set_shader_parameter("night", night)
	city.contacts.material_override.set_shader_parameter("night", night)
	city.contacts.lights.power = maxf(night, .45 * rain)
	walker.headlamp.light_energy = maxf(night * 6.4, rain * 2.1)


func _process(delta):
	var paused = photo.active or hud.page == "split"
	if options.scale == FrameBudget.AUTO:
		budget.update(get_viewport(), paused or not city.visible)
	people_audio.advance(not engines.muted and not paused and get_window().has_focus() and city.visible)
	if street_time > 0.:
		city.traffic.present(map_position())
		city.crowd.present(map_position(), street_time)
		if mode == "walk" and walker.bike.visible and walker.avatar.visible:
			city.contacts.lights.vehicle(walker.bike.model.global_transform, city.traffic.BIKE,
					float(walker.bike.braking), 1.)
		city.contacts.submit()
		street_time = 0.
	engines.advance(delta, city, walker, paused or not get_window().has_focus(), rain)
	shafts.visible = (
		city.visible and solar_disc.visible and sun.shadow_enabled and options.detail > 0
		and -camera.basis.z.dot(sun.basis.z) > .36
	)
	if city.visible and DisplayServer.get_name() != "headless":
		water.reflect_view(camera, options.detail)
	# Keep vegetation and water still during framing and across both halves of a comparison.
	if photo.active or hud.page == "split":
		return
	nature_time += delta
	RenderingServer.global_shader_parameter_set("nature_time", nature_time)
	water.advance(delta, rain)
	if rainfall.visible:
		rain_time += delta
		rainfall.material_override.set_shader_parameter("rain_time", rain_time)
		city.ground.set_shader_parameter("rain_time", rain_time)


func graphics(index):
	options = PRESETS[index].duplicate()
	apply_graphics()


func apply_graphics():
	if city.detail != options.detail:
		city.detail = options.detail
		city.last_floor = Vector2.INF
		city.forest.last = Vector2i.MAX
		if city.infill:
			city.infill.last = Vector2.INF
		for layer in [city.districts, city.lalitpur, city.north]:
			layer.last = Vector2.INF
		city.stream(map_position())
	env.ssao_enabled = options.detail > 0
	contact_shade.visible = options.detail > 0 and RenderingServer.get_current_rendering_method() == "gl_compatibility"
	contact_shade.material_override.set_shader_parameter("samples", [0, 8, 12, 16][options.detail])
	env.glow_enabled = options.detail > 0
	shafts.material_override.set_shader_parameter("samples", [0,14,28,36][options.detail])
	sun.shadow_enabled = options.shadows > 0
	var quality = RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM
	if options.shadows >= 2:
		quality = RenderingServer.SHADOW_QUALITY_SOFT_HIGH
	RenderingServer.directional_soft_shadow_filter_set_quality(quality)
	sun.directional_shadow_max_distance = [175.,175.,310.,425.][options.shadows]
	smoothing.visible = options.aa == 1
	var view = get_viewport()
	view.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][options.aa]
	view.mesh_lod_threshold = [3., 1.4, .8, .53][options.detail]
	budget.reset()
	var index = FrameBudget.NATIVE if options.scale == FrameBudget.AUTO else options.scale
	view.scaling_3d_scale = FrameBudget.SCALES[index] * .01


func home():
	selected = "kasthamandap"
	camera.position = Vector3(-9, 29, 46)
	camera.look_at(Vector3(-51, 8, -31))
	switch_mode("fly")
	city.stream(camera.position)


func map_position():
	return walker.position if mode == "walk" else camera.position


func sync_mouse(focused := true):
	var capture = (
		focused and get_window().has_focus() and mode == "walk" and not free_cursor
		and not hud.page and is_processing_unhandled_input()
	)
	dragging = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE


func switch_mode(next):
	dragging = false
	hud.close()
	walker.dismount()
	walker.hide()
	if next == "walk" and district_landing.is_finite():
		free_cursor = false
		var floor_point = landing_point(district_landing)
		if not floor_point.is_finite():
			hud.panel("map")
			return
		var forward = Vector3(sin(camera.rotation.y), 0., cos(camera.rotation.y))
		var target = Vector3(floor_point.x, city.height_at(floor_point.x, floor_point.y) + 1.6, floor_point.y)
		city.stream(Vector3(floor_point.x, 0., floor_point.y))
		walker.place(floor_point.x, floor_point.y, city, camera, target - forward * 10.)
	elif next == "walk":
		free_cursor = false
		var p = stops[selected]
		if selected == "kasthamandap" and city.rebuilt:
			# View the new galleries clear of the street pole.
			p = [-51, 5, 8]
		city.stream(Vector3(p[0], 0, p[1]))
		var target = city.location(selected) + Vector3.UP * p[2]
		if selected == "dharahara" and city.rebuilt:
			target.y = city.tower.y + 39.
		if selected == "hanuman_dhoka":
			target = Vector3(54, 5, -65)
		if selected == "gaddi_baithak":
			target = Vector3(25, 6, -6)
		walker.place(p[0], p[1], city, camera, target)
	if next == "orbit" or next == "tour":
		var h = city.landmarks[selected][3] if selected in city.landmarks else 10.
		radius = clampf(h * 1.94, 28., 122.)
		radius = (
			{
				"dharahara": 138.,
				"kasthamandap": 38.,
				"kal_bhairav": 11.,
				"gaddi_baithak": 58.,
				"hanuman_dhoka": 157.,
				"kumari_ghar": 39.,
				"jagannath": 33.,
				"rani_pokhari": 34.,
				"sundhara": 26.,
				"boudha": 110.,
				"ratna_park": 105.,
				"tundikhel": 205.,
				"thamel": 53.
			}
			. get(selected, radius)
		)
		orbit_angle = (
			{
				"pashupatinath": .04,
				"patan": .79,
				"bhaktapur": -1.49,
				"boudha": 2.45,
				"swayambhunath": 1.48,
				"dharahara": -.34,
				"rani_pokhari": -.78,
				"sundhara": .28,
				"tundikhel": 1.37,
				"thamel": 3.1,
				"asan": -1.69,
				"indra_chowk": 1.25,
				"kal_bhairav": 2.79,
				"kasthamandap": .84,
				"gaddi_baithak": .11,
				"maju_dega": 1.16,
				"kumari_ghar": 3.15,
				"hanuman_dhoka": -.45
			}
			. get(selected, .59)
		)
		elevation = (
			{
				"patan": .50,
				"bhaktapur": .46,
				"boudha": .35,
				"swayambhunath": .36,
				"dharahara": .32,
				"kasthamandap": .24,
				"hanuman_dhoka": .78,
				"kal_bhairav": .24,
				"kumari_ghar": .43,
				"gaddi_baithak": .42,
				"rani_pokhari": .3,
				"sundhara": .9,
				"ratna_park": .94,
				"tundikhel": .52,
				"thamel": .81,
				"asan": .92,
				"indra_chowk": .9
			}
			. get(selected, .48)
		)
		if "radius" in sites[selected]:
			radius = sites[selected].radius
			elevation = .68
		tour_time = 0.
		tour_start = camera.position
		tour_focus = camera.position - camera.basis.z * radius
	district_landing = Vector2.INF
	mode = next
	if mode == "orbit":
		update_orbit()
	hud.refresh()


func update_orbit():
	var aim = city.landmarks[selected][3] * .39 if selected in city.landmarks else 2.
	if selected == "sundhara":
		aim = -2.2
	if selected == "pashupatinath":
		aim = 10.
	var focus = city.pins[selected] + Vector3.UP * aim
	if selected == "dharahara":
		# Centre both sites in the same frame for every comparison.
		focus = city.pins.dharahara.lerp(city.tower, .5) + Vector3.UP * 35.
	var dir = Vector3(sin(orbit_angle) * cos(elevation), sin(elevation), cos(orbit_angle) * cos(elevation))
	var pos = focus + dir * radius
	if mode == "tour" and tour_time < 2.8:
		var t = smoothstep(0., 2.8, tour_time)
		pos = tour_start.lerp(pos, t) + Vector3.UP * sin(PI * t) * minf(130., tour_start.distance_to(pos) * .45)
		focus = tour_focus.lerp(focus, t)
	pos.y = maxf(pos.y, city.height_at(pos.x, pos.z) + 1.)
	camera.position = pos
	camera.look_at(focus)
	city.stream(pos)


func visit(key, info = false):
	district_landing = Vector2.INF
	selected = key
	switch_mode("orbit" if key in city.landmarks else "walk")
	if info:
		hud.panel("info")


func landing_point(at: Vector2) -> Vector2:
	# Look for level, exposed ground near the clicked coordinate, clear of walls and roofs.
	var space = get_world_3d().direct_space_state
	var capsule = PhysicsShapeQueryParameters3D.new()
	capsule.shape = CapsuleShape3D.new()
	capsule.shape.height = 1.8
	capsule.shape.radius = .45
	capsule.collision_mask = 1
	for i in 160:
		var p = at + Vector2.from_angle(i * 2.399963) * (i * .36)
		if city.blocked(p):
			continue
		var base = Vector3(p.x, city.height_at(p.x, p.y), p.y)
		var ray = PhysicsRayQueryParameters3D.create(base + Vector3.UP * 90., base - Vector3.UP, 1)
		var hit = space.intersect_ray(ray)
		if not hit or hit.normal.y < .78 or absf(hit.position.y - base.y) > .1:
			continue
		capsule.transform = Transform3D(Basis.IDENTITY, base + Vector3.UP * 1.1)
		if space.intersect_shape(capsule, 1).is_empty():
			return p
	return Vector2.INF


func fly_to(point: Vector2, district := false):
	if not district and city.blocked(point):
		return
	switch_mode("fly")
	if district:
		district_landing = point
	camera.position = Vector3(point.x, city.height_at(point.x, point.y) + 180., point.y + 105.)
	camera.position.y = maxf(camera.position.y, city.height_at(point.x, point.y + 105.) + 50.)
	camera.look_at(Vector3(point.x, city.height_at(point.x, point.y), point.y))
	city.stream(camera.position)


func step_site(amount):
	var keys = stops.keys()
	var dest = keys[posmod(keys.find(selected) + amount, keys.size())]
	if mode == "tour":
		selected = dest
		switch_mode("tour")
	else:
		visit(dest, hud.page == "info")


func set_period(value):
	if not city.rebuilt:
		previous_period = city.period
	city.change_time(value)
	if city.modern and mode == "walk" and not walker.fall:
		# The player can be on a formerly empty parcel when changing dates.
		var p = Vector2(walker.position.x, walker.position.z)
		var ray = PhysicsRayQueryParameters3D.create(walker.position + Vector3.UP * 95.,
			walker.position + Vector3.UP * 1.6, 1)
		var hit = get_world_3d().direct_space_state.intersect_ray(ray)
		if hit and city.infill.is_ancestor_of(hit.collider):
			var safe = landing_point(p)
			if safe.is_finite():
				walker.place(safe.x, safe.y, city, camera)
			else:
				fly_to(p, true)
	# A 2015 footpath runs through the newer podium. Keep the walker outside it.
	if city.rebuilt and mode == "walk" and city.on_podium(Vector2(walker.position.x, walker.position.z)):
		var offset = walker.position - city.tower
		offset.y = 0.
		var direction = offset.normalized() if offset else Vector3.LEFT
		var edge = city.tower + direction * (city.PODIUM_RADIUS + .5)
		walker.place(edge.x, edge.z, city, camera)
		if photo.active:
			photo.saved_view.origin = camera.position
	hud.refresh()


func compare():
	set_period(City.Period.BEFORE if city.after else City.Period.AFTER)


func toggle_modern():
	set_period(previous_period if city.modern else City.Period.MODERN)


func toggle_rebuilt():
	set_period(previous_period if city.period == City.Period.REBUILT else City.Period.REBUILT)


func split_view():
	if hud.page == "split":
		hud.close()
		return
	if DisplayServer.get_name() == "headless":
		return
	hud.page = "split"
	hud.visible = false
	dragging = false
	# Compare one fixed viewpoint without rendering two cities every frame.
	var original = city.period
	var frames = []
	var periods = [previous_period, original] if city.rebuilt else [City.Period.BEFORE, City.Period.AFTER]
	for state in periods:
		city.change_time(state)
		await RenderingServer.frame_post_draw
		frames.append(ImageTexture.create_from_image(get_viewport().get_texture().get_image()))
	city.change_time(original)
	city.visible = false
	hud.visible = true
	hud.frames = frames
	hud.refresh()


func _unhandled_input(event):
	if event is InputEventKey and event.keycode == KEY_SPACE and not event.pressed:
		walker.release_jump()
	if photo.busy:
		return
	if hud.page == "split":
		if not hud.visible:
			return
		if event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE, KEY_C, KEY_B]:
			hud.close()
		if event is InputEventKey and event.pressed and event.keycode == KEY_R and not event.echo and photo.active:
			photo.rotate_reference()
		if event is InputEventKey and event.pressed and event.keycode in [KEY_LEFT, KEY_RIGHT]:
			hud.split = clampf(hud.split + (.025 if event.keycode == KEY_RIGHT else -.025), .02, .98)
		if event is InputEventMouseButton:
			dragging = event.pressed
		if dragging and (event is InputEventMouseMotion or event is InputEventMouseButton):
			hud.split = clampf(event.position.x / hud.size.x, .02, .98)
		return
	if photo.active and not (event is InputEventKey and event.keycode == KEY_F11):
		photo.handle(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ALT:
				if mode == "walk" and not hud.page:
					free_cursor = not free_cursor
					hud.refresh()
			KEY_SPACE:
				if mode == "walk" and not hud.page:
					walker.jump()
			KEY_E:
				if mode == "walk" and not hud.page:
					city.crowd.interact(walker)
			KEY_N:
				hud.toggle_sound()
			KEY_V:
				if mode == "walk" and not hud.page:
					if walker.fall:
						return
					if walker.toggle_bike(city, camera):
						hud.refresh()
					else:
						hud.bike_hint()
			KEY_P:
				photo.open()
			KEY_ESCAPE:
				if hud.page:
					hud.close()
				elif mode != "fly":
					switch_mode("fly")
				else:
					hud.panel("settings")
			KEY_F:
				switch_mode("fly")
			KEY_G:
				switch_mode("walk")
			KEY_O:
				switch_mode("orbit")
			KEY_T:
				switch_mode("tour")
			KEY_B:
				compare()
			KEY_Y:
				toggle_modern()
			KEY_R:
				toggle_rebuilt()
			KEY_C:
				split_view()
			KEY_X:
				if not hud.page:
					hud.waypoint = Vector2.INF
			KEY_M:
				hud.panel("map")
			KEY_I:
				hud.panel("info")
			KEY_H:
				hud.close()
				hud.visible = not hud.visible
			KEY_HOME:
				home()
			KEY_BRACKETLEFT:
				step_site(-1)
			KEY_BRACKETRIGHT:
				step_site(1)
			KEY_F11:
				DisplayServer.window_set_mode(
					(
						DisplayServer.WINDOW_MODE_WINDOWED
						if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
						else DisplayServer.WINDOW_MODE_FULLSCREEN
					)
				)
	if photo.active or hud.page in ["map", "settings", "graphics", "credits", "split"]:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		turn(event.screen_relative * .004)
		return
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				return
			if event.pressed:
				pressed_at = event.position
			elif (
				dragging and event.button_index == MOUSE_BUTTON_LEFT and pressed_at.distance_to(event.position) < 5.
			):
				var key = city.pick(camera, event.position)
				if key:
					visit(key, true)
				else:
					water.click(camera, event.position, rain)
			dragging = event.pressed
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var factor = 1.18 if event.button_index == MOUSE_BUTTON_WHEEL_UP else .848
			if mode == "orbit":
				radius = clampf(radius / factor, 8., 300.)
			elif mode == "fly":
				speed = clampf(speed * factor, 2., 95.)
			elif mode == "walk":
				walker.first_person = event.button_index == MOUSE_BUTTON_WHEEL_UP
				walker.follow(camera)
	if event is InputEventMouseMotion and dragging and event.button_mask:
		turn(event.relative * .004)


func turn(motion):
	if mode == "tour":
		switch_mode("orbit")
	if mode == "orbit":
		orbit_angle -= motion.x
		elevation = clampf(elevation + motion.y, .06, 1.47)
	else:
		camera.rotation = Vector3(
			clampf(camera.rotation.x - motion.y, -1.48, 1.48), camera.rotation.y - motion.x, 0.
		)


func _physics_process(delta):
	simulate(delta, get_window().has_focus())


func simulate(delta, focused: bool):
	var paused = photo.active or hud.page == "split"
	if not paused:
		city.traffic.advance(delta, map_position(), mode == "walk")
		city.crowd.bike_velocity = walker.velocity if walker.bike.visible else Vector3.ZERO
		city.crowd.advance(delta, map_position(), mode == "walk")
		animals.advance(self, delta)
		street_time += delta
	if (
		not sites
		or (
			not focused
			and not "--capture" in OS.get_cmdline_user_args()
			and DisplayServer.get_name() != "headless"
		)
	):
		return
	if photo.active or hud.page in ["map", "settings", "graphics", "credits", "split"]:
		return
	var keys = Vector2(
		int(Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_LEFT)),
		int(Input.is_key_pressed(KEY_DOWN)) - int(Input.is_key_pressed(KEY_UP))
	)
	var move = Vector3(
		int(Input.is_key_pressed(KEY_D)) - int(Input.is_key_pressed(KEY_A)),
		int(Input.is_key_pressed(KEY_E)) - int(Input.is_key_pressed(KEY_Q)),
		int(Input.is_key_pressed(KEY_S)) - int(Input.is_key_pressed(KEY_W))
	)
	if keys:
		turn(keys * delta * 1.35)
	if mode in ["orbit", "tour"]:
		if mode == "tour":
			tour_time += delta
			orbit_angle += delta * .091
			if tour_time > 10.:
				if selected == stops.keys().back():
					switch_mode("orbit")
				else:
					step_site(1)
		else:
			orbit_angle += move.x * delta
			radius = clampf(radius * (1. + move.z * delta), 8., 300.)
		update_orbit()
		return
	var boost = Input.is_key_pressed(KEY_SHIFT)
	if mode == "fly":
		var velocity = (camera.basis.x * move.x + camera.basis.z * move.z + Vector3.UP * move.y).normalized()
		camera.position += velocity * delta * speed * (3. if boost else 1.)
		if district_landing.is_finite() and velocity != Vector3.ZERO:
			district_landing = Vector2(camera.position.x, camera.position.z)
		camera.position.x = clampf(camera.position.x, city.extent.position.x, city.extent.end.x)
		camera.position.z = clampf(camera.position.z, city.extent.position.y, city.extent.end.y)
		var level = city.height_at(camera.position.x, camera.position.z)
		camera.position.y = clampf(camera.position.y, level + 1., maxf(650., level + 650.))
	elif walker.bike.visible:
		var vel = walker.bike.drive(move, boost, Input.is_key_pressed(KEY_SPACE), camera, city, delta)
		walker.move(vel, camera, city, delta)
		if walker.fall:
			hud.refresh()
	else:
		move.y = 0.
		var vel = move.rotated(Vector3.UP, camera.rotation.y).normalized() * (5. if boost else 2.)
		walker.move(vel, camera, city, delta)
	city.view_ahead = Vector2(walker.velocity.x, walker.velocity.z) * 5. if mode == "walk" else Vector2.ZERO
	city.stream(map_position())


func capture():
	get_viewport().gui_disable_input = true
	set_process_unhandled_input(false)
	for action in OS.get_cmdline_user_args():
		match action:
			"walk", "fly", "tour", "orbit":
				switch_mode(action)
			"ride":
				if mode != "walk":
					switch_mode("walk")
				for tick in 4:
					await get_tree().physics_frame
				if not walker.toggle_bike(city, camera):
					push_error("No room to mount the motorbike")
				hud.refresh()
			"after":
				set_period(City.Period.AFTER)
			"modern":
				set_period(City.Period.MODERN)
			"rebuilt":
				set_period(City.Period.REBUILT)
			"photo":
				photo.open()
			"split":
				await get_tree().physics_frame
				await get_tree().physics_frame
				await split_view()
			"low":
				graphics(0)
			"high":
				graphics(2)
			"ultra":
				graphics(3)
			"night", "dusk", "outage":
				hour = 18.25 if action == "dusk" else 20.
				load_shedding = action == "outage"
				light()
			"rain":
				rain = 1.
				light()
			"ne":
				nepali = true
				hud.refresh()
			"region", "valley", "bhaktapur_map":
				hud.panel("map")
			"map", "info", "settings", "graphics", "credits":
				hud.panel(action)
			_:
				if action in sites:
					visit(action)
	await get_tree().create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	print(
		"FPS ",
		Engine.get_frames_per_second(),
		" draws ",
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		" prims ",
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	)
	var dest = ProjectSettings.globalize_path("user://preview.png")
	var result = get_viewport().get_texture().get_image().save_png(dest)
	print("Capture ", dest, " ", error_string(result))
	get_tree().quit(0 if result == OK else 1)
