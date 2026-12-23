extends Node3D

const APPEARANCE_SEED := 2
var rig = preload("res://pedestrian_model.gd").new()
var phase := 0.
var breath := 0.
var motion := 0.
var run := 0.
var air := 0.
var landing := 0.
var impact := 0.


func _ready():
	add_child(rig)
	var appearance = APPEARANCE_SEED
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--outfit=") and arg.trim_prefix("--outfit=").is_valid_int():
			appearance = int(arg.trim_prefix("--outfit="))
	rig.set_appearance(appearance)
	animate(0., 0., true, 0.)


func rotate_joint(index: int, angles: Vector3):
	rig.set_bone_pose_rotation(index, Quaternion.from_euler(angles))


func animate(delta: float, speed: float, grounded: bool, vertical_speed: float):
	breath += delta * 2.1
	var blend = 1. - exp(-delta * 14.)
	motion = lerpf(motion, smoothstep(.05, 1.45, speed), blend)
	run = lerpf(run, smoothstep(2., 5., speed), blend)
	# Soften the knees on impact and reach for the ground while descending.
	impact = impact * exp(-delta * 10.) if grounded else smoothstep(1., 5., -vertical_speed)
	landing = lerpf(landing, impact if grounded else 0., 1. - exp(-delta * 24.))
	air = lerpf(air, 0. if grounded else 1., blend)
	var tuck = 0. if grounded else smoothstep(-6., -.5, vertical_speed)
	# Stance occupies just over half a walking cycle and less than a third of a run.
	# Derive cadence from distance travelled so shoes track the ground.
	var duty = lerpf(.52, .28, run)
	var stride = lerpf(72., 79., run)
	phase = fposmod(phase + delta * speed * 100. * duty / stride, 1.)
	var cycle = TAU * (phase - duty * .5)
	var step = motion * (1. - air)
	var lean = sin(cycle) * step
	var bob = (3. - 7. * run) * cos(2. * cycle)
	var height = 91.5 + step * (bob - 3.5 - 6. * run) - landing * 13.
	rig.set_bone_pose_position(rig.hips, Vector3(-1.8 * cos(cycle) * step, height, 0.))
	var chest = Vector3(
		-.045 - .06 * motion - .12 * run - .14 * landing + .014 * sin(breath), -.14 * lean, .029 * lean
	)
	rotate_joint(rig.chest, chest)
	rotate_joint(rig.head, -chest * .8 + Vector3(.018 * sin(breath), 0, 0))
	for i in 2:
		var s = i * 2 - 1
		var t = fposmod(phase + i * .5, 1.)
		# Constant-speed stance, then the foot lifts and swings forward.
		var swing = clampf((t - duty) / (1. - duty), 0., 1.)
		var lift = sin(swing * PI)
		var z = stride * ((t / duty - .5) if t < duty else (.5 - smoothstep(0., 1., swing)))
		var y = 9. + lift * motion * (10. + run * 20.)
		z = lerpf(z * motion, s * (14. + 7. * tuck), air)
		y = lerpf(y, 9. + tuck * (13. + 7. * s + 4. * clampf(vertical_speed * .2, -1., 1.)), air)
		# Equal thigh and shin lengths give a closed-form two-joint solution.
		var down = height - y
		var bend = acos(clampf(Vector2(down, z).length() / (2. * rig.SEGMENT), 0., 1.))
		var angle = atan2(-z, down) + bend
		rotate_joint(rig.legs[i][0], Vector3.RIGHT * angle)
		rotate_joint(rig.legs[i][1], Vector3.RIGHT * (-2. * bend))
		var pitch = 2. * bend - angle - (.47 + .46 * run) * lift * step - (.29 + s * .19) * air * tuck
		rotate_joint(rig.legs[i][2], Vector3.RIGHT * pitch)
		var swing_arm = -.09 - .10 * run - (.34 + .37 * run) * s * lean + .018 * sin(breath)
		rotate_joint(rig.arms[i][0], Vector3(lerpf(swing_arm, -.11 + s * .78, air), 0., s * (.095 + .31 * air + .09 * landing)))
		rotate_joint(rig.arms[i][1], Vector3.RIGHT * lerpf(.32 + .13 * motion + .90 * run, 1.08, air))
