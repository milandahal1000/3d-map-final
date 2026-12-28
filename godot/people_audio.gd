extends Node3D

const STEPS = [preload("res://audio/step0.wav"), preload("res://audio/step1.wav"), preload("res://audio/step2.wav")]
const POOL := 8
var feet: Array[AudioStreamPlayer3D] = []
var enabled := false
var cursor := 0
var sequence := 0


func setup(crowd, player):
	for i in POOL:
		var sound = AudioStreamPlayer3D.new()
		sound.unit_size = 2.6
		sound.max_distance = 13.
		add_child(sound)
		feet.append(sound)
	for person in crowd.walkers:
		person.actor.footstep.connect(step.bind(person.actor))
	player.footstep.connect(step.bind(player))


func step(speed: float, actor):
	if not enabled:
		return
	var ear = get_viewport().get_camera_3d()
	if not ear or actor.global_position.distance_squared_to(ear.global_position) > 169.:
		return
	var sound = feet[cursor]
	cursor = (cursor + 1) % POOL
	sound.stream = STEPS[sequence % STEPS.size()]
	sequence += 1
	sound.global_position = actor.global_position + Vector3.UP * .08
	sound.pitch_scale = .91 + posmod(5 * actor.appearance + 7 * sequence, 17) * .012
	sound.volume_db = -14. + minf(6., speed * 1.5)
	sound.play()


func set_audible(audible: bool):
	if enabled and not audible:
		for sound in feet:
			sound.stop()
	enabled = audible
