extends Node3D

signal footstep(speed: float)

const APPEARANCE_SEED := 2
const BLEND_TIME := .14
const TAKEOFF_TIME := .10
const MIN_FALL_TIME := .13
const LAND_TIME := .20

enum State { IDLE, WALK, RUN, JUMP_START, AIRBORNE, FALL, LAND, RIDE, KNOCKED_DOWN }

var state := State.IDLE
var state_time := 0.
var rig = preload("res://pedestrian_model.gd").new()
var appearance := -1
var outfit: Mesh
var phase := 0.
var breath := 0.
var blink_in := 0.
var blink_period := 0.
var motion := 0.
var run := 0.
var air := 0.
var rise := 0.
var tuck := 0.
var lead := 1.
var greeting := 0.
var stride_scale := 1.
var arm_scale := 1.
var posture := 0.
var gaze := 0.


func _ready():
	add_child(rig)
	if appearance < 0:
		appearance = APPEARANCE_SEED
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--outfit=") and arg.trim_prefix("--outfit=").is_valid_int():
				appearance = int(arg.trim_prefix("--outfit="))
	if outfit:
		rig.wear_baked(outfit)
		stride_scale = .85 + posmod(appearance * 5, 9) * .02
		arm_scale = .72 + posmod(appearance * 3, 11) * .053
		posture = (posmod(appearance * 7, 12) - 5) * .011
	else:
		rig.set_appearance(appearance)
	blink_period = 3. + posmod(appearance * 7, 13) * .19
	blink_in = .7 + posmod(appearance * 5, 17) * .14
	animate(0., 0., true, 0.)


func update_blink(delta: float):
	blink_in -= delta
	if blink_in <= 0.:
		var t = -blink_in
		if t >= .18:
			rig.blink(0.)
			blink_in = blink_period + .52 * sin(breath)
		else:
			rig.blink(smoothstep(0., .065, t) * (1. - smoothstep(.074, .18, t)))


func rotate_joint(index: int, angles: Vector3):
	rig.set_bone_pose_rotation(index, Quaternion.from_euler(angles))


func glance(offset: Vector3, delta: float):
	# Follow a nearby passer-by only within the forward field of view.
	# Use yaw alone so different body scales cannot distort the angle.
	var target = 0.
	var distance_sq = offset.length_squared()
	if distance_sq < 25. and distance_sq > .05 and greeting <= 0.:
		var local = offset.rotated(Vector3.UP, -rotation.y)
		var yaw = atan2(-local.x, -local.z)
		var interest = (1. - smoothstep(6., 25., distance_sq)) * (1. - smoothstep(1.1, 1.75, absf(yaw)))
		target = clampf(yaw, -.73, .73) * interest
	gaze = lerpf(gaze, target, 1. - exp(-6. * delta))


func reset():
	greeting = 0.
	gaze = 0.
	rig.set_bone_pose_rotation(rig.hips, Quaternion.IDENTITY)
	state = State.IDLE
	state_time = 0.
	phase = 0.
	motion = 0.
	run = 0.
	air = 0.
	rise = 0.
	tuck = 0.
	animate(0., 0., true, 0.)


func next_state(speed: float, grounded: bool, vertical_speed: float) -> State:
	if not grounded:
		if vertical_speed <= 0.:
			return State.FALL
		if state == State.AIRBORNE or (state == State.JUMP_START and state_time >= TAKEOFF_TIME):
			return State.AIRBORNE
		return State.JUMP_START
	if state == State.FALL and state_time > MIN_FALL_TIME:
		return State.LAND
	if state == State.LAND and state_time < LAND_TIME:
		return State.LAND
	if speed < .10:
		return State.IDLE
	return State.RUN if speed >= 3.5 else State.WALK


func animate(delta: float, speed: float, grounded: bool, vertical_speed: float):
	var next = next_state(speed, grounded, vertical_speed)
	if next != state:
		state = next
		state_time = 0.
		if state == State.JUMP_START:
			# Lead with the foot that is already forward.
			lead = 1. if phase > .5 else -1.
	state_time += delta
	breath += delta * 2.1
	update_blink(delta)
	var blend = delta / BLEND_TIME
	motion = move_toward(motion, smoothstep(.1, .75, speed), blend)
	run = move_toward(run, smoothstep(2., 5., speed), blend)
	air = move_toward(air, 0. if grounded else 1., blend)
	rise = move_toward(rise, 1. if state in [State.JUMP_START, State.AIRBORNE] else 0., blend)
	tuck = move_toward(tuck, 1. if state == State.AIRBORNE else 0., blend)
	var landing = pow(sin(PI * minf(1., state_time / LAND_TIME)), 2) if state == State.LAND else 0.

	# Advance the stance foot by the distance travelled, then swing it forward.
	var duty = lerpf(.52, .27, run)
	# Shorten slow steps and account for each actor's actual leg scale.
	# A planted foot must move back one world metre per metre walked.
	var stride = lerpf(70. * stride_scale, 72., run) * lerpf(.53, 1., smoothstep(.6, 1.55, speed))
	var old_contact = phase + duty * .5
	var advance = delta * speed * 100. * duty / (stride * scale.z)
	phase = fposmod(phase + advance, 1.)
	# Either heel has just entered stance. Limit catch-up to one audible step.
	if grounded and speed > .2 and floori(2. * old_contact) != floori(2. * (old_contact + advance)):
		footstep.emit(speed)
	var cycle = TAU * phase
	var airborne = smoothstep(0., 1., air)
	var step = motion * (1. - airborne)
	var lean = sin(cycle) * step
	var bob = (3. - 5.7 * run) * cos(2. * cycle)
	var height = 92.3 + step * (bob - 4.6 - 4.1 * run) - landing * (12. - 6. * run)
	var shift = sin(breath * .42 + appearance) * (1. - motion) * (1. - airborne)
	var sway = -1.8 * cos(cycle) * step + 1.16 * shift
	rig.set_bone_pose_position(rig.hips, Vector3(sway, height, landing * 2.))
	var chest = Vector3(-.035 - .06 * motion - .12 * run - .26 * landing + .012 * sin(breath),
		-.14 * lean + .16 * lead * rise, .029 * lean)
	chest += Vector3(posture, .065 * shift + .16 * gaze, .038 * shift) * (1. - airborne)
	rotate_joint(rig.chest, chest)
	var look = Vector3(.018 * sin(breath), .05 * sin(breath * .6) + .94 * gaze, -.06 * gaze)
	rotate_joint(rig.head, -chest * .76 + look)
	for i in 2:
		var s = i * 2 - 1
		var t = fposmod(phase + i * .5 + duty * .5, 1.)
		var swing = clampf((t - duty) / (1. - duty), 0., 1.)
		var lift = pow(sin(swing * PI), 1.6)
		var stride_z = stride * ((t / duty - .5) if t < duty else (.5 - smoothstep(0., 1., swing)))
		# Extend on descent. Keep both soles planted through a stationary landing.
		var z = lerpf(s * 6., stride_z, motion)
		z = lerpf(z, s * 6. + s * lead * (12. * rise + 6. * tuck), airborne) - landing * 2.
		var y = 9. + lift * step * (10. + run * 20.) + air * (rise * 7. + tuck * (17. + s * lead * 6.))
		# Roll from heel strike to toe-off, then bring the toe back up
		# before landing. Keep the contact point fixed as the ankle pivots.
		var roll = .19 * (1. - smoothstep(0., .18, t / duty))
		roll -= .32 * smoothstep(.76, 1., t / duty)
		roll += .51 * smoothstep(.42, 1., swing)
		roll *= step * (1. - run)
		var pivot = 7. if roll > 0. else -19.
		y += pivot * sin(roll) + 9. * (cos(roll) - 1.)
		z += 9. * sin(roll) + pivot * (1. - cos(roll))
		var pitch = roll - (.13 + .72 * run) * lift * step - (.29 + s * lead * .14) * air * tuck
		plant(i, height - y, z, pitch)
		var swing_arm = -.09 + .025 * run - (.34 + .37 * run) * s * lean * arm_scale
		swing_arm += .018 * sin(breath) + .064 * s * shift
		var reach = lerpf(swing_arm, -.10 + s * lead * .88 * rise, air)
		var spread = .095 + .60 * air - .40 * rise + .17 * landing
		rotate_joint(rig.arms[i][0], Vector3(reach - .28 * landing, 0., s * spread))
		var elbow = lerpf(.32 + .13 * motion + .90 * run, .68 + .54 * rise, air)
		rotate_joint(rig.arms[i][1], Vector3.RIGHT * elbow)
	if greeting > 0. and grounded:
		greeting = maxf(greeting - delta, 0.)
		var weight = smoothstep(0., .28, greeting) * (1. - smoothstep(1.12, 1.4, greeting))
		rotate_joint(rig.chest, Vector3(-.20 * weight, 0, 0))
		rotate_joint(rig.head, Vector3(-.18 * weight, 0, 0))
		for i in 2:
			var side = i * 2 - 1
			var target = Vector3(-side * 16.8, -1., -24.)
			reach(rig.arms[i], Vector3(side * 5., -60., -2.).lerp(target, weight),
				Vector3(side * .47, -1., 0.), 31., 32.)


func plant(i: int, down: float, z: float, pitch: float):
	# Equal thigh and shin lengths give a closed-form two-joint solution.
	var bend = acos(clampf(Vector2(down, z).length() / (2. * rig.SEGMENT), 0., 1.))
	var angle = atan2(-z, down) + bend
	rotate_joint(rig.legs[i][0], Vector3.RIGHT * angle)
	rotate_joint(rig.legs[i][1], Vector3.RIGHT * (-2. * bend))
	rotate_joint(rig.legs[i][2], Vector3.RIGHT * (2. * bend - angle + pitch))


func ride(delta: float, speed: float, mount := 0., lift := 0., pedal := INF):
	state = State.RIDE
	breath += delta * 2.1
	update_blink(delta)
	# Match saddle, grips and foot pegs in centimetres.
	var swing = sin(mount * PI)
	var hips = Vector3(-18. * mount, 90 + 9. * swing, 20 - mount * 14.)
	rig.set_bone_pose_position(rig.hips, hips)
	var lean = -.32 - lift * .33 - .055 * smoothstep(2., 12., absf(speed)) + .008 * sin(breath)
	var spine = Quaternion(Vector3.RIGHT, lean)
	rig.set_bone_pose_rotation(rig.chest, spine)
	rotate_joint(rig.head, Vector3(-lean * .85, .025 * sin(breath), 0))
	for i in 2:
		var side = i * 2 - 1
		var shoulder = hips + spine * Vector3(side * 20., 45, 0)
		var grip = Vector3(side * 31.8, 105.6, -39.1)
		reach(rig.arms[i], grip - shoulder, Vector3(side * .65, -1., 0.), 31., 32., spine)
		var ankle = Vector3(side * 22.5, 38.8, 10.8)
		if is_finite(pedal):
			ankle = Vector3(side*15.,44.+side*15.7*cos(pedal),7.+side*15.7*sin(pedal))
		if i == 0:
			# Swing the left boot around the peg and plant it as the bike stops.
			var down = 1. - smoothstep(.1, 2., absf(speed))
			ankle = ankle.lerp(Vector3(-28.5, 9., 15.), down)
			ankle.x -= 14. * down * (1. - down)
		if i == 1 and mount > 0.:
			ankle = ankle.lerp(Vector3(-32, 9, 17), mount)
			ankle += Vector3(0, 70, 42) * swing
		var leg = ankle - hips - Vector3(side * 9., 0, 0)
		reach(rig.legs[i], leg, Vector3(side * .38, 0., -1.), rig.SEGMENT, rig.SEGMENT)


func reach(
	bones: Array, target: Vector3, pole: Vector3, upper: float, lower: float, parent := Quaternion.IDENTITY
):
	# Solve the elbow or knee in the plane of the target and its outward bend.
	var axis = target.normalized()
	var along = (target.length_squared() + upper * upper - lower * lower) / (2. * target.length())
	var bend = sqrt(maxf(0., upper * upper - along * along))
	var joint = axis * along + pole.slide(axis).normalized() * bend
	var first = Quaternion(Vector3.DOWN, joint.normalized())
	var second = Quaternion(Vector3.DOWN, (target - joint).normalized())
	rig.set_bone_pose_rotation(bones[0], parent.inverse() * first)
	rig.set_bone_pose_rotation(bones[1], first.inverse() * second)
	if bones.size() == 3:
		rig.set_bone_pose_rotation(bones[2], second.inverse())


# Rotate around the hips as the feet come up. Keep the spine, hands and head
# clear of the ground, then tuck one knee and sit up before standing.
func fall_pose(time: float, rise_progress: float, lift: float):
	state = State.KNOCKED_DOWN
	var roll = smoothstep(0., .36, time) * (1. - smoothstep(.18, .98, rise_progress))
	var brace = sin(PI * smoothstep(0., .62, time))
	var sit = sin(PI * rise_progress)
	var tilt = roll * 1.51
	var height = 18. * roll + 92.3 * cos(tilt) - 15. * sit
	rig.set_bone_pose_position(rig.hips, Vector3(0, height + lift * 100., 0))
	rotate_joint(rig.hips, Vector3.RIGHT * tilt)
	rotate_joint(rig.chest, Vector3(-.12 * roll - .76 * sit, .16 * sit, .08 * brace))
	rotate_joint(rig.head, Vector3(-.18 * roll - .22 * brace + .31 * sit, .22 * roll, 0))
	for i in 2:
		var side = 2 * i - 1
		var bend = (.27 + .18 * side) * roll + .53 * brace + (.7 + .24 * side) * sit
		rotate_joint(rig.legs[i][0], Vector3(bend, 0., side * .14 * roll))
		rotate_joint(rig.legs[i][1], Vector3.RIGHT * (-1.85 * bend))
		rotate_joint(rig.legs[i][2], Vector3.RIGHT * (.82 * bend))
		rotate_joint(rig.arms[i][0], Vector3(.93 * brace - .29 * sit, 0., side * (.12 + .66 * roll + .48 * brace)))
		rotate_joint(rig.arms[i][1], Vector3.RIGHT * (.32 + .66 * brace + .48 * sit))
