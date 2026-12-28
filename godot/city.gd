extends Node3D

const Avatar = preload("res://pedestrian.gd")
const Fleet = preload("res://fleet.gd")
const Impact = preload("res://impact.gd")
const START = Vector2(2852.388,1799.3708)
var tiles = preload("res://tiles.gd").new()
var fleet = Fleet.new()
var traffic = preload("res://traffic.gd").new()
var crowd = preload("res://people.gd").new()
var footsteps = preload("res://people_audio.gd").new()
var sound = preload("res://engines.gd").new()
var contacts = preload("res://contacts.gd").new()
var sky = preload("res://sky.gd").new()
var hud = preload("res://interface.gd").new()
var player = Avatar.new()
var camera = Camera3D.new()
var horn = AudioStreamPlayer.new()
var chain = AudioStreamPlayer.new()
var here := START
var motion := Vector2.ZERO
var heading := 1.313
var swivel := 0.
var tilt := -.13
var zoom := 4.8
var first_person := false
var fall
var base_y := 0.
var air := 0.
var vertical := 0.
var rain := 0.
var clock := 0.
var paused := false
var intro := 0.
var goal := Vector2.INF
var note := ""
var note_time := 0.
var chain_time := 0.
var wall_query := PhysicsShapeQueryParameters3D.new()
var automated := false
var fps_sample := 0.
var frames := 0


func _ready():
	automated = "--test" in OS.get_cmdline_user_args()
	traffic.world = tiles
	traffic.fleet = fleet
	crowd.world = tiles
	sky.game = self
	player.appearance = 2
	player.outfit = crowd.OUTFITS.get_item_mesh(2)
	for node in [tiles,player,fleet,traffic,camera,crowd,footsteps,sound,sky,horn,chain,contacts]:
		add_child(node)
	fleet.build(tiles)
	footsteps.setup(crowd,player)
	footsteps.set_audible(true)
	chain.stream = preload("res://audio/chain.wav")
	chain.volume_db = -16
	horn.volume_db = -9
	camera.current = true
	camera.near = .041
	camera.fov = 69.
	wall_query.shape = BoxShape3D.new()
	hud.game = self
	add_child(hud)
	if not automated and "Intel" in RenderingServer.get_video_adapter_name():
		sky.quality = 0
	if tiles.doc.citywide and not automated:
		intro = 7.
		sky.period = 1
		here = Vector2(-1579,-1244)
		player.hide()
		tiles.load_near(here,Vector2.ZERO,true)
		sky.apply()
		camera.far = 620.
		opening(0.)
	else:
		start()
	if not automated:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func opening(dt):
	intro = maxf(0.,intro-dt)
	var focus = tiles.point(here)
	var offset = Vector3(-38.,25.,39.).rotated(Vector3.UP,.99-intro*.085)
	camera.position = focus+offset
	camera.look_at(focus+Vector3.UP*16.)
	if intro<=0.:
		start()


func start():
	intro = 0.
	sky.period = 0
	sky.apply()
	heading = 1.313
	swivel = 0.
	relocate(START+Vector2(-.27,1.31))
	message("New Baneshwor    /    Walk up to a vehicle and press E")


func relocate(p: Vector2):
	here = p
	tiles.load_near(here,Vector2.ZERO,true)
	fleet.refresh(here,true)
	base_y = tiles.ground(here)
	player.position = tiles.point(here)
	player.rotation = Vector3(0,heading,0)
	player.show()
	motion = Vector2.ZERO
	traffic.refill = 0.
	crowd.refill = 0.
	look(0.,true)


func message(text):
	note = text
	note_time = 3.3


func _notification(what):
	if what!=NOTIFICATION_WM_CLOSE_REQUEST:
		return
	# Allow the audio thread to finish releasing its short positional clips.
	sound.advance(.01,self,true)
	footsteps.set_audible(false)


func _unhandled_input(event):
	if automated:
		return
	if intro>0.:
		if event is InputEventKey and event.pressed or event is InputEventMouseButton and event.pressed:
			start()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			menu(0 if paused else 1)
			return
		if event.keycode==KEY_M:
			menu(0 if hud.page==2 else 2)
			return
		if paused:
			return
		match event.keycode:
			KEY_E: interact()
			KEY_F: steal()
			KEY_C: change_view()
			KEY_L: fleet.night = not fleet.night
			KEY_N:
				sound.muted = not sound.muted
				message("Muted" if sound.muted else "Sound on")
			KEY_H:
				if fleet.active and not sound.muted:
					horn.stream = preload("res://audio/bell.wav") if fleet.active.kind==1 else preload("res://audio/horn.wav")
					horn.play()
			KEY_SPACE:
				if not fleet.active and not fall and air==0.:
					vertical = 5.15
			KEY_X: goal = Vector2.INF
			KEY_F11:
				var full = DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	if paused:
		return
	if event is InputEventMouseMotion:
		if fleet.active:
			swivel = clampf(swivel-event.relative.x*.003,-2.6,2.6)
		else:
			heading -= event.relative.x*.003
		tilt = clampf(tilt-event.relative.y*.0026,-1.08,.67)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP:
			zoom = maxf(2.4,zoom-.49)
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			zoom = minf(9.,zoom+.49)


func menu(page):
	paused = page!=0
	hud.panel(page)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
	footsteps.set_audible(not paused and not sound.muted)
	sound.advance(.01,self,paused)
	if paused:
		chain.stop()
		horn.stop()


func change_view():
	first_person = not first_person
	swivel = 0.
	tilt = -.103 if first_person else -.16
	for view in fleet.cockpit:
		view.hide()
	look(0.,true)


func fits(p: Vector2,yaw: float,k: int):
	if not Geometry2D.is_point_in_polygon(p,tiles.boundary):
		return false
	var key = Vector2i((p/128.).floor())
	if not tiles.pages.has(key):
		return false
	var car = fleet.active if k else null
	var width = car.half_width() if car else Fleet.WIDTH[k]
	var length = car.half_length() if car else Fleet.LENGTH[k]
	var extent = Vector3(width*2.,1.22,maxf(.54,length*2.))
	wall_query.shape.size = extent
	wall_query.transform = Transform3D(Basis(Vector3.UP,yaw),tiles.point(p)+Vector3.UP*.8)
	if get_world_3d().direct_space_state.intersect_shape(wall_query,1):
		return false
	var reach = Vector2(-sin(yaw),-cos(yaw))*maxf(0.,length-width)
	for deck in tiles.bridge_list:
		for post in deck.pylons:
			var nearest = Geometry2D.get_closest_point_to_segment(post,p-reach,p+reach) if car else p
			if nearest.distance_to(post)<.43+width and base_y<deck.height-1.:
				return false
	for other in fleet.parked:
		if other==fleet.active or other.at.distance_to(p)>length+width+other.half_length():
			continue
		if not car:
			if other.distance(p)<width+other.half_width():
				return false
			continue
		var axis = other.direction()*(other.half_length()-other.half_width())
		var points = Geometry2D.get_closest_points_between_segments(p-reach,p+reach,other.at-axis,other.at+axis)
		if points[0].distance_to(points[1])<width+other.half_width():
			return false
	return true


func in_reach(p: Vector2):
	var target = tiles.point(p)
	if absf(target.y-base_y)>1.25:
		return false
	var ray = PhysicsRayQueryParameters3D.create(player.position+Vector3.UP,target+Vector3.UP)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func theft_target():
	if paused or intro>0. or fleet.active or fall or air>0. or vertical>0.:
		return null
	var best = 1.8
	var nearest = null
	for agent in traffic.vehicles:
		if agent.speed>3. or agent.point.distance_squared_to(here)>49.:
			continue
		# Measure from the cab, so the back of a long bus is out of reach.
		var cab = agent.cab()
		var side = Vector2(-agent.forward.y,agent.forward.x)*traffic.HALF_WIDTH[agent.kind]
		var distance = Geometry2D.get_closest_point_to_segment(here,cab-side,cab+side).distance_to(here)
		if distance<best and in_reach(cab):
			best = distance
			nearest = agent
	return nearest


func steal():
	if fleet.active or fall or paused or intro>0.:
		return
	var agent = theft_target()
	if not agent:
		message("Walk up to the driver of a stopped or slow vehicle")
		return
	traffic.vehicles.erase(agent)
	traffic.draw_cars()
	crowd.displaced_driver(agent)
	enter(fleet.take(agent))
	message(fleet.active.label()+"    /    C   Switch view     E   Exit when stopped")


func enter(car):
	fleet.active = car
	car.fallen = false
	car.speed = 0.
	car.steer = 0.
	car.braking = false
	here = car.at
	heading = car.yaw
	base_y = tiles.ground(here)
	swivel = 0.
	player.position = tiles.point(here)
	motion = Vector2.ZERO
	look(0.,true)


func interact():
	if fall or air>.08:
		return
	if not fleet.active and crowd.offended and crowd.apology>0. and crowd.offended.at.distance_to(here)<25.:
		crowd.talk(here)
		return
	var car = fleet.active
	if car:
		if absf(car.speed)>.7:
			message("Stop before getting out")
			return
		var side = Vector2(-car.direction().y,car.direction().x)
		side *= car.half_width()+.79
		var end = car.direction()*(car.half_length()+.79)
		var door = car.at-car.direction()*fleet.seat(car.kind).z
		for p in [door+side,door-side,car.at-end,car.at+end]:
			if fits(p,heading,0) and not traffic.vehicles.any(func(v): return v.contact(p,.28)):
				exit_at(p,false)
				return
		message("Leave more room to get out")
		return
	car = fleet.closest(here)
	if car:
		if in_reach(car.at):
			enter(car)
	elif crowd.talk(here):
		player.greeting = 1.4
	else:
		message("Find a marked parking area on the map  ·  M")


func exit_at(p,crash):
	var car = fleet.active
	car.speed = 0.
	car.steer = 0.
	car.lean = 0.
	car.fallen = crash and car.kind<3
	fleet.active = null
	fleet.pose(car,0.,false)
	for view in fleet.cockpit:
		view.hide()
	fleet.beam.hide()
	player.reset()
	player.rotation = Vector3(0,heading,0)
	here = p
	swivel = 0.
	base_y = tiles.ground(here)
	motion = Vector2.ZERO
	player.position = tiles.point(here)
	look(0.,true)


func crash(driver):
	var car = fleet.active
	driver.speed = 0.
	driver.stopped = 4.5
	if not car:
		return
	var impact = absf(car.speed)
	car.speed = 0.
	if car.kind==3:
		return
	var tangent = car.direction()
	var side = Vector2(-tangent.y,tangent.x)
	var p = here+side*1.16
	for offset in [side,-side,-tangent*1.8,tangent*1.8]:
		if fits(here+offset*1.16,heading,0):
			p = here+offset*1.16
			break
	exit_at(p,true)
	first_person = false
	fall = Impact.new(tangent,impact*.55)
	message("Walk back to your bike    /    E to recover")


func move(dt: float,gas: float,turn: float,brake: bool,sprint: bool):
	var car = fleet.active
	var delta = Vector2.ZERO
	var kind = 0
	if fall:
		fall.advance(player,dt)
		if fall.velocity and fits(here+fall.velocity*dt,heading,0):
			here += fall.velocity*dt
		else:
			fall.velocity = Vector2.ZERO
		if fall.rise>=1.:
			fall = null
			player.reset()
		base_y = tiles.ground(here)
		player.position = tiles.point(here)
		return
	var previous = heading
	if car:
		kind = car.kind
		delta = fleet.drive(car,dt,gas,turn,brake,rain)
		heading = car.yaw
		swivel = move_toward(swivel,0.,dt*maxf(0.,absf(car.speed)-.9)*.14)
	else:
		delta = Vector2(-turn,-gas).limit_length().rotated(-heading)*(5.4 if sprint else 2.35)*dt
		vertical -= 13.5*dt
		air = maxf(0.,air+vertical*dt)
		if air<=0.:
			vertical = 0.
	if delta:
		var next = here+delta
		var floor_y = tiles.ground(next) if car else tiles.stand(next,base_y)
		var clear = absf(floor_y-base_y)<.67 and fits(next,heading,kind)
		var width = car.half_width() if car else Fleet.WIDTH[0]
		var nose = next
		if car:
			nose += car.direction()*signf(car.speed)*(car.half_length()-width)
		for agent in traffic.vehicles:
			if agent.contact(nose,width) or agent.contact(next,width):
				if (agent.point-here).dot(delta)>0.:
					crash(agent)
					return
		if clear:
			here = next
			base_y = floor_y
			for w in crowd.walkers:
				if w.active and not w.fall and w.at.distance_to(nose)<width+.31 and absf(w.actor.position.y-base_y)<1.7:
					crowd.hit(w,delta/dt)
			if car:
				car.at = here
				car.moved = true
		else:
			delta = Vector2.ZERO
			if car:
				car.speed = 0.
				car.yaw = previous
				heading = previous
	motion = delta/dt
	player.position = Vector3(here.x,base_y+air,here.y)
	if not car:
		player.rotation.y = heading


func look(dt,snap := false):
	var car = fleet.active
	var k = car.kind if car else 0
	player.visible = not first_person and k!=3
	var bearing = heading+swivel
	var base = player.position
	if car:
		fleet.pose(car,dt,first_person)
		player.basis = car.body.basis
		if k<3:
			player.ride(dt,car.speed,0.,0.,car.turns*.36 if k==1 else INF)
	elif not fall:
		player.animate(dt,motion.length(),air==0.,vertical)
	var target = base + Vector3.UP*fleet.eye(k)
	if first_person:
		camera.position = target+Basis(Vector3.UP,heading)*fleet.seat(k)
		camera.rotation = Vector3(tilt,bearing,.07*car.lean if car else 0.)
	else:
		var extra = maxf(.98,car.half_length()-.6) if k==3 else 0.
		var offset = Basis(Vector3.UP,bearing)*Basis(Vector3.RIGHT,tilt-.084)*Vector3.BACK*(zoom+extra)
		var dest = target+offset
		var ray = PhysicsRayQueryParameters3D.create(target,dest)
		var hit = get_world_3d().direct_space_state.intersect_ray(ray)
		if hit:
			dest = hit.position-offset.normalized()*.22
		dest.y = maxf(dest.y,tiles.ground(Vector2(dest.x,dest.z))+.31)
		camera.position = dest if snap or hit else camera.position.lerp(dest,1.-exp(-dt*12.))
		if camera.position.distance_to(target)>.08:
			camera.look_at(target)
	camera.fov = lerpf(camera.fov,(70. if first_person else 64.)+motion.length()*.25,minf(1.,dt*4.))


func _physics_process(dt):
	if paused or intro>0. or automated:
		return
	var gas = float(Input.is_key_pressed(KEY_W))-float(Input.is_key_pressed(KEY_S))
	var turn = float(Input.is_key_pressed(KEY_A))-float(Input.is_key_pressed(KEY_D))
	move(dt,gas,turn,Input.is_key_pressed(KEY_SPACE),Input.is_key_pressed(KEY_SHIFT))


func simulate(dt):
	clock += dt
	note_time -= dt
	tiles.load_near(here,motion)
	fleet.refresh(here)
	traffic.advance(dt,here)
	traffic.draw_cars()
	crowd.advance(dt,here,motion)
	footsteps.set_audible(not sound.muted)
	sound.advance(dt,self,false)
	sky.track(dt)
	contacts.sync(self)
	RenderingServer.global_shader_parameter_set("nature_time",clock)
	look(dt)
	chain_time -= dt
	if fleet.active and fleet.active.kind==1 and motion.length()>.5 and chain_time<=0. and not sound.muted:
		chain_time = .55/(1.+motion.length())
		chain.play()


func _process(dt):
	if paused:
		return
	if intro>0.:
		opening(dt)
		return
	simulate(minf(.11,dt))
	frames += 1
	fps_sample += dt
	if fps_sample>1.7:
		if frames/fps_sample<29. and sky.quality==1:
			get_viewport().scaling_3d_scale = maxf(.68,get_viewport().scaling_3d_scale-.06)
		elif frames/fps_sample>45. and sky.quality==1:
			get_viewport().scaling_3d_scale = minf(1.,get_viewport().scaling_3d_scale+.03)
		fps_sample = 0.
		frames = 0
