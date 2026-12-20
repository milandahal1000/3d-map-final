extends Node3D

# Build in centimetres. One vertex-coloured mesh per joint keeps the seams and trim inexpensive.
const COAT = Color("277374")
const TRIM = Color("163e45")
const DENIM = Color("343d52")
const SKIN = Color("bd7851")
const HAIR = Color("241c21")
const LEATHER = Color("60362a")
const CANVAS = Color("c47533")
const LINING = Color("ecd3a0")
const METAL = Color("d9af68")
const SEGMENT = 42.

var surface := SurfaceTool.new()
var cloth := StandardMaterial3D.new()
var hips := Node3D.new()
var chest: MeshInstance3D
var head: MeshInstance3D
var legs: Array[Array] = []
var arms: Array[Array] = []
var phase := 0.
var breath := 0.
var motion := 0.
var run := 0.
var air := 0.
var landing := 0.
var impact := 0.


func joint(parent: Node3D, at: Vector3) -> MeshInstance3D:
	var part = MeshInstance3D.new()
	parent.add_child(part)
	part.position = at
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(cloth)
	return part


func finish(part: MeshInstance3D):
	surface.generate_normals()
	surface.index()
	part.mesh = surface.commit()


# Cross sections from bottom to top: height, half-width, half-depth, optional depth offset.
func shape(color: Color, rings: Array, x := 0., exponent := 1.):
	var previous = []
	for row in rings:
		var ring = []
		var z = row[3] if row.size() == 4 else 0.
		for i in 16:
			var a = TAU * i / 16.
			var u = cos(a)
			var v = sin(a)
			ring.append(
				Vector3(
					x + signf(u) * pow(absf(u), exponent) * row[1],
					row[0],
					z + signf(v) * pow(absf(v), exponent) * row[2]
				)
			)
		if previous:
			for i in 16:
				for p in [previous[i - 1], previous[i], ring[i], previous[i - 1], ring[i], ring[i - 1]]:
					surface.set_color(color)
					surface.add_vertex(p)
		previous = ring


func oval(color: Color, x, y, z, w, h, d):
	var rows = []
	for i in 9:
		var a = PI * (i / 8. - .5)
		rows.append([y + h * sin(a), w * cos(a), d * cos(a), z])
	shape(color, rows, x)


func band(color: Color, from: Vector3, to: Vector3, w, d):
	var axis = (to - from).normalized()
	var across = axis.cross(Vector3.BACK).normalized() * w * .5
	var depth = axis.cross(across).normalized() * d * .5
	var p = []
	for end in [from, to]:
		p.append_array([end + across + depth, end - across + depth, end - across - depth, end + across - depth])
	for face in [[0, 1, 2, 3], [7, 6, 5, 4], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]]:
		for i in [0, 1, 2, 0, 2, 3]:
			surface.set_color(color)
			surface.add_vertex(p[face[i]])


func jacket():
	chest = joint(hips, Vector3.ZERO)
	shape(
		COAT,
		[[-2, 18.5, 14], [2, 18.5, 14], [20, 15.5, 11], [36, 20, 13, -1], [46, 22, 12], [51, 17, 10], [54, 7, 7]],
		0.,
		.77
	)
	shape(TRIM, [[-4, .1, .1], [-4, 17.5, 13.8], [-1, 18.9, 14.1], [0, 17, 12]], 0., .73)
	shape(SKIN, [[47, 6, 6], [58, 5.8, 6, -2], [62, 6, 7, -2]])
	shape(TRIM, [[48, 12, 12], [55, 9, 10], [56, 6, 6, -1]])
	shape(CANVAS, [[52, 10.6, 11], [54, 10, 10.5]])
	var zip = [
		Vector3(0, -3, -14.3),
		Vector3(0, 20, -11.2),
		Vector3(0, 36, -14.2),
		Vector3(0, 46, -12.3),
		Vector3(0, 54, -10.4)
	]
	for i in range(1, zip.size()):
		band(TRIM, zip[i - 1], zip[i], 1.6, .8)
		band(METAL, zip[i - 1], zip[i], .37, 1.)
	for side in [-1, 1]:
		band(TRIM, Vector3(side * 11, 5, -11), Vector3(side * 15, 14, -6), 2., 3.)
		band(LEATHER, Vector3(side * 8, 22, -11), Vector3(side * 14, 48, -11.8), 4., 3.2)
		band(LEATHER, Vector3(side * 14, 47, -11), Vector3(side * 12, 53, -3), 4.5, 4.)
		band(LEATHER, Vector3(side * 12, 52, -3), Vector3(side * 11, 49, 16), 4., 3.6)
		band(LEATHER, Vector3(side * 8, 23, -11), Vector3(side * 15, 16, -7), 3., 3.)
		band(LEATHER, Vector3(side * 15, 16, -7), Vector3(side * 16, 13, 2), 3., 3.)
		band(LEATHER, Vector3(side * 16, 13, 2), Vector3(side * 13, 13, 16), 3., 3.)
		band(METAL, Vector3(side * 9.2, 26, -12.5), Vector3(side * 9.5, 28, -12.5), 4.6, .9)
	backpack()
	finish(chest)


func backpack():
	# Leather base, canvas flap and front zip pocket.
	shape(LEATHER, [[5, .1, .1, 19], [5, 13, 7, 19], [8, 16, 9, 19], [45, 15, 7, 17], [47, 1, 1, 17]], 0., .46)
	shape(CANVAS, [[10, 16, 9, 19], [15, 16, 9.5, 19], [41, 16.5, 9, 18], [46, 14, 7, 17], [47, .1, .1, 17]], 0., .44)
	shape(
		Color("e69b45"),
		[[29, 15, 8, 20], [31, 17, 9.5, 19], [43, 17, 9, 18], [47, 14, 7, 17], [48, .1, .1, 17]],
		0.,
		.43
	)
	shape(LEATHER, [[28, 12, 2, 26], [29, 15, 3, 26], [31, 16.6, 3, 26]], 0., .4)
	shape(
		Color("a6572d"),
		[[10, 1, 1, 26], [11, 12, 4, 26], [14, 13, 5, 26], [23, 13, 5, 26], [25, 11, 3, 26], [25, .1, .1, 26]],
		0.,
		.48
	)
	band(LEATHER, Vector3(-11, 21, 30.8), Vector3(11, 21, 30.8), 1., .8)
	band(METAL, Vector3(8, 21, 31.4), Vector3(8.7, 18, 31.4), 1., .6)
	for side in [-1, 1]:
		var x = side * 9
		band(LEATHER, Vector3(x, 25, 29), Vector3(x, 41, 26.4), 2.6, 2.4)
		band(METAL, Vector3(x, 30, 30), Vector3(x, 33, 29.6), 3.8, 1.)
		band(LEATHER, Vector3(x, 30.4, 30.6), Vector3(x, 32.5, 30.3), 2.6, .5)
		band(LEATHER, Vector3(side * 5, 46, 18), Vector3(side * 2, 51, 17), 1.6, 2.)
		band(TRIM, Vector3(-6, 37 + side * 2.8, 28), Vector3(6, 37 + side * 2.8, 28), 1., 1.1)
	band(LEATHER, Vector3(-2, 51, 17), Vector3(2, 51, 17), 1.6, 2.)
	for i in [-1, 0, 1]:
		band(LINING, Vector3(i * 4 - 1.5, 38.5, 28.5), Vector3(i * 4 + 1.5, 35.5, 28.5), 3.8, 1.)
	# Side pockets and a metal flask.
	for side in [-1, 1]:
		var x = side * 16
		shape(Color("ac5727"), [[10, .1, .1, 20], [11, 4, 5, 20], [21, 4.5, 5, 20], [21, .1, .1, 20]], x, .66)
		shape(LEATHER, [[20, 4.6, 5.1, 20], [22, 4.6, 5.1, 20], [22, .1, .1, 20]], x, .66)
	shape(Color("a2b7b4"), [[21, 3.6, 3.6, 20], [28, 3.6, 3.6, 20], [30, 2.3, 2.3, 20]], 16.5)
	shape(TRIM, [[30, 2.5, 2.5, 20], [32, 2.5, 2.5, 20], [32, .1, .1, 20]], 16.5)


func portrait():
	head = joint(chest, Vector3(0, 57, -2))
	shape(
		SKIN, [[0, 3.4, 3.5, -5], [2, 5.8, 6, -3], [7, 8.3, 9, -1], [12, 8.6, 10], [17, 8.7, 9.6], [21, 6, 7]], 0., .84
	)
	oval(HAIR, 0, 16, 2, 9.5, 8.5, 10.4)
	shape(HAIR, [[2, 4, 2, 6], [3, 6, 4, 5], [8, 8.6, 7, 4], [16, 9.5, 9, 3]])
	oval(HAIR, -2.8, 19, -4.5, 7.4, 4.9, 7.5)
	oval(HAIR, 4.2, 18, -3.9, 5.5, 5.6, 7.)
	oval(SKIN, 0, 8.8, -10, 1.4, 2.3, 1.8)
	for s in [-1, 1]:
		band(LEATHER, Vector3(0, 4.3, -9.1), Vector3(s * 2, 4.6, -9.), .53, .8)
		oval(SKIN, s * 8.4, 9, .1, 1.7, 2.7, 1.6)
		oval(HAIR, s * 7.2, 14, -3.4, 2.1, 5., 4.8)
		oval(LINING, s * 3.5, 10.4, -9.25, 1.56, .78, .78)
		oval(HAIR, s * 3.4, 10.4, -9.75, .85, 1., .52)
		band(HAIR, Vector3(s * 1.7, 12.7, -10), Vector3(s * 5.7, 13, -8.4), .77, .9)
	finish(head)


func limbs(s: int):
	var shoulder = joint(chest, Vector3(s * 21, 44, 0))
	shape(
		COAT,
		[[-34, 1, 1], [-32, 5, 5], [-26, 5.4, 6], [-9, 6.6, 7], [0, 7.1, 7.6], [4, 5.8, 6.5], [6, 3, 4], [6.5, .1, .1]]
	)
	shape(TRIM, [[-14, 6.4, 7], [-10, 6.7, 7.3]])
	shape(CANVAS, [[-13, 6.6, 7.2], [-12, 6.7, 7.3]])
	finish(shoulder)
	var elbow = joint(shoulder, Vector3.DOWN * 31)
	shape(COAT, [[-26, 4.3, 4.4], [-18, 4.3, 5], [-6, 5.6, 6], [1, 5.6, 5.6], [4, 4.1, 4.1], [5.5, .1, .1]])
	shape(TRIM, [[-27, .1, .1], [-27, 4.4, 4.5], [-23, 4.7, 4.7], [-23, 3, 3]])
	oval(SKIN, 0, -31, -.3, 3.1, 7.6, 4.1)
	oval(SKIN, -s * 1.9, -30, -3, 1.8, 4.2, 2.)
	finish(elbow)
	arms.append([shoulder, elbow])
	var thigh = joint(hips, Vector3(s * 9, 0, 0))
	shape(
		DENIM,
		[[-48, .1, .1], [-44, 6.2, 6.5], [-37, 6.1, 7.8], [-12, 8.6, 10], [-3, 8.9, 10.5], [3, 8, 9], [7, .1, .1]]
	)
	finish(thigh)
	var knee = joint(thigh, Vector3.DOWN * SEGMENT)
	shape(
		DENIM,
		[
			[-44, 4.7, 5.2],
			[-37, 5.5, 6],
			[-31, 5.2, 5.7],
			[-14, 6.6, 7.3, 1],
			[-4, 6, 7],
			[0, 6.6, 7],
			[5, 4.8, 4.8],
			[7, .1, .1]
		]
	)
	shape(Color("475265"), [[-38, 5.8, 6.2], [-34, 5.9, 6.1]])
	finish(knee)
	var foot = joint(knee, Vector3.DOWN * SEGMENT)
	shape(HAIR, [[-9, .1, .1, -6], [-9, 5.5, 13, -6], [-7, 6, 13.5, -6]], 0., .64)
	shape(
		LEATHER,
		[[-7, 6, 13.6, -6], [-4, 6, 13, -6], [-2, 5.7, 11, -4], [1, 5.2, 7, 0], [6, 5., 6], [6, .1, .1]],
		0.,
		.65
	)
	shape(CANVAS, [[-7, 6.1, 13.7, -6], [-6, 6.2, 13.7, -6]], 0., .64)
	band(CANVAS, Vector3(0, -2, 6.7), Vector3(0, 7., 6.), 1.6, 1.2)
	for i in 3:
		band(LINING, Vector3(-3, -2 + i, -14 + i * 3), Vector3(3, -2 + i, -14 + i * 3), .75, 1.)
	finish(foot)
	legs.append([thigh, knee, foot])


func _ready():
	cloth.vertex_color_use_as_albedo = true
	cloth.roughness = .84
	add_child(hips)
	hips.scale = Vector3.ONE * .01
	var seat = joint(hips, Vector3.ZERO)
	shape(DENIM, [[-10, .1, .1], [-8, 14, 8], [-3, 17, 12], [3, 17, 11], [8, 12, 9], [8, .1, .1]], 0., .72)
	finish(seat)
	jacket()
	portrait()
	for s in [-1, 1]:
		limbs(s)
	animate(0., 0., true, 0.)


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
	hips.position = Vector3(-1.8 * cos(cycle) * step, height, 0.) * .01
	chest.rotation = Vector3(
		-.045 - .06 * motion - .12 * run - .14 * landing + .014 * sin(breath), -.14 * lean, .029 * lean
	)
	head.rotation = -chest.rotation * .8 + Vector3(.018 * sin(breath), 0, 0)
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
		var bend = acos(clampf(Vector2(down, z).length() / (2. * SEGMENT), 0., 1.))
		var angle = atan2(-z, down) + bend
		legs[i][0].rotation.x = angle
		legs[i][1].rotation.x = -2. * bend
		legs[i][2].rotation.x = 2. * bend - angle - (.47 + .46 * run) * lift * step - (.29 + s * .19) * air * tuck
		var swing_arm = -.09 - .10 * run - (.34 + .37 * run) * s * lean + .018 * sin(breath)
		arms[i][0].rotation = Vector3(lerpf(swing_arm, -.11 + s * .78, air), 0., s * (.095 + .31 * air + .09 * landing))
		arms[i][1].rotation.x = lerpf(.32 + .13 * motion + .90 * run, 1.08, air)
