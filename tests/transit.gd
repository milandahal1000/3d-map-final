extends SceneTree

class Street extends Node3D:
	var crowd = {"walkers": []}

	func height_at(_x, _z, _lower := false):
		return 0.


var failures := 0
var traffic = preload("res://traffic.gd").new()


func check(ok, message):
	if not ok:
		failures += 1
		push_error(message)


func _initialize():
	run.call_deferred()


func run():
	var city = Street.new()
	root.add_child(city)
	city.add_child(traffic)
	var lane = -1
	var station: Vector2
	var stops = JSON.parse_string(FileAccess.get_file_as_string("res://map/transit_stops.json"))
	check(traffic.stops.size() == stops.size(), "Every stop has its own lane")
	for entry in stops:
		var i = int(entry.lane)
		var row = traffic.lanes.row(i)
		var end = traffic.destination(i)
		var start = Vector2(row.x, row.y)
		var point = Vector2(entry.point[0], entry.point[1])
		check(row.z >= 6. and not traffic.on_bridge[i], "Stop on a through street clear of bridges")
		check(end.move_toward(start, entry.back).distance_to(point) < .005, "Stop follows lane")
		if entry.name == "Kalimati":
			lane = i
			station = point
	check(lane >= 0, "Kalimati stop")
	check(traffic.stop_batch.instance_count == stops.size(), "One sign batch covers every stop")
	traffic.update_stops(station)
	check(traffic.stop_batch.visible_instance_count > 0, "Nearby signs are visible")
	traffic.update_stops(Vector2(60000, 60000))
	check(traffic.stop_batch.visible_instance_count == 0, "Distant signs are culled")
	var dir = station.direction_to(traffic.destination(lane))
	var focus = Vector3(station.x, 0, station.y)
	traffic.last = station
	traffic.refill = 120.
	for kind in [traffic.BUS, traffic.TEMPO, traffic.MICROBUS, traffic.TAXI]:
		var car = traffic.Driver.new()
		car.kind = kind
		car.forward = dir
		car.point = station - dir * 12.
		car.lane = lane
		car.pace = 1.
		car.speed = 6.
		traffic.vehicles.assign([car])
		traffic.think = 0.
		# Place a red light beyond the stop to test the independent constraints.
		traffic.signals.stops[lane] = Vector2(traffic.stops[lane] - 13., 0.)
		traffic.signals.clock = traffic.signals.HALF
		var dwell = 0.
		for tick in 720:
			traffic.advance(1. / 60., focus, false)
			if car.dwell > 0.:
				dwell += 1. / 60.
				check(car.point.distance_to(station) < .05 and car.speed == 0., "Stationary at stop")
		var expected = 4. if kind == traffic.BUS else 0. if kind == traffic.TAXI else 2.5
		check(absf(dwell - expected) < .04, "Pick up once, public transport only")
		var bumper = (car.point - station).dot(dir) + traffic.HALF_LENGTH[kind]
		check(bumper > 12. and bumper < 13. and car.speed == 0., "Wait for green after pickup")
		traffic.signals.clock = 0.
		for tick in 120:
			traffic.advance(1. / 60., focus, false)
		check(car.speed > 2., "Resume after green")
	print(stops.size(), " mapped stops. Transit failures = ", failures)
	quit(failures)
