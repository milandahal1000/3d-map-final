extends Node3D

const Traffic = preload("res://traffic.gd")
const SOUNDS = [
	preload("res://audio/hatchback.wav"),
	preload("res://audio/taxi.wav"),
	preload("res://audio/microbus.wav"),
	preload("res://audio/motorbike.wav"),
	preload("res://audio/hatchback.wav"),
	preload("res://audio/microbus.wav"),
	preload("res://audio/motorbike.wav"),
	preload("res://audio/city_bus.wav"),
	preload("res://audio/safa_tempo.wav"),
]
const TYRES = preload("res://audio/tyres.wav")
const LIMIT := 10
const RANGE := 58.
var muted := false
var voices := {}
var spare: Array[AudioStreamPlayer3D] = []
var rider: AudioStreamPlayer3D


func _ready():
	for i in LIMIT + 1:
		var speaker = AudioStreamPlayer3D.new()
		speaker.unit_size = 6.
		speaker.max_distance = RANGE
		var tread = AudioStreamPlayer3D.new()
		tread.stream = TYRES
		tread.unit_size = 5.
		tread.max_distance = RANGE
		tread.position.y = -.43
		speaker.add_child(tread)
		add_child(speaker)
		spare.append(speaker)
	rider = spare.pop_back()


func silence(speaker: AudioStreamPlayer3D):
	speaker.stop()
	speaker.get_child(0).stop()


func motor(speaker: AudioStreamPlayer3D, kind: int, point: Vector3, revs: float, speed: float, rain: float, delta: float):
	speaker.global_position = point + Vector3.UP * .55
	speaker.volume_db = -17. + 4. * revs
	if not speaker.playing:
		speaker.stream = SOUNDS[kind]
		speaker.pitch_scale = revs
		# Offset identical engines so their exhaust pulses don't line up.
		speaker.play(fposmod(speaker.get_index() * .37, speaker.stream.get_length()))
	else:
		speaker.pitch_scale = move_toward(speaker.pitch_scale, revs, delta * 3.)
	var tread = speaker.get_child(0)
	if speed < .5:
		tread.stop()
		return
	var wheels = 1.
	if kind in [Traffic.BIKE, Traffic.SCOOTER]:
		wheels = .55
	elif kind in [Traffic.MICROBUS, Traffic.PICKUP, Traffic.BUS]:
		wheels = 1.25
	tread.volume_db = -21. + 7. * rain + linear_to_db(wheels * minf(speed / 10., 1.3))
	tread.pitch_scale = .68 + speed * .044
	if not tread.playing:
		tread.play(fposmod(speaker.get_index() * .47, TYRES.get_length()))


func advance(delta: float, city, walker, paused: bool, rain := 0.):
	var camera = get_viewport().get_camera_3d()
	var audible = camera and not muted and not paused
	if audible and walker.bike.visible:
		var revs = .48 + .098 * absf(walker.bike.speed)
		motor(rider, city.traffic.BIKE, walker.position, revs, absf(walker.bike.speed), rain, delta)
	elif rider.playing:
		silence(rider)

	var nearby = []
	if audible:
		var eye = camera.global_position
		var here = Vector2(eye.x, eye.z)
		for car in city.traffic.vehicles:
			if car.point.distance_squared_to(here) < RANGE * RANGE:
				nearby.append(car)
		if nearby.size() > LIMIT:
			nearby.sort_custom(func(a, b):
				return a.point.distance_squared_to(here) < b.point.distance_squared_to(here))
			nearby.resize(LIMIT)
	# Keep each engine on the same speaker while drivers pass one another.
	for car in voices.keys():
		if car not in nearby:
			silence(voices[car])
			spare.append(voices[car])
			voices.erase(car)
	for car in nearby:
		if car not in voices:
			voices[car] = spare.pop_back()
		var p = car.point
		var point = Vector3(p.x, city.traffic.road_height(car, p), p.y)
		var revs = (.48 + car.speed * .12) if car.kind == city.traffic.BIKE else (.64 + car.speed * .083)
		match car.kind:
			Traffic.SUV: revs *= .82
			Traffic.PICKUP: revs *= 1.12
			Traffic.SCOOTER: revs = .62 + car.speed * .139
			Traffic.BUS: revs = .69 + car.speed * .062
			Traffic.TEMPO: revs = .39 + car.speed * .139
		motor(voices[car], car.kind, point, revs * car.pace, car.speed, rain, delta)
		if car.kind == Traffic.TEMPO:
			voices[car].volume_db -= 8. * (1. - smoothstep(0., 2., car.speed))
