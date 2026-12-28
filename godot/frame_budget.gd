extends RefCounted

const SCALES = [75, 85, 90, 100]
const AUTO = 4
const NATIVE = 3
const WINDOW = 24

var level := NATIVE
var frames := 0
var elapsed := 0.
var late := 0
var fast_windows := 0
var stalls := 0
var last_usec := 0


func reset():
	level = NATIVE
	frames = 0
	elapsed = 0.
	late = 0
	fast_windows = 0
	stalls = 0
	last_usec = 0


func update(view: Viewport, paused: bool):
	if paused:
		reset()
	else:
		var now = Time.get_ticks_usec()
		if last_usec:
			sample((now - last_usec) * .001)
		last_usec = now
	var scale = SCALES[level] * .01
	if not is_equal_approx(view.scaling_3d_scale, scale):
		view.scaling_3d_scale = scale


func sample(ms: float):
	# Ignore isolated scene loads. A sustained run below 8 FPS previously
	# discarded every sample, leaving Auto stuck at native resolution.
	if ms > 120.:
		stalls += 1
		if stalls == 3:
			level = maxi(0, level - 2)
			stalls = 0
			frames = 0
			elapsed = 0.
			late = 0
			fast_windows = 0
		return
	stalls = 0
	elapsed += ms
	frames += 1
	if ms > 33.334:
		late += 1
	if frames < WINDOW:
		return
	var mean = elapsed / frames
	# Leave headroom for tile uploads and the more expensive traffic updates.
	if mean > 27. or late >= 3:
		level = maxi(0, level - (2 if mean > 38. else 1))
		fast_windows = 0
	elif mean < 20. and late == 0:
		fast_windows += 1
		if fast_windows == 5:
			level = mini(NATIVE, level + 1)
			fast_windows = 0
	else:
		fast_windows = 0
	frames = 0
	elapsed = 0.
	late = 0
