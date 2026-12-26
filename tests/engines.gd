extends SceneTree

var failures := 0
class Traffic:
	const BIKE = 3
	var vehicles = []

	func road_height(_car, _point):
		return 1.


var traffic = Traffic.new()


class Car:
	var point: Vector2
	var kind: int
	var pace := 1.
	var speed := 0.


func check(ok, message):
	if not ok:
		push_error(message)
		failures += 1


func _initialize():
	run.call_deferred()


func run():
	var sound = preload("res://engines.gd").new()
	root.add_child(Camera3D.new())
	root.add_child(sound)
	var walker = {"bike": {"speed": 0., "visible": false}, "position": Vector3.FORWARD}
	for clip in sound.SOUNDS:
		check(clip.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Engine loops")
		check(clip.loop_begin == 0 and clip.loop_end == 71999 and not clip.stereo, "Complete mono loop")
	for i in sound.LIMIT + 2:
		var car = Car.new()
		car.kind = i % sound.SOUNDS.size()
		car.point = Vector2(i * 4., -3.)
		traffic.vehicles.push_front(car)
	sound.advance(.1, self, walker, false)
	await physics_frame
	check(sound.voices.size() == sound.LIMIT and sound.spare.is_empty(), "Limited pool")
	check(not sound.voices.has(traffic.vehicles[0]), "Distant engine culled first")
	var lead = traffic.vehicles.back()
	var voice = sound.voices[lead]
	check(voice.playing and voice.stream == sound.SOUNDS[0], "Local hatchback audible")
	var tread = voice.get_child(0)
	check(not tread.playing and tread.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Quiet tyres at rest")
	var idle = voice.pitch_scale
	lead.speed = 9.
	lead.point.x = 6.
	walker.bike.visible = true
	sound.advance(.1, self, walker, false)
	await physics_frame
	check(voice == sound.voices[lead] and voice.position.x == 6., "Engine follows the same car")
	check(voice.pitch_scale > idle, "Road speed increases pitch")
	check(tread.playing and tread.global_position.y < voice.global_position.y, "Tyres roll at road level")
	var dry = tread.volume_db
	sound.advance(.1, self, walker, false, 1.)
	check(tread.volume_db > dry, "Wet road increases tyre noise")
	check(sound.rider.playing and sound.rider.stream == sound.SOUNDS[3], "Mounted bike audible")
	idle = sound.rider.pitch_scale
	traffic.vehicles.clear()
	walker.bike.speed = -3.
	sound.advance(.1, self, walker, false)
	check(sound.rider.pitch_scale > idle and not voice.playing and not tread.playing, "Reverse revs and old traffic stops")
	walker.bike.visible = false
	sound.advance(.1, self, walker, false)
	check(not sound.rider.playing, "Dismount stops bike")
	walker.bike.visible = true
	traffic.vehicles.append(lead)
	for pause in [true, false]:
		sound.muted = false
		sound.advance(.1, self, walker, false)
		await physics_frame
		sound.muted = not pause
		sound.advance(.1, self, walker, pause)
		check(not sound.rider.playing and sound.voices.is_empty(), "Photo and mute stop all engines")
	# Let the audio thread release its stopped playbacks, even with --fixed-fps.
	OS.delay_msec(125)
	await process_frame
	print("Engine test failures: ", failures)
	quit(int(failures > 0))
