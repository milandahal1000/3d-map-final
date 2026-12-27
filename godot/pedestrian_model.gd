extends Skeleton3D

# Rest coordinates and garment patterns use centimetres. The character faces -Z.
const SEGMENT := 42.
const SKIN := [Color("ae6846"), Color("c4835c"), Color("975537"), Color("d9996a")]
const CLOTH := [Color("508697"), Color("90223f"), Color("ac5025"), Color("205457")]
const TROUSERS := [Color("826347"), Color("b88a58"), Color("30384a"), Color("394558")]
# Columns follow the four garment cuts. Each row is a separate dye lot.
const PALETTES := [
	CLOTH,
	[Color("e5d6b2"), Color("ce5c40"), Color("263447"), Color("aa3a52")],
	[Color("456aa1"), Color("1c8879"), Color("b68e43"), Color("785592")],
	[Color("a3ae95"), Color("b42b6c"), Color("356644"), Color("ad612c")],
	[Color("99443d"), Color("e7ac44"), Color("425176"), Color("454338")],
	[Color("629577"), Color("484283"), Color("a92926"), Color("3276a0")],
	[Color("745342"), Color("3b91a4"), Color("69516b"), Color("c29660")],
	[Color("afbace"), Color("d97b91"), Color("327581"), Color("89764c")],
]
const INK := Color("202835")
const CREAM := Color("f3e2be")
const GOLD := Color("e5a347")
const LEATHER := Color("573226")
enum { SHIRT, KURTA, JACKET, SWEATER }

var palette := 0
var hips: int
var chest: int
var head: int
var arms: Array[Array] = []
var legs: Array[Array] = []
var surface := SurfaceTool.new()
var fabric := StandardMaterial3D.new()
static var cloth: ShaderMaterial
var garment := false
var binding: Skin
var origin: Vector3
var hinge: float


func joint(label: String, parent: int, at: Vector3) -> int:
	var index = add_bone(label)
	set_bone_parent(index, parent)
	set_bone_rest(index, Transform3D(Basis.IDENTITY, at))
	return index


func _init():
	scale = Vector3.ONE * .01
	hips = joint("Hips", -1, Vector3.UP * 91.5)
	chest = joint("Spine", hips, Vector3.ZERO)
	head = joint("Head", chest, Vector3(0, 57.5, -1.5))
	for side in [-1, 1]:
		var suffix = "_L" if side < 0 else "_R"
		var shoulder = joint("Shoulder" + suffix, chest, Vector3(side * 20, 45, 0))
		var elbow = joint("Elbow" + suffix, shoulder, Vector3.DOWN * 31.)
		arms.append([shoulder, elbow])
		var thigh = joint("Thigh" + suffix, hips, Vector3(side * 9, 0, 0))
		var knee = joint("Knee" + suffix, thigh, Vector3.DOWN * SEGMENT)
		var ankle = joint("Ankle" + suffix, knee, Vector3.DOWN * SEGMENT)
		legs.append([thigh, knee, ankle])
	reset_bone_poses()
	binding = create_skin_from_rest_transforms()
	fabric.vertex_color_use_as_albedo = true
	fabric.roughness = .86
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED


static func cloth_material():
	if not cloth:
		cloth = ShaderMaterial.new()
		cloth.shader = preload("res://cloth.gdshader")
	return cloth


func wear_baked(mesh: Mesh):
	var part = MeshInstance3D.new()
	part.name = "Outfit"
	part.skin = binding
	part.skeleton = NodePath("..")
	part.mesh = mesh
	part.set_surface_override_material(0, fabric)
	part.set_surface_override_material(1, cloth_material())
	add_child(part)


func begin(woven := false):
	garment = woven
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(cloth_material() if woven else fabric)
	surface.set_smooth_group(-1)


func finish(label: String):
	var part = get_node_or_null(label)
	if not part:
		part = MeshInstance3D.new()
		part.name = label
		part.skin = binding
		part.skeleton = NodePath("..")
		add_child(part)
	surface.generate_normals()
	surface.index()
	part.mesh = surface.commit()


func attach(bone: int, child := -1):
	origin = get_bone_global_rest(bone).origin
	hinge = get_bone_rest(child).origin.y if child >= 0 else 0.
	surface.set_bones(PackedInt32Array([bone, maxi(child, 0), 0, 0]))
	surface.set_weights(PackedFloat32Array([1., 0., 0., 0.]))


func triangle(color: Color, a: Vector3, b: Vector3, c: Vector3):
	surface.set_color(color)
	for p in [a, b, c]:
		if hinge:
			# Share vertices across the bend so sleeves and trouser legs stay closed.
			var weight = smoothstep(hinge - 8., hinge + 8., p.y)
			surface.set_weights(PackedFloat32Array([weight, 1. - weight, 0., 0.]))
		var point = origin + p
		if garment:
			surface.set_uv(Vector2(point.x, point.y))
			surface.set_uv2(Vector2(point.z, 0.))
		surface.add_vertex(point)


# Bottom to top cross sections [height, half-width, half-depth, optional depth offset].
func shape(color: Color, rings: Array, x := 0., exponent := 1., count := 12):
	var previous = []
	for row in rings:
		var ring = []
		var z = row[3] if row.size() == 4 else 0.
		for i in count:
			var a = TAU * i / count
			var u = cos(a)
			var v = sin(a)
			ring.append(Vector3(x + signf(u) * pow(absf(u), exponent) * row[1], row[0],
				z + signf(v) * pow(absf(v), exponent) * row[2]))
		if previous:
			for i in count:
				triangle(color, previous[i - 1], previous[i], ring[i])
				triangle(color, previous[i - 1], ring[i], ring[i - 1])
		previous = ring


func oval(color: Color, x, y, z, w, h, d):
	var rows = []
	for i in 5:
		var a = PI * (i / 4. - .5)
		rows.append([y + h * sin(a), w * cos(a), d * cos(a), z])
	shape(color, rows, x, 1., 8)


func band(color: Color, from: Vector3, to: Vector3, w, d):
	var axis = (to - from).normalized()
	var across = axis.cross(Vector3.BACK).normalized() * w * .5
	var depth = axis.cross(across).normalized() * d * .5
	var p = []
	for end in [from, to]:
		p.append_array([end + across + depth, end - across + depth, end - across - depth, end + across - depth])
	for face in [[0, 1, 2, 3], [7, 6, 5, 4], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]]:
		triangle(color, p[face[0]], p[face[1]], p[face[2]])
		triangle(color, p[face[0]], p[face[2]], p[face[3]])


# Mirror small planar features around the centre of the face.
func face_patch(color: Color, side: int, points: Array):
	var verts: Array[Vector3] = []
	for p in points:
		verts.append(Vector3(side * p[0], p[1], p[2]))
	for i in range(2, verts.size()):
		if side > 0:
			triangle(color, verts[0], verts[i - 1], verts[i])
		else:
			triangle(color, verts[0], verts[i], verts[i - 1])


func portrait(skin: Color, style: int):
	var hair = [Color("211c21"), Color("21181a"), Color("18171c"), Color("382523")][style]
	if palette in [3, 7] and style != 1:
		hair = Color("77706a") if palette == 3 else Color("433d39")
	var lips = skin.lerp(Color("842f2b"), .60 if style == 1 else .38)
	var jaw = (5.9 if style == 1 else 6.6) + (palette % 3 - 1) * .43
	shape(skin, [
		[1, .1, .1, -6], [1.4, 2.8, 3.6, -5.2], [2.9, 4.9, 6.8, -2.35],
		[4.8, jaw, 8.15, -1.3], [7.1, 7, 9.2, -.17], [9.9, 7.75, 9.8, .23],
		[11.5, 7.6, 9.6, .38], [13.1, 7.7, 10, .38], [16.7, 7.67, 9.8, .58],
		[19.8, 6.9, 8.9, .58], [22.1, 4.8, 6.4, .6], [23, .1, .1]
	], 0., .68, 16)
	shape(skin, [
		[7.5, .5, .5, -9.15], [7.9, 1.68, 1.2, -9.74], [8.54, 1.25, 1.58, -10.25],
		[9.2, .91, 1.41, -10.16], [12.5, .78, .97, -8.84], [13.35, 1.3, .7, -8.71]
	], 0., .83, 8)
	for s in [-1, 1]:
		oval(skin, s * 7.67, 10.53, .35, 1.34, 3.05, 1.86)
		oval(skin.darkened(.2), s * 8.22, 10.66, -.32, .78, 1.93, 1.36)
		if style == 1:
			oval(Color("ecb858"), s * 8.12, 8.22, -.77, .58, .64, .52)
		face_patch(skin.darkened(.39), s, [[.51, 7.93, -11], [1.53, 7.9, -10.09], [1.23, 8.14, -10.8]])
		face_patch(lips, s, [[0, 5.12, -10.01], [2.62, 5.18, -9.26], [.72, 5.76, -9.72], [0, 5.6, -9.76]])
		face_patch(lips.lightened(.08), s, [[0, 5.12, -10.01], [0, 4.49, -9.64], [1.37, 4.62, -9.6], [2.62, 5.18, -9.26]])
		face_patch(lips.darkened(.43), s, [[0, 5.02, -10.06], [2.62, 5.19, -9.3], [0, 5.22, -10.07]])
		# Cradle the iris between a tapered lid and the lower lash line.
		face_patch(Color("e5cdb2"), s, [
			[1.56, 11.22, -9.32], [2.96, 10.9, -9.29], [4.2, 11.03, -8.95],
			[4.99, 11.53, -8.47], [3.43, 12.05, -9.2], [2.25, 11.9, -9.41]
		])
		oval(Color("321f1c"), s * 3.13, 11.48, -9.26, .66, .64, .21)
		face_patch(hair, s, [
			[1.52, 11.22, -9.39], [2.67, 11.85, -9.48], [3.67, 11.92, -9.23],
			[5.17, 11.53, -8.36], [3.75, 12.27, -9.26], [2.62, 12.17, -9.53]
		])
		face_patch(hair, s, [
			[1.35, 13.01, -9.55], [3.92, 13.46, -9.24], [5.91, 13.11, -8.03],
			[4.22, 14.05, -9.13], [1.4, 13.71, -9.53]
		])
	coiffure(hair, style)


func coiffure(hair: Color, style: int):
	# Follow the temples, step up over the ears and taper into the nape.
	var hairline = [17.9, 17.6, 16.66, 16.96, 10.51, 13.85, 10.8, 7.61, 6.7, 6.3, 6.1]
	var previous = []
	for row in 6:
		var ring = []
		for i in 20:
			var a = TAU * i / 20.
			var wave = sin(5. * a) if style == 3 else 0.
			var lift = maxf(0., cos(a - .43)) if style == 0 else 0.
			var part = .56 if style == 2 and i == 18 else 0.
			var y = hairline[mini(i, 20 - i)] + wave * 1.7 + sin(a) * .82 + part * 1.32
			var section = [
				[y, 6.64, 7.3], [y + .42, 8.12, 10.63], [lerpf(y, 21., .57), 8.58, 11.08],
				[20.59, 7.6, 9.62], [23.2, 4.9, 6.65], [24.15 if style != 2 else 23.66, 0., 0.]
			][row]
			var u = sin(a)
			var v = -cos(a)
			var volume = [0., .18, .68, 1., .69, 0.][row] * (lift * 1.73 + wave * .65 - part)
			var x = signf(u) * pow(absf(u), .73) * (section[1] + volume * .35)
			var z = signf(v) * pow(absf(v), .73) * (section[2] + volume) + .58
			ring.append(Vector3(x, section[0] + volume, z))
		if previous:
			for i in 20:
				var tint = hair.lightened(.047) if i % 4 == 1 else hair
				triangle(tint, previous[i - 1], previous[i], ring[i])
				if row < 5:
					triangle(tint, previous[i - 1], ring[i], ring[i - 1])
		previous = ring
	if style == 1:
		oval(hair.lightened(.04), 0., 17.25, 12., 5.22, 5.34, 4.86)
		band(Color("c69d62"), Vector3(-4.8, 16., 14.), Vector3(4.8, 19., 14.), .53, .58)


func helmet(on: bool):
	if has_node("Helmet"):
		$Helmet.visible = on
	elif on:
		begin()
		attach(head)
		var stripe = [[17, 12.8, 15.9, 2.2], [19, 12.5, 15.6, 2.2]]
		shape(INK, [[1, 6, 7], [0, 9, 12, -2], [4, 11, 14, -.5],
			[10, 12.6, 15, 1], stripe[0]], 0., .83)
		shape(Color("ba2430"), stripe, 0., .83)
		shape(INK, [stripe[1], [23, 10.8, 13.2, 2], [26, 7.4, 9, 1.8], [27.5, 0, 0]], 0., .83)
		var brow = [13, 12.7, 12, -4]
		shape(Color("425c71"), [[7, 10, 9, -4], [8.5, 11.3, 11.5, -5],
			[11, 12.3, 12, -4.6], brow], 0., .82)
		shape(Color("718fa3"), [brow, [15, 12, 11.3, -4], [16, 10, 9, -4]], 0., .82)
		for side in [-1, 1]:
			oval(Color("778390"), side * 12.5, 13, -3, .8, 1.7, 1.7)
		finish("Helmet")
		$Helmet.material_override = fabric.duplicate()
		$Helmet.material_override.roughness = .29


func set_appearance(seed_id: int):
	var style = posmod(seed_id, 4)
	palette = posmod(floori(seed_id / 4.), PALETTES.size())
	var skin = SKIN[posmod(seed_id + floori(seed_id / 4.), SKIN.size())]
	begin()
	attach(chest)
	shape(skin, [[46, 7, 7], [54, 5.8, 6, -.5], [64, 5.4, 6, -1.6]])
	attach(head)
	var hair = posmod(seed_id + floori(seed_id / 8.), 4)
	portrait(skin, hair)
	if palette:
		headwear(style, hair)
	for i in 2:
		attach(arms[i][1])
		var side = 1 - 2 * i
		shape(skin, [[-35, 1.2, 3, -.2], [-33, 2.6, 4.3], [-29, 2.9, 4.5],
			[-25, 2.5, 3.5], [-22, 3.1, 3.9], [-9, 4.7, 5.2], [0, 4.9, 5.2]], 0., .78, 8)
		oval(skin, side * 2.1, -31, -3.7, 1.7, 4.3, 1.8)
		for finger in 4:
			var z = finger * 1.98 - 2.9
			var tip = -39.5 + [1., 0., .65, 2.3][finger]
			shape(skin, [[tip, .2, .3, z], [tip + 1.5, 1.65, .93, z], [-35, 2, 1., z],
				[-32, 2.1, 1.16, z]], side * .65, .83, 6)
	finish("Body")
	dress(style)


func dress(style: int):
	begin(true)
	attach(hips)
	var pants = TROUSERS[(style + palette) % TROUSERS.size()]
	shape(PALETTES[palette][KURTA] if style == KURTA else pants, [[-10, .2, .2], [-7, 15, 10], [-1, 17.5, 12], [8, 16, 11], [9, .2, .2]], 0., .76)
	for leg in legs:
		attach(leg[0], leg[1])
		var leg_rows = [
			[-82, 4.8, 5.4], [-79, 5.7, 6.1], [-75, 5, 5.7], [-61, 6.2, 7.6, 1.4],
			[-51, 6.5, 7.1, .9], [-46, 5.9, 6.6], [-42, 6.5, 7.6], [-37, 6.5, 7.8],
			[-25, 7.4, 8.9]
		]
		if style != KURTA:
			leg_rows.append_array([[-11, 8.9, 10.6], [-3, 9, 11.2], [4, 8, 9], [6, .1, .1]])
		shape(pants, leg_rows, 0., .85)
		shape(pants.lightened(.09), [[-82, 5.4, 5.8], [-78.5, 5.9, 6.3]])
	if style == SHIRT:
		attach(hips)
		shape(LEATHER, [[4, 17.4, 12.1], [8, 16.8, 11.6]], 0., .74)
		band(GOLD, Vector3(0, 4.3, -12), Vector3(0, 7.8, -11.7), 5., 1.)
	finish("Trousers")
	begin()
	for leg in legs:
		attach(leg[2])
		shape(INK, [[-9, .1, .1, -6], [-9, 5.8, 13, -6], [-7, 6, 13.5, -6]], 0., .68)
		shape(LEATHER if style < 2 else INK, [[-7, 6, 13.6, -6], [-4, 6, 13, -6],
			[-2, 5.7, 11, -4], [2, 5.2, 7, 0], [5, 5., 6], [5, .1, .1]], 0., .68)
		shape(CREAM if style >= 2 else LEATHER.lightened(.16),
			[[-8, 6.1, 13.7, -6], [-6, 6.2, 13.7, -6]], 0., .68)
		for i in 3:
			band(CREAM, Vector3(-3, -2 + i, -14 + i * 2), Vector3(3, -2 + i, -14 + i * 2), .73, 1.)
	finish("Shoes")
	begin(true)
	tailor(style)
	if palette:
		accessories(style)
	finish("Top")


func tailor(style: int):
	var color = PALETTES[palette][style]
	var trim = [color.lightened(.23), GOLD, INK, color.darkened(.32)][style]
	var hem = [7., -6., -2., -4.][style]
	attach(chest)
	var torso = [[hem, 16, 11], [hem, 18.4, 13.5], [hem + 4, 18.5, 13.6], [19, 16, 11.5], [33, 19, 13, -1]]
	if style == JACKET:
		shape(color, torso, 0., .78)
		shape(CREAM, [torso[-1], [35, 19.5, 13, -1]], 0., .78)
		torso = [[35, 19.5, 13, -1]]
	torso.append_array([[41, 20, 12.5, -.8], [47, 21, 11], [51, 17, 9.3], [54, 6, 6]])
	shape(INK if style == JACKET else color, torso, 0., .78)
	if style in [JACKET, SWEATER]:
		shape(trim, [[hem - 2, 16.2, 11.8], [hem, 18.6, 13.8], [hem + 3, 18.8, 13.9]], 0., .76)
	for i in 2:
		attach(arms[i][0], arms[i][1])
		var cuff = [-28., -46., -55., -55.][style]
		var width = [5.9, 5.2, 4.5, 4.2][style]
		var sleeve = [[cuff, width, width + .6]]
		if style != SHIRT:
			sleeve.append_array([[cuff + 5, width + 1, width + 1.4], [-37, 5.9, 6.3], [-31, 5.7, 6.1]])
		sleeve.append_array([[-25, 6, 6.5], [-10, 6.7, 7.2], [0, 7, 7.3], [4, 5.6, 6], [6, .2, .2]])
		shape(color, sleeve)
		shape(trim, [[cuff - 2, width - 1, width], [cuff - 1, width + .3, width + .7],
			[cuff + 3, width + 1, width + 1.5], [cuff + 3.3, width, width]])
		if style == JACKET:
			shape(INK, [[-9, 7, 7.5], [0, 7.2, 7.6], [4.4, 5.9, 6.4], [6.5, .2, .2]])
			shape(CREAM, [[-11, 6.9, 7.4], [-10, 7, 7.6]])
		if style == SWEATER:
			shape(CREAM, [[-13, 6.9, 7.4], [-8, 7, 7.5]])
			shape(GOLD, [[-11.7, 7, 7.5], [-9.4, 7.1, 7.6]])
		if style == KURTA:
			attach(hips, legs[i][0])
			hinge = -5.
			var x = (2 * i - 1) * 9.
			shape(color, [[-34, 11.4, 13.7], [-16, 10.8, 13.3], [-5, 10., 13.3], [4, 9, 12]], x, .65)
			shape(GOLD, [[-33, 11.6, 14], [-31, 11.5, 13.9]], x, .65)
	attach(chest)
	match style:
		SHIRT:
			shape(trim, [[50, 9, 9], [56, 7, 7.7], [56, 6.2, 6.2]])
			for s in [-1, 1]:
				face_patch(trim, s, [[1, 48, -11.4], [6, 42, -13.6], [9.4, 50, -9.5], [5.5, 55, -7]])
			for i in 5:
				oval(CREAM, 0, 19 + i * 6, -[11.8, 12.9, 13.9, 14., 12.9][i], .62, .62, .43)
			band(color.darkened(.2), Vector3(9, 30, -12.3), Vector3(9, 38, -12.6), 9., 2.3)
			band(trim, Vector3(4, 38, -14), Vector3(13, 38, -11.9), 1.8, .7)
		KURTA:
			shape(GOLD, [[50, 10, 9], [54.8, 7, 7], [55, 6., 6.]])
			for s in [-1, 1]:
				band(GOLD, Vector3(s * 6, 52, -8.6), Vector3(0, 39, -14), 2., 1.)
			band(GOLD, Vector3(0, 39, -14), Vector3(0, 27, -13.6), 1.4, 1.)
			for i in 3:
				oval(CREAM, 0, 29 + i * 4, -14.4, .9, .9, .75)
			shawl()
		JACKET:
			for s in [-1, 1]:
				band(color.lightened(.15), Vector3(s * 6, 47, -10.5), Vector3(s * 13, 45, -9.8), .78, .9)
			shape(INK, [[48, 12, 11], [56, 10, 9], [56.5, 6.2, 6.7]])
			for s in [-1, 1]:
				band(INK, Vector3(s * 14, 7, -9.4), Vector3(s * 9, 18, -11), 1.9, 1.8)
			var zip = [Vector3(0, -3, -14), Vector3(0, 19, -11.9), Vector3(0, 36, -14.7),
				Vector3(0, 47, -11.8), Vector3(0, 56, -9.1)]
			for i in range(1, zip.size()):
				band(INK, zip[i - 1], zip[i], 2.7, 1.1)
				band(GOLD, zip[i - 1], zip[i], .52, 1.4)
			oval(GOLD, 0, 50, -12.3, .8, 2.2, .7)
			shape(color.darkened(.15), [[29, 1., 1., 13], [35, 10, 4.6, 12],
				[46, 14, 7, 10], [53, 10, 6, 7], [55, 6, 4, 6]])
		SWEATER:
			shape(trim, [[50, 9.4, 9], [55.5, 7.3, 7.3], [55.5, 6, 6]])
			for y in [32, 41]:
				shape(CREAM, [[y, 20, 13.6, -1], [y + 1.6, 20, 13.6, -1]], 0., .77)
			for i in 16:
				var a = i * TAU / 16.
				var p = Vector3(sin(a) * 20.8, 37, cos(a) * 14.9 - 1)
				var edge = Vector3(cos(a) * 3.3, 0, -sin(a) * 2.7)
				var dye = GOLD if i % 2 else CREAM
				triangle(dye, p - edge, p + Vector3.UP * 3, p + edge)
				triangle(dye, p - edge, p + edge, p - Vector3.UP * 3)


func shawl():
	attach(chest, legs[0][0])
	hinge = -2.
	# Continuous folded cloth from the front hem, over the shoulder and down the back.
	var previous = []
	var dye = PALETTES[palette][SWEATER]
	var dyes = [INK, GOLD, dye, dye.darkened(.27), dye, GOLD, INK]
	for p in [[-8, -19, -17], [-9, 4, -16], [-10, 20, -13], [-11, 36, -14],
			[-12, 47, -11], [-12, 53, -6], [-12, 54, 1], [-12, 52, 7], [-11, 46, 11],
			[-10, 32, 13], [-8, 18, 13], [-7, 0, 15], [-6, -23, 16]]:
		var row = []
		for dx in [-6., -5., -4., -1., 1., 4., 5., 6.]:
			var fold = 1.4 if dx == 1. else 0.
			row.append(Vector3(p[0] + dx, p[1], p[2] + signf(p[2]) * (dx * .29 + fold)))
		if previous:
			for j in dyes.size():
				triangle(dyes[j], previous[j], previous[j+1], row[j])
				triangle(dyes[j], previous[j+1], row[j+1], row[j])
		previous = row


func headwear(style: int, hair: int):
	attach(head)
	var choice = (palette + style * 2) % 6
	if choice == 0:
		# Two-tone patterned topi with a folded crown.
		shape(INK, [[15, 9, 11], [17, 9.8, 12], [26, 8.4, 10], [28, 1, 9]], 0., .76)
		for i in 16:
			var a = i * TAU / 16.
			var p = Vector3(9.7 * sin(a), 21, 11.9 * cos(a))
			var edge = Vector3(1.9 * cos(a), 0, -2.3 * sin(a))
			var dye = CREAM if i % 2 else Color("c15642")
			triangle(dye, p - edge, p + Vector3.UP * 4, p + edge)
			triangle(dye, p - edge, p + edge, p - Vector3.UP * 4)
	elif choice == 1:
		shape(TROUSERS[style], [[15, 9.6, 11.6], [21, 9.3, 11.3], [25, 6, 8], [26, 0, 0]])
		oval(TROUSERS[style], 0, 15.4, -11., 9.4, .68, 7.)
	elif choice == 2 or hair == 1:
		oval(Color("241b1b"), 0., 14., 10., 5., 5., 5.)
		for i in 4:
			oval(Color("2c2020"), .75 * (i % 2), 8 - 5 * i, 12., 3.1 - .27 * i, 4., 3.)
		oval(GOLD, 0, -9, 12, 2.2, .9, 2.2)
	if choice in [3, 5]:
		band(INK, Vector3(-1.5, 11.8, -11), Vector3(1.5, 11.8, -11), .42, .42)
		for side in [-1, 1]:
			var center = Vector3(side * 3.55, 11.6, -10.8)
			for i in 10:
				var a = i * TAU / 10.
				var b = (i + 1) * TAU / 10.
				band(INK, center + Vector3(2.7 * cos(a), 2.15 * sin(a), 0.),
					center + Vector3(2.7 * cos(b), 2.15 * sin(b), 0.), .42, .42)
			band(INK, Vector3(side * 6., 12, -10.8), Vector3(side * 8.5, 12, .4), .6, .5)


func accessories(style: int):
	attach(chest)
	var accent = PALETTES[palette][(style + 1) % 4]
	match (palette * 3 + style) % 5:
		0:
			# Day pack, exterior pocket and shoulder straps.
			shape(INK, [[6, 11, 3, 17], [10, 15, 8, 18], [39, 15, 9, 18], [48, 8, 5, 16]], 0., .6)
			shape(accent, [[10, 12, 4, 26], [27, 12, 5, 26], [29, 11, 3, 26]], 0., .5)
			for side in [-1, 1]:
				var x = side * 12.
				band(INK, Vector3(x, 51, -9), Vector3(x, 51, 15), 4., 4.)
				band(INK, Vector3(x, 51, -9), Vector3(x, 18, -12), 4., 3.)
		1:
			for z in [-14., 14.]:
				band(LEATHER, Vector3(-13, 50, z * .7), Vector3(17, 5, z), 3.1, 3.)
			shape(LEATHER, [[-5, 7, 5, -9], [14, 8, 6, -9], [16, 7, 4, -9]], 17., .53)
			oval(GOLD, 17., 9., -15., 1.4, 1.4, .6)
		2:
			shape(accent, [[46, 13, 12], [50, 15, 13], [56, 10, 10], [57, 6, 7]])
			band(accent, Vector3(4, 52, -12), Vector3(9, 18, -15), 9., 3.)
		3:
			shape(accent, [[5, 18.5, 14], [17, 18, 13], [36, 20.5, 15, -1],
				[46, 20.6, 13], [52, 13, 8]], 0., .78)
			for side in [-1, 1]:
				band(INK, Vector3(side * 11, 50, -8), Vector3(0, 32, -16), 2., 2.)
			for i in 4:
				oval(GOLD, 0., 10. + i * 6., -14. + minf(0., 1. - i), .8, .8, .65)
