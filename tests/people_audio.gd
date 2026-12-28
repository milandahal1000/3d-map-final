extends SceneTree

var failures := 0


func check(ok, why):
	if not ok:
		push_error(why)
		failures += 1


func _initialize():
	run.call_deferred()


func run():
	var crowd = preload("res://crowd.gd").new()
	var walker = preload("res://walker.gd").new()
	var sound = preload("res://people_audio.gd").new()
	root.add_child(Camera3D.new())
	root.add_child(walker)
	root.add_child(crowd)
	root.add_child(sound)
	sound.setup(crowd, walker.avatar)
	sound.advance(true)
	var friend = crowd.walkers[0]
	friend.active = true
	friend.actor.position.z = -2.
	crowd.interact(walker)
	await physics_frame
	check(crowd.speech == ["Hello!", "नमस्ते!"], "Greeting captions in both languages")
	check(sound.voice.playing and sound.voice.stream in sound.LINES["Hello!"], "English greeting")
	crowd.say(friend, "Slow down!", "बिस्तारै!", 1.45)
	await physics_frame
	check(sound.voice.stream in sound.LINES["Slow down!"], "Warning before impact")
	crowd.hit(friend, Vector2(0, 4))
	await physics_frame
	check(sound.voice.stream in sound.LINES["Watch out!"], "Warning on impact")
	friend.actor.position.x = 3.
	sound.advance(true)
	check(sound.voice.global_position.x == 3., "Voice follows the falling pedestrian")
	crowd.interact(walker)
	await physics_frame
	check(sound.voice.stream in sound.LINES["Thanks. Please go slowly."], "Spoken reply")
	for pair in sound.LINES.values():
		check(pair.size() == 2 and pair[0] != pair[1], "Two distinct voices per line")
		for clip in pair:
			check(clip.get_length() > .3 and clip.loop_mode == 0 and not clip.stereo, "Mono voice clip")
	for i in 60:
		friend.actor.animate(1./60., 1.5, true, 0.)
	check(sound.sequence in [2,3], "Walking cadence")
	var steps = sound.sequence
	friend.actor.position.x = 30.
	for i in 120:
		friend.actor.animate(1./60., 1.5, true, 0.)
		walker.avatar.animate(1./60., 2., false, 0.)
	check(steps == sound.sequence, "No distant or airborne footsteps")
	for i in 240:
		walker.avatar.animate(1./60., 5., true, 0.)
	await physics_frame
	check(sound.sequence > sound.POOL and sound.get_child_count() == sound.POOL + 1, "Bounded step pool")
	check(sound.feet.any(func(s): return s.playing), "Running player audible")
	sound.advance(false)
	check(not sound.voice.playing and not sound.feet.any(func(s): return s.playing), "Pause or mute")
	OS.delay_msec(125)
	print("People sound failures = ", failures)
	quit(int(failures > 0))
