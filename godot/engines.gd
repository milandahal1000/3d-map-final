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
	if not speaker.playing or speaker.stream!=SOUNDS[kind]:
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



func advance(dt,game,paused):
	if paused or muted:
		for speaker in voices.values():
			silence(speaker)
			spare.append(speaker)
		voices.clear()
		silence(rider)
		return
	var active = game.fleet.active
	if active and active.kind>1:
		var speed = absf(active.speed)
		var revs = .8+speed*.035
		if active.kind==3:
			revs -= floor(speed/8.)*.14
		var model = active.traffic_kind
		if model<0:
			model = Traffic.BIKE if active.kind==2 else Traffic.HATCHBACK
		motor(rider,model,game.player.position,revs,speed,game.rain,dt)
	else:
		silence(rider)
	var cars = game.traffic.vehicles
	for v in voices.keys():
		if not v in cars or v.point.distance_to(game.here)>RANGE:
			silence(voices[v])
			spare.append(voices[v])
			voices.erase(v)
	for v in cars:
		if v.point.distance_to(game.here)>RANGE:
			continue
		if not voices.has(v):
			if spare.is_empty():
				continue
			voices[v] = spare.pop_back()
		motor(voices[v],v.kind,game.tiles.point(v.point),.72+v.speed*.059,v.speed,game.rain,dt)
