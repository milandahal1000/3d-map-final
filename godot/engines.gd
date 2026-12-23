extends Node3D

const SOUNDS = [
	preload("res://audio/hatchback.wav"),
	preload("res://audio/taxi.wav"),
	preload("res://audio/microbus.wav"),
	preload("res://audio/motorbike.wav")
]
const LIMIT := 6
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
		add_child(speaker)
		spare.append(speaker)
	rider = spare.pop_back()


func motor(speaker: AudioStreamPlayer3D, clip: AudioStreamWAV, point: Vector3, revs: float, delta: float):
	speaker.global_position = point + Vector3.UP * .55
	speaker.volume_db = -17. + 4. * revs
	if not speaker.playing:
		speaker.stream = clip
		speaker.pitch_scale = revs
		# Offset identical engines so their exhaust pulses don't line up.
		speaker.play(speaker.get_index() * .37)
	else:
		speaker.pitch_scale = move_toward(speaker.pitch_scale, revs, delta * 3.)


func advance(delta: float, city, walker, paused: bool):
	var camera = get_viewport().get_camera_3d()
	var audible = camera and not muted and not paused
	if audible and walker.bike.visible:
		var revs = .48 + .098 * absf(walker.bike.speed)
		motor(rider, SOUNDS[city.traffic.BIKE], walker.position, revs, delta)
	elif rider.playing:
		rider.stop()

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
			voices[car].stop()
			spare.append(voices[car])
			voices.erase(car)
	for car in nearby:
		if car not in voices:
			voices[car] = spare.pop_back()
		var p = car.point
		var point = Vector3(p.x, city.height_at(p.x, p.y), p.y)
		var revs = (.48 + car.speed * .12) if car.kind == city.traffic.BIKE else (.64 + car.speed * .083)
		motor(voices[car], SOUNDS[car.kind], point, revs * car.pace, delta)
