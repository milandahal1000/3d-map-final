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
const LIMIT := 64
const RANGE := 235.

# Each row of traffic.bin is (east, south, speed in m/s, next row).
const Store = preload("res://tile_store.gd")
var lanes = Store.Graph.new("traffic")
var drivers = Store.new("drivers")
var on_bridge = FileAccess.get_file_as_bytes("res://map/traffic_decks.bin")
var sources := {}
var stops := {}
var kerbs := {}
var stop_batch = MultiMesh.new()
var stop_poses: Array[Transform3D] = []
var stop_center := Vector2.INF
var vehicles: Array[Driver] = []
var batches: Array[MultiMesh] = []
var surface := ShaderMaterial.new()
@onready var signals = preload("res://signals.gd").new()
var rng := RandomNumberGenerator.new()
var last := Vector2.INF
var refill := 0.
var think := 0.


class Driver:
	var kind: int
	var paint: Color
	var point: Vector2
	var forward: Vector2
	var lane: int
	var speed: float
	var target: float
	var clearance: float
	var approach := {}
	var bars: Array[Vector2] = []
	var travelled := 0.
	# Signal look-ahead periodically resets travelled. Keep rolling phase
	# independent so crossing a lane boundary cannot reset a visible wheel.
	var turns := 0.
	var stop_at := INF
	var pace: float
	var stopped := 0.
	var pickup := -1
	var pickup_at := INF
	var served := -1
	var dwell := 0.

	func hit():
		speed = 0.
		target = 0.
		stop_at = 0.
		stopped = 4.


func _ready():
	surface.shader = preload("res://traffic.gdshader")
	for scene in MODELS:
		var model = scene.instantiate()
		var mesh = MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_custom_data = true
		mesh.use_colors = true
		mesh.mesh = model.get_child(0).mesh
		model.free()
		mesh.instance_count = LIMIT
		for i in LIMIT:
			mesh.set_instance_color(i, Color.WHITE)
		mesh.visible_instance_count = 0
		var batch = MultiMeshInstance3D.new()
		batch.multimesh = mesh
		batch.material_override = surface
		if CABINS.has(batches.size()):
			batch.set_instance_shader_parameter("cabin", CABINS[batches.size()])
		add_child(batch)
		batches.append(mesh)
	rng.seed = 2071
	add_child(signals)
	signals.setup()
	for stop in JSON.parse_string(FileAccess.get_file_as_string("res://map/transit_stops.json")):
		stops[int(stop.lane)] = stop.back
	add_stop_markers()


func add_stop_markers():
	# Bake the bus pictogram once and place it on the left kerb of each lane.
	var sign = SurfaceTool.new()
	sign.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box = BoxMesh.new().get_mesh_arrays()
	var block = func(p: Vector3, size: Vector3, color: Color):
		for i in box[Mesh.ARRAY_INDEX]:
			sign.set_normal(box[Mesh.ARRAY_NORMAL][i])
			sign.set_color(color)
			sign.add_vertex(p + box[Mesh.ARRAY_VERTEX][i] * size)
	var blue = Color("235995")
	block.call(Vector3(0, 1.32, 0), Vector3(.078, 2.64, .078), Color("596164"))
	block.call(Vector3(0, 2.43, 0), Vector3(.66, .78, .108), blue)
	block.call(Vector3(0, 2.45, 0), Vector3(.45, .46, .118), Color.WHITE)
	block.call(Vector3(0, 2.49, 0), Vector3(.35, .2, .128), blue)
	for side in [-1, 1]:
		block.call(Vector3(side * .13, 2.3, 0), Vector3(.064, .057, .128), blue)
		block.call(Vector3(side * .14, 2.18, 0), Vector3(.08, .088, .118), Color.WHITE)
	var material = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	sign.set_material(material)
	var post = MultiMeshInstance3D.new()
	stop_batch.transform_format = MultiMesh.TRANSFORM_3D
	stop_batch.mesh = sign.commit()
	stop_batch.instance_count = stops.size()
	stop_batch.visible_instance_count = 0
	post.multimesh = stop_batch
	add_child(post)
	for lane in stops:
		var row = lanes.row(lane)
		var end = destination(lane)
		var dir = Vector2(row.x, row.y).direction_to(end)
		var setback = 4.1 if row.z >= 10. else 2.45 if row.z >= 8. else 1.94
		var p = end - dir * stops[lane] + dir.orthogonal() * setback
		kerbs[lane] = [p, -dir.orthogonal()]
		var origin = Vector3(p.x, get_parent().height_at(p.x, p.y, true), p.y)
		stop_poses.append(Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.y)), origin))


func update_stops(here: Vector2):
	if here.distance_squared_to(stop_center) < 100.:
		return
	stop_center = here
	var count = 0
	for pose in stop_poses:
		if Vector2(pose.origin.x, pose.origin.z).distance_squared_to(here) <= 155. * 155.:
			stop_batch.set_instance_transform(count, pose)
			count += 1
	stop_batch.visible_instance_count = count


static func in_view(planes: Array, center: Vector3, radius: float) -> bool:
	for plane in planes:
		if plane.distance_to(center) > radius:
			return false
	return true


func destination(lane: int) -> Vector2:
	var row = lanes.row(int(lanes.row(lane).w))
	return Vector2(row.x, row.y)


func bus_corridor(lane: int, pos: Vector2) -> bool:
	# Start long vehicles on main roads with room to straighten out.
	var distance := 0.
	var previous = pos.direction_to(destination(lane))
	while distance < 100.:
		if lanes.row(lane).z < 8.:
			return false
		var end = destination(lane)
		var direction = pos.direction_to(end)
		if direction.dot(previous) < .84:
			return false
		distance += pos.distance_to(end)
		previous = direction
		pos = end
		lane = int(lanes.row(lane).w)
	return true


func spawn(here: Vector2, reset: bool):
	if vehicles.size() >= LIMIT:
		return
	var tile = Vector2i((here / RANGE).floor())
	drivers.window(tile, 1, sources, false)
	var candidates := []
	for z in range(-1, 2):
		for x in range(-1, 2):
			for spot in sources.get(tile + Vector2i(x, z), []):
				var d = here.distance_to(Vector2(spot.x, spot.y))
				if d < RANGE and d > (7. if reset else RANGE - 55.):
					candidates.append(spot)
	# Fill the nearest streets first after a map jump.
	if reset:
		candidates.sort_custom(func(a, b):
			return here.distance_squared_to(Vector2(a.x, a.y)) < here.distance_squared_to(Vector2(b.x, b.y)))
	for spot in candidates:
		if vehicles.size() >= LIMIT:
			break
		var pos = Vector2(spot.x, spot.y)
		var lane = int(spot.z)
		var speed = lanes.row(lane).z
		var dir = pos.direction_to(destination(lane))
		if not reset and here.distance_to(last) < 5. and dir.dot(here - pos) <= 0.:
			continue
		var gap = 65. if speed == 4. else 22. if speed < 9. else 14.
		var bus = speed >= 8. and rng.randf() < .18 and bus_corridor(lane, pos)
		var clear = true
		for other in vehicles:
			var spacing = gap if other.forward.dot(dir) > .6 else 6.
			if bus or other.kind == BUS:
				spacing = maxf(spacing, 10.)
			if pos.distance_to(other.point) < spacing:
				clear = false
				break
		if not clear:
			continue
		var car = Driver.new()
		var options = TWO_WHEELERS if speed == 4. else FLEET
		car.kind = BUS if bus else options[rng.randi() % options.size()]
		car.paint = Color(PAINT[rng.randi() % PAINT.size()])
		car.point = pos
		car.forward = dir
		car.lane = lane
		car.pace = rng.randf_range(.84, 1.)
		car.speed = speed * car.pace
		car.clearance = INF
		car.target = car.speed
		vehicles.append(car)
		think = 0.


# Test the nearest point on the oriented body. A rider already touching a
# bumper must be able to reverse away without triggering a second impact.
func contact(at: Vector3, radius: float, motion: Vector2):
	var center = Vector2(at.x, at.z)
	for car in vehicles:
		var offset = center - car.point
		var length = HALF_LENGTH[car.kind]
		var width = HALF_WIDTH[car.kind]
		if offset.length_squared() > (length + width + radius) ** 2:
			continue
		var side = car.forward.orthogonal()
		var nearest = car.forward * clampf(offset.dot(car.forward), -length, length)
		nearest += side * clampf(offset.dot(side), -width, width)
		var normal = offset - nearest
		if normal.length_squared() > radius * radius or absf(road_height(car, car.point) - at.y) > 2.5:
			continue
		var relative = motion - car.forward * car.speed
		if not motion or normal.dot(relative) <= 0.:
			return car
	return null


func look_ahead(car: Driver):
	# Distance to each upcoming merge, measured along the route.
	car.approach.clear()
	car.bars.clear()
	car.pickup = -1
	car.pickup_at = INF
	if car.served != car.lane:
		car.served = -1
	car.travelled = 0.
	var start = car.point
	var lane = car.lane
	var distance = 0.
	while distance < 24.:
		var next_lane = int(lanes.row(lane).w)
		var next = lanes.row(next_lane)
		var end = Vector2(next.x, next.y)
		distance += start.distance_to(end)
		if car.kind in TRANSIT and stops.has(lane) and car.served != lane and car.pickup == -1:
			var gap = distance - stops[lane]
			if gap >= -.01:
				car.pickup = lane
				car.pickup_at = maxf(0., gap)
		if signals.stops.has(lane):
			var bar = signals.stops[lane]
			car.bars.append(Vector2(distance - bar.x - HALF_LENGTH[car.kind], bar.y))
		lane = next_lane
		if car.approach.has(lane):
			break
		car.approach[lane] = distance
		start = end
	car.stop_at = 0. if car.stopped > 0. or car.dwell > 0. else minf(car.pickup_at, signal_room(car))


func signal_room(car: Driver) -> float:
	for bar in car.bars:
		var remaining = bar.x - car.travelled
		if signals.must_stop(bar.y, remaining, car.speed):
			return maxf(0., remaining - .65)
	return INF


func cruise(car: Driver, walkers: PackedVector3Array) -> float:
	var speed = lanes.row(car.lane).z * car.pace
	car.clearance = INF
	# Look along the next bend as well as the current straight, including merging traffic.
	var start = car.point
	var nearby: Array[Driver] = []
	for other in vehicles:
		if other != car and car.point.distance_squared_to(other.point) < 400.:
			if on_bridge[car.lane] == on_bridge[other.lane] or absf(
					road_height(car, car.point) - road_height(other, other.point)) < 3.:
				nearby.append(other)
	var pedestrians: Array[Vector2] = []
	var height = INF
	for feet in walkers:
		var p = Vector2(feet.x, feet.z)
		if p.distance_squared_to(car.point) < 400.:
			if height == INF:
				height = road_height(car, car.point)
			if absf(feet.y - height) < 3.:
				pedestrians.append(p)
	var distance = 0.
	for lane in car.approach:
		var row = lanes.row(lane)
		var end = Vector2(row.x, row.y)
		var dir = start.direction_to(end)
		var length = start.distance_to(end)
		# Slow down before entering a lower-speed road.
		var next_speed = row.z * car.pace
		speed = minf(speed, sqrt(next_speed * next_speed + 10. * car.approach[lane]))
		if dir.dot(car.forward) < .8:
			speed = minf(speed, sqrt(10. + 8. * distance))
		for p in pedestrians:
			var offset = p - start
			var ahead = offset.dot(dir)
			if ahead >= 0. and ahead <= length and absf(offset.cross(dir)) < HALF_WIDTH[car.kind] + .45:
				car.clearance = minf(car.clearance, distance + ahead - HALF_LENGTH[car.kind] - 1.2)
		for other in nearby:
			# A driver waiting behind a red light cannot claim the merge or crossing beyond it.
			var reach = other.stop_at + HALF_LENGTH[other.kind] + HALF_WIDTH[car.kind]
			if lane in other.approach and other.approach[lane] < minf(car.approach[lane], reach):
				car.clearance = minf(car.clearance, car.approach[lane] - HALF_LENGTH[car.kind] - 2.)
			var offset = other.point - start
			var ahead = offset.dot(dir)
			var alignment = dir.dot(other.forward)
			if ahead < 0. or ahead > length + 1. or alignment < -.98:
				continue
			var side = absf(offset.cross(dir))
			var gap = distance + ahead - HALF_LENGTH[car.kind]
			if alignment > .65 and side < HALF_WIDTH[car.kind] + HALF_WIDTH[other.kind] + .12:
				car.clearance = minf(car.clearance, gap - HALF_LENGTH[other.kind] - 1.2)
			elif alignment <= .65:
				# At crossings the closer driver goes first.
				var cross = dir.cross(other.forward)
				var ours = offset.cross(other.forward) / cross
				var theirs = offset.cross(dir) / cross
				var yield_to_other = theirs < distance + ours
				if is_equal_approx(theirs, distance + ours):
					yield_to_other = other.lane < car.lane
				if (ours > 0. and ours < length + 1. and theirs < reach and yield_to_other
						and theirs > -HALF_LENGTH[other.kind] - 1.):
					car.clearance = minf(car.clearance, distance + ours - HALF_LENGTH[car.kind] - 2.)
		distance += length
		start = end
	# Brake to a full stop within the available gap, including behind a queue.
	return minf(speed, sqrt(9. * maxf(0., car.clearance)))


func advance(delta: float, focus: Vector3, walk: bool):
	signals.advance(delta)
	var here = Vector2(focus.x, focus.z)
	var reset = here.distance_to(last) > 80.
	if reset:
		vehicles.clear()
	refill -= delta
	if reset or refill <= 0. or here.distance_to(last) > 25.:
		spawn(here, reset)
		last = here
		refill = 1.
	think -= delta
	if reset or think <= 0.:
		think = .10
		var walkers = PackedVector3Array()
		for person in get_parent().crowd.walkers:
			if person.active:
				walkers.append(person.actor.position)
		for car in vehicles:
			look_ahead(car)
		for car in vehicles:
			car.target = 0. if car.stopped > 0. else cruise(car, walkers)
	for i in range(vehicles.size() - 1, -1, -1):
		var car = vehicles[i]
		var offset = here - car.point
		if offset.length_squared() > (RANGE + 25.) ** 2:
			vehicles.remove_at(i)
			continue
		var row = lanes.row(car.lane)
		var target = minf(car.target, row.z)
		if car.stopped > 0.:
			car.stopped = maxf(0., car.stopped - delta)
			target = 0.
		var room = car.clearance
		# Pickup distance and stop-bar distance both use the current lane
		# chain. Serve once, then recheck the light and queue before leaving.
		if car.pickup >= 0:
			var left = maxf(0., car.pickup_at - car.travelled)
			room = minf(room, left)
			target = minf(target, sqrt(8. * left))
			if left < .025 and car.speed < .5 and not car.stopped:
				car.served = car.pickup
				car.pickup = -1
				car.dwell = 4. if car.kind == BUS else 2.5
		if car.dwell > 0.:
			car.dwell = maxf(0., car.dwell - delta)
			target = 0.
			room = 0.
		# Route geometry is cached at 10 Hz, but the light can change on any physics tick.
		var stop = signal_room(car)
		if stop < room:
			room = stop
			target = minf(target, sqrt(10. * stop))
		var ahead = offset.dot(car.forward)
		if (walk and ahead > 0. and absf(offset.cross(car.forward)) < HALF_WIDTH[car.kind] + .75
				and absf(focus.y - road_height(car, here)) < 3.):
			var gap = ahead - HALF_LENGTH[car.kind] - 1.5
			room = minf(room, gap)
			target = minf(target, sqrt(9. * maxf(0., gap)))
		car.speed = move_toward(car.speed, target, (6. if target < car.speed else 2.3) * delta)
		car.speed = minf(minf(car.speed, row.z), maxf(0., room) / delta)
		var travel = car.speed * delta
		car.turns = fposmod(car.turns + travel / (TAU * WHEEL_RADIUS[car.kind]), 1.)
		car.clearance -= travel
		car.travelled += travel
		var next = lanes.row(int(row.w))
		var goal = Vector2(next.x, next.y)
		while travel >= car.point.distance_to(goal):
			travel -= car.point.distance_to(goal)
			car.point = goal
			car.lane = int(row.w)
			row = next
			car.speed = minf(car.speed, row.z)
			next = lanes.row(int(row.w))
			goal = Vector2(next.x, next.y)
		car.point = car.point.move_toward(goal, travel)
		car.forward = car.forward.slerp(car.point.direction_to(goal), 1. - exp(-13. * delta))
		car.paint.a = 1. if target < car.speed - .2 or car.speed < .3 else 0.


# Several physics steps can precede a single frame. Sample the suspension
# and upload the newest poses only once, after all drivers have moved.
func present(focus: Vector3):
	var camera = get_viewport().get_camera_3d()
	var here = Vector2(focus.x, focus.z)
	update_stops(here)
	var planes = camera.get_frustum() if camera else []
	var counts = PackedInt32Array()
	counts.resize(batches.size())
	for car in vehicles:
		var offset = here - car.point
		# Keep off-screen drivers moving. Batch only those in view or close enough to cast shadows.
		if camera and offset.length_squared() > 1600.:
			var y = road_height(car, car.point)
			var point = Vector3(car.point.x, y + 1., car.point.y)
			# Keep the back of a bus visible even when its centre is off-screen.
			if not in_view(planes, point, HALF_LENGTH[car.kind] + 1.):
				continue
		var k = car.kind
		var batch = batches[k]
		batch.set_instance_custom_data(counts[k], car.paint)
		# Vertex alpha carries rolling phase. Custom alpha remains the brake light.
		batch.set_instance_color(counts[k], Color(1., 1., 1., car.turns))
		var pose = road_pose(car)
		batch.set_instance_transform(counts[k], pose)
		get_parent().contacts.vehicle(pose, k, car.paint.a, offset.length_squared())
		counts[k] += 1
	for i in batches.size():
		batches[i].visible_instance_count = counts[i]


func road_height(car: Driver, point: Vector2) -> float:
	return get_parent().height_at(point.x, point.y, not on_bridge[car.lane])


func road_pose(car: Driver) -> Transform3D:
	# Fit the wheelbase to the same terrain triangles used by the walker.
	var axle = AXLE[car.kind]
	var nose = car.point + car.forward * axle
	var tail = car.point - car.forward * axle
	var front = road_height(car, nose)
	var rear = road_height(car, tail)
	var up = (front + rear) * .5
	var side = Vector2(-car.forward.y, car.forward.x)
	var edge = car.point + side
	var slope = road_height(car, edge) - up
	var right = Vector3(side.x, slope, side.y)
	var back = Vector3(-car.forward.x, (rear - front) / (2. * axle), -car.forward.y)
	var basis = Basis(right, back.cross(right), back).orthonormalized()
	return Transform3D(basis, Vector3(car.point.x, up + .01, car.point.y))
