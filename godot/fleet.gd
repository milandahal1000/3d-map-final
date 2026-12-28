extends Node3D

const Parts = preload("res://shapes.gd")
const Traffic = preload("res://traffic.gd")
const RIDERLESS = {
	Traffic.BIKE: preload("res://models/motorbike_empty.glb"),
	Traffic.SCOOTER: preload("res://models/scooter_empty.glb"),
}
const LABELS = ["On foot","Bicycle","Motorbike","Car"]
const LENGTH = [0.,.89,.98,1.85]
const WIDTH = [.28,.33,.38,.83]
const SPEED = [5.,9.5,23.,26.]
const AXLE = [0.,.62,.655,1.13]
var vehicles = []
var parked = {}
var shells = {}
var meshes = {}
var cockpit = []
var beam := SpotLight3D.new()
var night := false
var tiles
var cached := Vector2.INF
var active = null
var car_paint := ShaderMaterial.new()


class Vehicle:
	var kind: int
	var traffic_kind := -1
	var paint := Color(.13,.45,.49)
	var at: Vector2
	var yaw: float
	var fallen := false
	var turns := 0.
	var moved := false
	var body: Node3D
	var speed := 0.
	var steer := 0.
	var lean := 0.
	var pitch := 0.
	var braking := false
	var travel := 0.

	func label():
		return Traffic.NAMES[traffic_kind] if traffic_kind>=0 else LABELS[kind]

	func half_length():
		return Traffic.HALF_LENGTH[traffic_kind] if traffic_kind>=0 else LENGTH[kind]

	func half_width():
		return Traffic.HALF_WIDTH[traffic_kind] if traffic_kind>=0 else WIDTH[kind]

	func axle():
		return Traffic.AXLE[traffic_kind] if traffic_kind>=0 else AXLE[kind]

	func wheel_radius():
		return Traffic.WHEEL_RADIUS[traffic_kind] if traffic_kind>=0 else [1.,.34,.31,.275][kind]

	func direction():
		return Vector2(-sin(yaw),-cos(yaw))

	func distance(to: Vector2):
		var reach = direction()*(half_length()-half_width())
		return Geometry2D.get_closest_point_to_segment(to,at-reach,at+reach).distance_to(to)


func build(world):
	tiles = world
	car_paint.shader = preload("res://traffic.gdshader")
	for station in world.homes:
		var u = Vector2(-sin(station.z),-cos(station.z))
		for k in [1,2,3]:
			var car = Vehicle.new()
			car.kind = k
			car.yaw = station.z
			car.at = Vector2(station.x,station.y)+u*(k-2)*5.3
			vehicles.append(car)
	for k in [1,2]:
		var body = Node3D.new()
		if k==1:
			bicycle(body)
		elif k==2:
			var bike = preload("res://models/ride.glb").instantiate()
			bike.name = "motor"
			body.add_child(bike)
			bike.get_node("front").position.y = .31
			bike.get_node("rear").position.y = .31
		shells[k] = body
	for k in [1,2,3]:
		var view = interior(k)
		add_child(view)
		cockpit.append(view)
		view.hide()
	beam.spot_range = 43.
	beam.spot_angle = 32.
	beam.light_energy = 6.
	beam.light_color = Color("ffedcc")
	add_child(beam)
	beam.hide()


func _exit_tree():
	for shape in shells.values():
		shape.free()


func take(agent):
	var car = Vehicle.new()
	car.kind = 2 if agent.kind in RIDERLESS else 3
	car.traffic_kind = agent.kind
	car.paint = agent.color
	car.at = agent.point
	car.yaw = atan2(-agent.forward.x,-agent.forward.y)
	car.turns = -agent.phase
	car.moved = true
	vehicles.append(car)
	refresh(car.at,true)
	return car


func make_body(car):
	if car.traffic_kind<0 and car.kind<3:
		return shells[car.kind].duplicate()
	var model = car.traffic_kind if car.traffic_kind>=0 else Traffic.HATCHBACK
	if not meshes.has(model):
		var source = RIDERLESS.get(model,Traffic.MODELS[model]).instantiate()
		meshes[model] = source.get_child(0).mesh
		source.free()
	var body = Node3D.new()
	var shell = MultiMeshInstance3D.new()
	shell.name = "car"
	shell.multimesh = MultiMesh.new()
	shell.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	shell.multimesh.use_custom_data = true
	shell.multimesh.use_colors = true
	shell.multimesh.mesh = meshes[model]
	shell.multimesh.instance_count = 1
	shell.multimesh.set_instance_transform(0,Transform3D.IDENTITY)
	shell.material_override = car_paint
	body.add_child(shell)
	return body


func refresh(p: Vector2,force := false):
	if not force and p.distance_squared_to(cached)<35.:
		return
	cached = p
	for car in vehicles:
		if car.at.distance_squared_to(p)<180.*180. or car==active:
			if not car.body:
				car.body = make_body(car)
				add_child(car.body)
				parked[car] = true
				pose(car,0.,false)
		elif car.body:
			car.body.queue_free()
			car.body = null
			parked.erase(car)


func closest(p: Vector2):
	var best = 2.55
	var result = null
	for car in parked:
		var d = car.distance(p)
		if d<best:
			best = d
			result = car
	return result


func drive(car,dt: float,gas: float,hand: float,brake: bool,wet: float):
	var kind = car.kind
	var accel = [0.,2.4,6.9,4.9][kind]
	var cap = SPEED[kind]
	if car.traffic_kind==Traffic.BUS:
		cap = 18.
		accel = 2.6
	elif car.traffic_kind in [Traffic.SCOOTER,Traffic.TEMPO]:
		cap = 16.
		accel = 3.6
	var target = gas*cap if gas>0. else gas*[0.,1.6,2.8,4.8][kind]
	car.braking = brake or target*car.speed<0.
	if car.braking:
		target = 0.
		accel = [0.,6.,10.2,11.5][kind]*(1.-wet*.24)
	elif gas==0.:
		accel = .65+absf(car.speed)*.056
	elif kind==3:
		# Short torque interruption at the two automatic upshifts.
		if absf(car.speed-8.)<.36 or absf(car.speed-16.)<.36:
			accel *= .48
	var before = car.speed
	car.speed = move_toward(car.speed,target,accel*dt)
	car.steer = move_toward(car.steer,hand,dt*(3.6 if kind==3 else 5.))
	var turn = car.steer*clampf(car.speed/(car.axle()*3.6),-1.58,1.58)
	turn /= 1.+pow(car.speed/cap,2.)*.92+wet*.13
	car.yaw += turn*dt
	car.lean = move_toward(car.lean,turn*(.032 if kind==3 else .28)*smoothstep(0.,6.,absf(car.speed)),dt*1.5)
	car.pitch = lerpf(car.pitch,clampf((car.speed-before)/dt*.004,-.04,.04),1.-exp(-8.*dt))
	car.turns -= car.speed*dt/car.wheel_radius()
	car.travel += absf(car.speed)*dt
	return car.direction()*car.speed*dt


func pose(car,dt,fp):
	var k = car.kind
	var p = tiles.point(car.at)
	var axle = car.direction()*car.axle()
	var incline = atan2(tiles.ground(car.at+axle)-tiles.ground(car.at-axle),2.*car.axle())
	var spring = .012*sin(car.travel*1.64)*minf(1.,absf(car.speed)*.15)
	car.body.position = p+Vector3.UP*(.29 if car.fallen else spring)
	car.body.basis = Basis(Vector3.UP,car.yaw)*Basis(Vector3.RIGHT,incline+car.pitch)*Basis(Vector3.BACK,1.51 if car.fallen else car.lean)
	car.body.visible = not fp
	var spin = Basis(Vector3.RIGHT,car.turns)
	if k==1:
		car.body.get_node("front").basis = Basis(Vector3.UP,car.steer*.24)*spin
		car.body.get_node("rear").basis = spin
		car.body.get_node("crank").rotation.x = car.turns*.36
	elif k==2 and car.traffic_kind<0:
		car.body.get_node("motor/front").basis = Basis(Vector3.UP,car.steer*.23)*spin
		car.body.get_node("motor/rear").basis = spin
	else:
		var mesh = car.body.get_node("car").multimesh
		mesh.set_instance_color(0,Color(1,1,1,fposmod(-car.turns/TAU,1.)))
		mesh.set_instance_custom_data(0,Color(car.paint,float(car.braking)))
		var cabin = Traffic.CABINS.get(car.traffic_kind,Vector4.ZERO) if car==active else Vector4.ZERO
		car.body.get_node("car").set_instance_shader_parameter("cabin",cabin)
	if car!=active:
		return
	beam.visible = night and k>=2
	beam.transform = Transform3D(Basis(Vector3.UP,car.yaw)*Basis(Vector3.RIGHT,-.11),p+Vector3.UP*.81+Vector3(car.direction().x,0,car.direction().y)*car.half_length())
	if fp:
		var view = cockpit[k-1]
		view.position = p+Vector3.UP*(eye(k)+spring*.42)+Basis(Vector3.UP,car.yaw)*seat(k)
		view.basis = Basis(Vector3.UP,car.yaw)*Basis(Vector3.RIGHT,incline+car.pitch*.35)*Basis(Vector3.BACK,.35*car.lean)
		view.get_node("controls").rotation.z = car.steer*(.7 if k==3 else .07)
		view.get_node("controls").position.x = car.steer*.026
		view.get_node("dial").text = "%02d"%roundi(absf(car.speed)*3.6)
		view.show()


func eye(k):
	if k==3 and active and active.traffic_kind>=0:
		var cabin = Traffic.CABINS[active.traffic_kind]
		return cabin.y+cabin.z*.55
	return [1.61,1.49,1.5,1.22][k]


func seat(k):
	if k==3 and active and active.traffic_kind>=0:
		var cabin = Traffic.CABINS[active.traffic_kind]
		return Vector3(cabin.x*.51,0,cabin.w)
	return Vector3(.36,0,.17) if k==3 else Vector3(0,0,.14)


func bicycle(root):
	var frame = Parts.new()
	var crank = Vector3(0,.38,.07)
	var head = Vector3(0,.79,-.42)
	var seat_top = Vector3(0,.887,.22)
	var back = Vector3(0,.34,.62)
	var blue = "00adc2"
	var metal = "3e4952"
	for link in [[crank,seat_top],[seat_top,head],[crank,head],[back,seat_top],[back,crank]]:
		frame.rod(link[0],link[1],.041,blue)
	frame.rod(head,Vector3(0,1.06,-.39),.035,metal)
	frame.rod(Vector3(-.34,1.06,-.39),Vector3(.34,1.06,-.39),.032,metal)
	frame.piece("ball",seat_top,Vector3(.19,.06,.32),"242630")
	var pedals = Parts.new()
	for sign_x in [-1,1]:
		frame.rod(Vector3(.045*sign_x,.34,-.62),head,.027,metal)
		var foot = Vector3(.15*sign_x,.157*sign_x,0)
		pedals.rod(Vector3.ZERO,foot,.023,metal)
		pedals.box(foot,Vector3(.13,.028,.088),"333843")
		var wheel = Parts.new()
		var axis = Basis(Vector3.BACK,PI/2)
		wheel.piece("ring",Vector3.ZERO,Vector3(.68,.39,.68),"141921",axis)
		wheel.piece("ring",Vector3.ZERO,Vector3(.607,.15,.607),"a3b1b4",axis)
		for i in 14:
			wheel.rod(Vector3.ZERO,Vector3(0,cos(i*PI/7.),sin(i*PI/7.))*.28,.006,"a8bfc6")
		var mesh = wheel.finish(root)
		mesh.name = "front" if sign_x<0 else "rear"
		mesh.position = Vector3(0,.34,sign_x*.62)
	var arms = pedals.finish(root)
	arms.position = crank
	arms.name = "crank"
	frame.finish(root)


func interior(kind):
	var view = Node3D.new()
	var control = Parts.new()
	var dash = Parts.new()
	var wheel = kind==3
	var rubber = "171c25"
	var trim = "647581"
	var origin = Vector3(0,-.239,-.439) if wheel else Vector3(0,-.33,-.55)
	if wheel:
		dash.box(Vector3(-.36,-.4,-.815),Vector3(1.55,.3,.55),"28313a")
		dash.box(Vector3(-.36,-.256,-.82),Vector3(1.51,.016,.38),trim)
		dash.box(Vector3(-.39,-.328,-.492),Vector3(.265,.127,.018),"0d323d")
		for i in 7:
			dash.box(Vector3(-.39,-.27-.015*i,-.477),Vector3(.24,.005,.016),"343f42")
		dash.box(Vector3(-.26,.202,-.63),Vector3(.226,.077,.031),"141b22")
		dash.box(Vector3(-.26,.202,-.611),Vector3(.208,.062,.009),"617888")
		dash.rod(Vector3(-.26,.237,-.63),Vector3(-.26,.38,-.5),.016,rubber)
		for x in [-1.1,.39]:
			dash.rod(Vector3(x,-.35,-1.04),Vector3(x,.37,-.21),.078,rubber)
			dash.box(Vector3(x,-.47,.06),Vector3(.08,.32,1.94),rubber)
		dash.box(Vector3(-.36,.402,-.144),Vector3(1.64,.088,1.12),"45494c")
		control.piece("ring",Vector3.ZERO,Vector3(.375,.305,.375),rubber,Basis(Vector3.RIGHT,1.32))
		for d in [Vector3.RIGHT,Vector3.LEFT,Vector3.DOWN]:
			control.rod(Vector3.ZERO,d*.18,.05,"414854")
		control.piece("ball",Vector3.ZERO,Vector3(.164,.131,.09),"30383d")
		control.box(Vector3(0,0,.048),Vector3(.056,.019,.01),"bdd3e0")
	else:
		control.rod(Vector3(-.345,0,0),Vector3(.345,0,0),.029,trim)
		control.rod(Vector3.ZERO,Vector3(0,-.2,.075),.046,rubber)
		if kind==2:
			dash.piece("ball",Vector3(0,-.56,-.32),Vector3(.47,.35,.68),"ac3030")
			dash.piece("bar",Vector3(0,-.378,-.34),Vector3(.095,.013,.095),trim)
	var screen = Vector3(0,-.194,-.71) if wheel else Vector3(0,-.288,-.63)
	dash.box(screen,Vector3(.196,.105,.059),rubber)
	dash.box(screen+Vector3(0,0,.03),Vector3(.167,.075,.005),"12323b")
	for side in [-1.,1.]:
		var hand = Vector3((.179 if wheel else .30)*side,.024,0)
		if not wheel:
			control.rod(hand+Vector3(-.065,0,0),hand+Vector3(.065,0,0),.047,rubber)
			control.rod(hand+Vector3(-.1*side,0,0),hand+Vector3(.047*side,.03,-.069),.012,trim)
			if kind==2:
				control.rod(hand,hand+Vector3(side*.106,.164,-.09),.017,trim)
				control.piece("ball",hand+Vector3(side*.12,.198,-.09),Vector3(.15,.082,.025),"819dae")
		control.rod(hand+Vector3(side*.13,-.23,.39),hand+Vector3(0,-.015,.042),.1,"304555")
		control.piece("ball",hand,Vector3(.096,.086,.121),"b77e58")
		for digit in 4:
			control.piece("ball",hand+Vector3(side*(digit-1.5)*.021,.027,-.031),Vector3(.025,.06,.06),"d29a75")
	var steering = control.finish(view)
	steering.name = "controls"
	steering.position = origin
	dash.finish(view)
	var text = Label3D.new()
	text.name = "dial"
	text.font_size = 46
	text.outline_size = 0
	text.pixel_size = .0011
	text.modulate = Color("6cffe2")
	text.position = screen+Vector3(0,0,.036)
	view.add_child(text)
	return view
