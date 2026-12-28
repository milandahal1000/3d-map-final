extends Node3D

const Rows = preload("res://bazaar/rows.gd")
const Actor = preload("res://pedestrian.gd")
const OUTFITS = preload("res://models/crowd.res")
# Opposite pavement sections assigned in pairs, clear of parked motorbikes.
const WALK_BAYS = [1,21,3,24,6,26,9,30,13,32,17,37]
const SHOTS = ["ride","stalls","lane","chowk"]
var rows = Rows.new()
var camera = Camera3D.new()
var bike = preload("res://models/ride.glb").instantiate()
var rider
var walkers := []
var footprints := []
var contacts = preload("res://contacts.gd").new()
var clock := 0.
var automated := "--test" in OS.get_cmdline_user_args()
var riding := true
var orbit := 0.
var pitch := 0.
var distance_m := 8.
var cross_street := 0.
var touring := false
var fixed_view := false
var velocity := 0.
var step := 0


func lighting():
	var sunset = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky = ShaderMaterial.new()
	sky.shader = preload("res://valley_sky.gdshader")
	sky.set_shader_parameter("cloud_layer",preload("res://map/valley_sky.png"))
	sky.set_shader_parameter("horizon",Color("ffd0a2"))
	sky.set_shader_parameter("zenith",Color("505d91"))
	sky.set_shader_parameter("ground_haze",Color("c79477"))
	sky.set_shader_parameter("ground",Color("716180"))
	sky.set_shader_parameter("dusk",.93)
	sky.set_shader_parameter("day",.55)
	env.sky.sky_material = sky
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d2c9ea")
	env.ambient_light_energy = .85
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.04
	env.tonemap_white = 4.
	env.fog_enabled = true
	env.fog_density = .011
	env.fog_light_color = Color("c7998b")
	env.fog_light_energy = .86
	env.fog_sky_affect = .0
	env.glow_enabled = true
	env.glow_intensity = .114
	env.glow_bloom = .04
	env.ssao_enabled = true
	env.ssao_radius = .67
	env.ssao_intensity = 1.1
	sunset.environment = env
	add_child(sunset)
	var sun = DirectionalLight3D.new()
	sun.rotation = Vector3(-.288,PI+.27,0.)
	sun.light_color = Color("ffb875")
	sun.light_energy = .93
	sun.shadow_enabled = true
	sun.shadow_bias = .09
	sun.directional_shadow_max_distance = 84.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sky.set_shader_parameter("sun_direction",sun.basis.z)
	add_child(sun)


func paving():
	var road = MeshInstance3D.new()
	var surface = PlaneMesh.new()
	surface.size = Vector2(32,136)
	surface.subdivide_width = 11
	surface.subdivide_depth = 39
	surface.material = rows.stone_material(true)
	surface.material.albedo_color = Color("eceafa")
	road.mesh = surface
	road.position.z = -50.
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(road)
	var pools = MultiMeshInstance3D.new()
	var spill = ShaderMaterial.new()
	spill.shader = preload("res://bazaar/spill.gdshader")
	pools.material_override = spill
	pools.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = PlaneMesh.new()
	mm.instance_count = rows.lamps.size()
	for i in rows.lamps.size():
		var loc = rows.lamps[i]
		loc.y = .009
		var scale = Vector3(3.74+sin(i*17.)*.62,1,2.94)
		mm.set_instance_transform(i,Transform3D(Basis.from_scale(scale),loc))
	pools.multimesh = mm
	add_child(pools)


func actor(index):
	var person = Actor.new()
	person.appearance = index
	person.outfit = OUTFITS.get_item_mesh(index)
	person.phase = fmod(index*.41,1.)
	add_child(person)
	return person


func registration():
	var mount = MeshInstance3D.new()
	var panel = BoxMesh.new()
	panel.size = Vector3(.211,.152,.013)
	panel.material = StandardMaterial3D.new()
	panel.material.albedo_color = Color("b31c17")
	panel.material.emission_enabled = true
	panel.material.emission = Color("6b1110")
	mount.mesh = panel
	mount.position = Vector3(0,.564,.982)
	bike.add_child(mount)
	var number = Label3D.new()
	number.font = preload("res://fonts/NotoSansDevanagari-Regular.ttf")
	number.font_size = 60
	number.line_spacing = -25.
	number.pixel_size = .0011
	number.text = "बा ७ प\n०७२६"
	number.outline_size = 0
	number.position.z = .008
	mount.add_child(number)


func populate():
	add_child(contacts)
	add_child(bike)
	for key in ["front","rear"]:
		bike.get_node(key).position.y = .31
	registration()
	rider = actor(2)
	rider.rig.helmet(true)
	rider.ride(0.,0.)
	for i in WALK_BAYS.size():
		var p = actor((i*5+4)%OUTFITS.get_item_list().size())
		walkers.append(p)
	for i in 6:
		var s = [16.,24.,38.,52.,73.,94.][i]
		var side = -1 if i%2 else 1
		var parked = preload("res://models/ride.glb").instantiate()
		for key in ["front","rear"]:
			parked.get_node(key).position.y = .31
		parked.position = Vector3(rows.wall_at(side,s)-side*1.73,0,-s)
		parked.rotation = Vector3(0,side*.34+PI*(i%2),-.102)
		add_child(parked)
		for part in parked.get_children():
			if part is MeshInstance3D:
				part.visibility_range_end = 42.
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		footprints.append(parked)


func shadows():
	contacts.n = 0
	if riding:
		contacts.put(bike.position,bike.basis,1.25,2.84)
	for parked in footprints:
		if parked.position.distance_squared_to(camera.position)<42.*42.:
			contacts.put(parked.position,Basis(Vector3.UP,parked.rotation.y),1.14,2.53)
	for p in walkers:
		if p.visible:
			contacts.put(p.position,Basis.IDENTITY,.84,.74)
	for bay in rows.bays:
		var z = -(bay[0]+bay[1])*.5
		if absf(z-camera.position.z)<32.:
			contacts.put(Vector3(bay[2]-bay[3]*.62,0,z),Basis.IDENTITY,1.63,bay[1]-bay[0]+1.22)
	contacts.multimesh.visible_instance_count = contacts.n


func pedestrians(dt):
	step += 1
	for i in walkers.size():
		var p = walkers[i]
		var t = fmod(clock*(1.+.11*(i%3))+i*.93,6.)
		var bay = rows.bays[WALK_BAYS[i]]
		var s = .5*(bay[0]+bay[1])-1.5+absf(t-3.)
		p.position = Vector3(bay[2]-bay[3]*1.566,0,-s)
		p.rotation.y = PI if t<3. else 0.
		var dist = p.position.distance_squared_to(camera.position)
		p.visible = dist<42.*42. and camera.is_position_in_frustum(p.position+Vector3.UP)
		var stride = 1 if dist<15.*15. else 3
		if p.visible and (step+i)%stride==0:
			p.animate(dt*stride,1.17,true,0.)


func _ready():
	add_child(rows)
	rows.build()
	lighting()
	paving()
	populate()
	add_child(camera)
	camera.fov = 64.
	camera.far = 165.
	camera.near = .053
	camera.current = true
	track(distance_m)
	if not automated:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func pose():
	bike.visible = riding
	rider.visible = riding
	var lateral = Rows.center(distance_m)+cross_street
	for side in [-1,1]:
		var edge = rows.wall_at(side,distance_m)-side*2.31
		lateral = maxf(lateral,edge) if side<0 else minf(lateral,edge)
	var base = Vector3(lateral,0,-distance_m)
	var yaw = atan2(Rows.center(distance_m)-Rows.center(distance_m+3.),3.)
	if riding:
		bike.position = base
		bike.rotation.y = yaw
		rider.position = base
		rider.rotation.y = yaw
		bike.get_node("front").rotation.x = -distance_m/.31
		bike.get_node("rear").rotation.x = -distance_m/.31
		var angle = yaw+orbit
		var back = Vector3(0,0,4.16).rotated(Vector3.UP,angle)
		camera.position = base+Vector3.UP*(2.01+pitch)+back
		camera.position.x = clampf(camera.position.x,rows.wall_at(-1,-camera.position.z)+1.21,rows.wall_at(1,-camera.position.z)-1.21)
		camera.look_at(base+Vector3.UP*1.41-back*.49)
	else:
		camera.position = base+Vector3.UP*1.612
		camera.rotation = Vector3(pitch,yaw+orbit,0)


func track(metres):
	riding = true
	distance_m = metres
	orbit = 0.
	pitch = 0.
	cross_street = 0.
	pose()


func shot(label):
	fixed_view = true
	touring = false
	track(17.)
	if label=="ride":
		return
	riding = false
	pose()
	match label:
		"stalls":
			distance_m = 9.
			camera.position = Vector3(1.53,1.63,-9.654)
			camera.look_at(Vector3(-3.05,2.125,-6.01))
		"lane":
			distance_m = 42.
			camera.position = Vector3(-1.35,1.623,-42.)
			camera.look_at(Vector3(-.43,2.61,-54.))
		"chowk":
			distance_m = 87.
			camera.position = Vector3(.65,1.73,-88.)
			camera.look_at(Vector3(2.413,4.1,-106.))


func _unhandled_input(event):
	if automated:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: get_tree().quit()
			KEY_C:
				touring = false
				riding = not riding
				fixed_view = false
				orbit = 0.
				pitch = 0.
			KEY_R:
				touring = not touring
				fixed_view = false
				if touring:
					track(0.)
			KEY_1,KEY_2,KEY_3,KEY_4: shot(SHOTS[event.keycode-KEY_1])
	if event is InputEventMouseMotion and not fixed_view:
		orbit -= event.relative.x*.0026
		pitch = clampf(pitch+event.relative.y*.003*(-1. if not riding else 1.),-.83,1.37)


func _process(dt):
	clock += dt
	pedestrians(dt)
	shadows()
	if automated:
		rider.ride(dt,6.)
		return
	var gas = float(Input.is_key_pressed(KEY_W))-float(Input.is_key_pressed(KEY_S))
	var side = float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A))
	if gas or side:
		touring = false
		fixed_view = false
	if fixed_view:
		return
	if touring:
		track(fmod(distance_m+dt*5.,Rows.LENGTH))
		rider.ride(dt,5.)
		return
	velocity = move_toward(velocity,gas*(7.5 if riding else 2.5),dt*9.)
	distance_m = clampf(distance_m+velocity*dt,0.,Rows.LENGTH)
	cross_street = clampf(cross_street+side*dt*2.,-1.55,1.55)
	pose()
	if riding:
		rider.ride(dt,absf(velocity))
