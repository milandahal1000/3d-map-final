extends Node3D

# Spoken lines stay in English in both subtitle languages.
const LINES = {
	"Hey! That's my ride!": [preload("res://audio/theft_m3.wav"), preload("res://audio/theft_f3.wav")],
	"Hello!": [preload("res://audio/hello_m3.wav"), preload("res://audio/hello_f3.wav")],
	"Slow down!": [preload("res://audio/slow_m3.wav"), preload("res://audio/slow_f3.wav")],
	"Watch out!": [preload("res://audio/careful_m3.wav"), preload("res://audio/careful_f3.wav")],
	"Thanks. Please go slowly.": [preload("res://audio/thanks_m3.wav"), preload("res://audio/thanks_f3.wav")]
}
const STEPS = [preload("res://audio/step0.wav"), preload("res://audio/step1.wav"), preload("res://audio/step2.wav")]
const POOL := 8
var feet: Array[AudioStreamPlayer3D] = []
var voice = AudioStreamPlayer3D.new()
var speaker
var enabled := false
var cursor := 0
var sequence := 0


func setup(crowd, player):
	voice.unit_size = 5.
	voice.max_distance = 31.
	voice.volume_db = -5.
	add_child(voice)
	for i in POOL:
		var sound = AudioStreamPlayer3D.new()
		sound.unit_size = 2.6
		sound.max_distance = 13.
		add_child(sound)
		feet.append(sound)
	crowd.spoken.connect(speak)
	for person in crowd.walkers:
		person.actor.footstep.connect(step.bind(person.actor))
	player.footstep.connect(step.bind(player))


func speak(person, line: String):
	if not enabled or not LINES.has(line):
		return
	var actor = person.actor
	if speaker == person and voice.playing and voice.stream in LINES[line]:
		return
	voice.stop()
	speaker = person
	voice.stream = LINES[line][int(actor.appearance % 4 in [1, 3])]
	voice.pitch_scale = .94 + posmod(actor.appearance * 7, 13) * .01
	voice.global_position = mouth(person)
	voice.play()


func mouth(person) -> Vector3:
	var height = 1.52 * person.actor.scale.y
	if person.fall:
		height = lerpf(.45 + person.fall.lift, height, person.fall.rise)
	return person.actor.global_position + Vector3.UP * height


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


func advance(audible: bool):
	if enabled and not audible:
		for sound in feet:
			sound.stop()
	enabled = audible
	if speaker:
		if not enabled or not speaker.active or not voice.playing:
			voice.stop()
			speaker = null
		else:
			voice.global_position = mouth(speaker)
