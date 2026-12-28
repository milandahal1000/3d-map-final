extends Node3D

const MODELS = [
	preload("res://models/traffic/hatchback.glb"),
	preload("res://models/traffic/taxi.glb"),
	preload("res://models/traffic/microbus.glb"),
	preload("res://models/traffic/motorbike.glb"),
	preload("res://models/traffic/suv.glb"),
	preload("res://models/traffic/pickup.glb"),
	preload("res://models/traffic/scooter.glb"),
	preload("res://models/traffic/city_bus.glb"),
	preload("res://models/traffic/safa_tempo.glb"),
]
const NAMES = ["Hatchback", "Taxi", "Microbus", "Motorbike", "SUV", "Pickup", "Scooter", "City bus", "Safa tempo"]
const PAINT = ["2b659d", "993e37", "c2c5c6", "46675d", "d9c9a9", "343741", "a94528",
	"e7e1d8", "477781", "622f4a", "49526b", "cb993a", "4b423a", "83a3ad"]
const HALF_LENGTH = [1.8, 1.8, 2.45, .97, 2.26, 2.26, .84, 4.24, 1.6]
const HALF_WIDTH = [.8, .8, .9, .4, .94, .94, .38, 1.2, .72]
const AXLE = [1.13, 1.13, 1.505, .655, 1.34, 1.34, .61, 2.54, .95]
const WHEEL_RADIUS = [.275, .275, .33, .31, .356, .356, .226, .455, .274]
enum { HATCHBACK, TAXI, MICROBUS, BIKE, SUV, PICKUP, SCOOTER, BUS, TEMPO }
# Glass half-width, sill height, opening height and driver's seat Z in mesh space.
const CABINS = {
	HATCHBACK: Vector4(.68, .9, .435, .02), TAXI: Vector4(.68, .9, .435, .02),
	MICROBUS: Vector4(.8, 1.066, .714, -1.48),
	SUV: Vector4(.81, 1.07, .58, -.31), PICKUP: Vector4(.81, 1.07, .58, -.31),
	BUS: Vector4(1.08, 1.42, 1.19, -3.38), TEMPO: Vector4(.65, .99, .78, -.84)
}
const TWO_WHEELERS = [BIKE, BIKE, SCOOTER]
const FLEET = [HATCHBACK, HATCHBACK, TAXI, MICROBUS, BIKE, BIKE, SUV, PICKUP, SCOOTER, TEMPO]
const TRANSIT = [MICROBUS, BUS, TEMPO]

const Parts = preload("res://shapes.gd")
const LIMIT := 17
var surface = ShaderMaterial.new()
var batches = []
var links := {}
var vehicles := []
var signals := []
var lamps := []
var poles := Node3D.new()
var last := Vector2.INF
var stream_version := -1
var refill := 0.
var clock := 0.
var previous := -1
var think := 0.
var world
var fleet
var serial := 0

class Lane:
	var start: Vector2
	var end: Vector2
	var tangent: Vector2
	var a: Vector2
	var b: Vector2
	var length: float
	var width: float
	var main: bool
	var stop: bool
	var group: int

	func _init(row):
		start = Vector2(row[0],row[1])
		end = Vector2(row[2],row[3])
		tangent = start.direction_to(end)
		length = start.distance_to(end)
		width = row[4]
		main = bool(row[6])
		stop = bool(row[7])
		group = int(absf(tangent.y)>absf(tangent.x))
		var shift = Vector2(tangent.y,-tangent.x)*(0. if row[5] else width*.233)
		a = start+shift
		b = end+shift

class Driver:
	var kind: int
	var lane: Lane
	var point: Vector2
	var forward: Vector2
	var progress := 0.
	var speed := 0.
	var target := 0.
	var phase := 0.
	var stopped := 0.
	var color: Color

	func cab():
		return point-forward*CABINS.get(kind,Vector4.ZERO).w

	func contact(p: Vector2, radius: float):
		var reach = forward*(HALF_LENGTH[kind]-HALF_WIDTH[kind]*.68)
		return Geometry2D.get_closest_point_to_segment(p,point-reach,point+reach).distance_to(p)<HALF_WIDTH[kind]+radius


func _ready():
	add_child(poles)
	surface.shader = preload("res://traffic.gdshader")
	for i in MODELS.size():
		var model = MODELS[i].instantiate()
		var mesh = MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_custom_data = true
		mesh.use_colors = true
		mesh.mesh = model.get_child(0).mesh
		model.free()
		mesh.instance_count = LIMIT
		mesh.visible_instance_count = 0
		var node = MultiMeshInstance3D.new()
		node.multimesh = mesh
		node.material_override = surface
		node.set_instance_shader_parameter("cabin",CABINS.get(i,Vector4.ZERO))
		add_child(node)
		batches.append(mesh)
	for shade in ["ff534e","fbb53b","68fcc7","232d32"]:
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(shade)
		mat.emission_enabled = shade!="232d32"
		mat.emission = Color(shade)
		mat.emission_energy_multiplier = 2.
		lamps.append(mat)


func signal_state(group: int) -> int:
	var t = fposmod(clock+group*15.,30.)
	return 2 if t<11.5 else (1 if t<13.5 else 0)


func rebuild(here):
	for node in poles.get_children():
		node.queue_free()
	signals.clear()
	links.clear()
	last = here
	stream_version = world.revisions
	previous = -1
	var shapes = Parts.new()
	for cell in world.street:
		if (Vector2(cell)*128.+Vector2(64,64)).distance_squared_to(here)>320.*320.:
			continue
		for row in world.street[cell].get("lanes",[]):
			var lane = Lane.new(row)
			if not links.has(lane.start):
				links[lane.start] = []
			links[lane.start].append(lane)
			if lane.stop and lane.length>7. and lane.end.distance_to(here)<140.:
				make_signal(lane,shapes)
	if signals:
		shapes.finish(poles)


func make_signal(lane,kit):
	var dir = lane.tangent
	var crossroad = lane.end-dir*4.6
	var left = Vector2(dir.y,-dir.x)
	var post = world.point(crossroad+left*(lane.width*.5+.32))
	var basis = Basis(Vector3.UP,atan2(-dir.x,-dir.y))
	kit.rod(post,post+Vector3.UP*3.5,.103,"4c5359")
	kit.box(post+Vector3.UP*3.24,Vector3(.39,1.04,.22),"172029",basis)
	var row = [lane.group]
	for i in 3:
		var lens = MeshInstance3D.new()
		lens.mesh = SphereMesh.new()
		lens.mesh.radial_segments = 8
		lens.mesh.rings = 4
		lens.position = post+basis*Vector3(0,3.55-.305*i,.118)
		lens.scale = Vector3.ONE*.232
		poles.add_child(lens)
		row.append(lens)
	signals.append(row)
	var bar = world.point((lane.b+lane.end)*.5-dir*5.4)
	var width = lane.width if lane.b==lane.end else lane.width*.5
	if lane.b!=lane.end:
		bar = world.point(lane.b-dir*5.4)
	kit.box(bar+Vector3.UP*.027,Vector3(width,.025,.25),"eae7d9",basis)
	if lane.width>=6. and lane.length>10. and (lane.b==lane.end or dir.x+dir.y>0.):
		var count = int(lane.width/.74)
		for i in count:
			var p = crossroad+left*(i-(count-1)*.5)*.74+dir*1.36
			kit.box(world.point(p)+Vector3.UP*.029,Vector3(.36,.022,2.27),"f1eddf",basis)


func spawn_blocked(p):
	for agent in vehicles:
		if agent.point.distance_squared_to(p)<121.:
			return true
	for car in fleet.parked:
		if car.moved and car.at.distance_squared_to(p)<121.:
			return true
	return false


func seed_local(here):
	for lane_set in links.values():
		if vehicles.size()>=LIMIT:
			return
		for lane in lane_set:
			if lane.length<13. or (not lane.main and lane.width<4.):
				continue
			var p = lane.a.lerp(lane.b,.42)
			var dist = p.distance_to(here)
			if dist<13. or dist>95. or spawn_blocked(p):
				continue
			var agent = Driver.new()
			agent.kind = [BUS,TAXI,BIKE,TEMPO,MICROBUS,SUV,HATCHBACK,SCOOTER,PICKUP][serial%9] if lane.main else [BIKE,SCOOTER,HATCHBACK][serial%3]
			agent.color = Color(PAINT[serial%PAINT.size()])
			serial += 1
			agent.lane = lane
			agent.forward = lane.tangent
			agent.point = p
			agent.progress = lane.length*.42
			vehicles.append(agent)
			if vehicles.size()>=LIMIT:
				return


func successor(lane,kind):
	var best = null
	var score = -.7
	for option in links.get(lane.end,[]):
		var dir = lane.tangent.dot(option.tangent)
		if dir>score and (option.width>=4. or kind in [BIKE,SCOOTER]):
			best = option
			score = dir
	return best


func stop_distance(car):
	# Look through short approach segments so buses brake before the bar.
	var lane = car.lane
	var d = lane.length-car.progress
	for i in 10:
		if d>45.:
			break
		var gap = d-HALF_LENGTH[car.kind]-5.65
		if lane.stop and gap>=-.35:
			var state = signal_state(lane.group)
			if state==0 or (state==1 and gap>=car.speed*car.speed/12.):
				return maxf(0.,gap)
		lane = successor(lane,car.kind)
		if not lane:
			break
		d += lane.length
	return INF


func decide(car,here):
	var lane = car.lane
	var limit = 9.6 if lane.main else 5.5
	var room = stop_distance(car)
	for other in vehicles:
		if other==car:
			continue
		var gap = other.point-car.point
		var ahead = gap.dot(car.forward)
		if ahead>0. and ahead<25. and absf(gap.cross(car.forward))<HALF_WIDTH[car.kind]+HALF_WIDTH[other.kind]:
			room = minf(room,ahead-HALF_LENGTH[car.kind]-HALF_LENGTH[other.kind]-1.4)
	# Vehicles left in the street no longer have a lane or an AI driver.
	for other in fleet.parked:
		if not other.moved or other.at.distance_squared_to(car.point)>900.:
			continue
		var gap = other.at-car.point
		var ahead = gap.dot(car.forward)
		var along = other.direction()*(other.half_length()-other.half_width())
		var lane_width = HALF_WIDTH[car.kind]+other.half_width()+absf(along.cross(car.forward))
		if ahead>0. and absf(gap.cross(car.forward))<lane_width:
			room = minf(room,ahead-HALF_LENGTH[car.kind]-other.half_width()-absf(along.dot(car.forward))-1.4)
	var player = here-car.point
	if player.dot(car.forward)>0. and absf(player.cross(car.forward))<HALF_WIDTH[car.kind]+.7:
		room = minf(room,player.dot(car.forward)-HALF_LENGTH[car.kind]-2.7)
	car.target = minf(limit,sqrt(maxf(0.,room)*7.))


func advance(dt,here):
	clock += dt
	if here.distance_to(last)>45. or (world.revisions!=stream_version and refill<=0.):
		rebuild(here)
	if int(clock*2.)!=previous:
		previous = int(clock*2.)
		for row in signals:
			var state = signal_state(row[0])
			for i in 3:
				row[i+1].material_override = lamps[i if state==i else 3]
	refill -= dt
	think -= dt
	if refill<=0.:
		seed_local(here)
		refill = .9
	for i in range(vehicles.size()-1,-1,-1):
		var car = vehicles[i]
		if car.point.distance_to(here)>145.:
			vehicles.remove_at(i)
			continue
		if think<=0.:
			decide(car,here)
		car.stopped = maxf(car.stopped-dt,0.)
		car.speed = 0. if car.stopped else move_toward(car.speed,car.target,(6. if car.target<car.speed else 2.5)*dt)
		var advance_by = car.speed*dt
		if car.speed>0. and car.lane.length-car.progress<25.:
			var stop = stop_distance(car)
			if advance_by>stop:
				advance_by = stop
				car.speed = 0.
		car.progress += advance_by
		car.phase += advance_by/WHEEL_RADIUS[car.kind]
		if car.progress>=car.lane.length:
			var best = successor(car.lane,car.kind)
			if not best:
				vehicles.remove_at(i)
				continue
			car.progress -= car.lane.length
			car.lane = best
		car.point = car.point.move_toward(car.lane.a+car.lane.tangent*car.progress,dt*maxf(2.,car.speed*1.16))
		car.forward = car.forward.slerp(car.lane.tangent,minf(dt*6.,1.)).normalized()
	if think<=0.:
		think = .14


func draw_cars():
	var counts = [0,0,0,0,0,0,0,0,0]
	for car in vehicles:
		var k = car.kind
		var j = counts[k]
		var m = batches[k]
		var axis = Basis(Vector3.UP,atan2(-car.forward.x,-car.forward.y))
		var rear = world.ground(car.point-car.forward*AXLE[k])
		var front = world.ground(car.point+car.forward*AXLE[k])
		axis = axis*Basis(Vector3.RIGHT,atan2(front-rear,AXLE[k]*2.))
		m.set_instance_transform(j,Transform3D(axis,world.point(car.point)))
		m.set_instance_color(j,Color(1,1,1,fposmod(car.phase/TAU,1.)))
		var c = car.color
		c.a = float(car.target<car.speed or car.stopped>0.)
		m.set_instance_custom_data(j,c)
		counts[k] += 1
	for i in batches.size():
		batches[i].visible_instance_count = counts[i]
