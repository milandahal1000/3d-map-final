extends RefCounted

# Illustrative street details around mapped market areas and shrine nodes.
const TIMBER = Color("512c21")
const BRASS = Color("dda94a")
const CLOTH = ["bd4037", "2b7679", "e9b345", "a13567", "378b54", "3a5397"]

# East, south, footprint width and number of roofs.
const ASAN_SHRINES = [[576.1, -390.6, 3.3, 3], [563.03, -399.83, 3.15, 2]]
const PLINTH = .27
const OVERHANG = .93
const TIER_SCALE = .68
const ROOF_RISE = 1.08

# Facade material codes 7 and 8+ select merchandise and boards in the sign atlas.
const GOODS = 7
const SIGN_START = 8

# April 2015 way, outer edge, sign indices in scripts/shop_signs.py.
const FRONTS = {
	# Thamel
	"way/274291490": [3, [2, 1, 0]],
	"way/274291493": [5, [3]],
	"way/274291489": [3, [4]],
	"way/274291487": [1, [5, 6, 7]],
	# Asan
	"way/203433672": [0, [8]],
	"way/203433625": [3, [9, 10]],
	"way/203433771": [0, [11]],
	"way/203433735": [0, [12]],
	"way/203433677": [2, [13]],
	# Indra Chowk and Yogbir Singh Marg
	"way/215050004": [3, [14, 15]],
	"way/215050054": [3, [16, 17]],
	"way/226526205": [1, [20]],
	"way/301430994": [4, [21]],
	"way/203433595": [0, [22]],
	"way/203433613": [1, [23]],
}

# X east, Z south and heading around the vertical axis. Keep the market paths open.
const PARKING = [
	[491.85, -1147.75, 170], [491.45, -1145.4, 170], [483., -1146.9, -135], [482.8, -1140.35, -130],
	[292.15, -237.4, -49], [292.35, -236.13, -58], [293.65, -240.1, 115],
	[567.4, -391.5, 30], [573.36, -392.6, 100], [571.63, -387.12, 65], [574.13, -386.1, 79],
	[323.9, -242.4, 120], [334.3, -248.5, 120], [348.1, -256.6, 120], [488.7, -340.8, 120]
]


static func build(city):
	# The Annapurna point sits on the edge of Siddhidas Marga. Set the base back from the lane.
	for row in ASAN_SHRINES:
		shrine(city, row[0], row[1], row[2], row[2], row[3])
	shrine(city, 286.2, -236.7, 5., 12., 1)
	for point in [[550, -392], [553, -392.5], [551, -389], [560, -384], [570.9, -392.5], [575, -394], [578, -394]]:
		stall(city, point[0], point[1], false)
	for point in [[302, -230], [305, -231], [304, -226], [301, -226], [291, -242.5], [293.8, -242], [283.2, -226]]:
		stall(city, point[0], point[1], true)
	thamel(city)
	park_bikes(city)


static func base(city, x, z, size):
	var p = Vector3(x, city.height_at(x, z), z)
	city.select_block(p)
	city.obstacle(p, size)
	return p


static func shrine(city, x, z, width, depth, tiers):
	var size = Vector3(width, 0, depth)
	var p = base(city, x, z, size + Vector3.UP * 8.)
	# These hand-built shrines have no footprint ID. Keep one palette across all tiers.
	var tile_seed = (1 + hash(Vector2(x, z)) % 254) / 255.
	var brick = Color("a35838", tile_seed)
	var roof = Color(Color("b14d34") if tiers == 1 else BRASS, tile_seed)
	city.box(p, size * .5 + Vector3.UP * .27, Color("91816d"))
	var y = PLINTH
	for i in tiers:
		var h = 5.5 if tiers == 1 else (2.5 if i == 0 else 1.25)
		var r = size * .44
		var corners = [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]
		var floor_pos = p + Vector3.UP * y
		var eave = floor_pos + Vector3.UP * h
		var ridge = eave + Vector3.UP * (1.65 if tiers == 1 else ROOF_RISE)
		var outer = r + Vector3(OVERHANG, 0, OVERHANG)
		var inner = r * .72 if i + 1 < tiers else Vector3(.1, 0, maxf(.1, r.z - r.x))
		for j in 4:
			var a = corners[j]
			var b = corners[j - 1]
			var bays = roundf((r * (a - b)).length() / 1.5)
			city.quad(
				floor_pos + r * a,
				eave + r * a,
				eave + r * b,
				floor_pos + r * b,
				brick,
				1,
				bays,
				2. if tiers == 1 else 1.
			)
			city.quad(
				eave + outer * a,
				ridge + inner * a,
				ridge + inner * b,
				eave + outer * b,
				roof,
				5,
				bays * 2.,
				2.
			)
			for k in int(bays):
				var side = a.lerp(b, k / bays)
				city.box(floor_pos + side * r + Vector3.UP * h * .5, Vector3(.075, h * .5, .075), TIMBER)
				city.box(eave + side * r - Vector3.UP * .34, Vector3(.11, .09, .11), BRASS)
			if tiers == 1:
				var count = roundi((outer * (b - a)).length() / .38)
				for k in count:
					var bell = eave + outer * a.lerp(b, float(k) / count) - Vector3.UP * .23
					city.box(bell, Vector3(.037, .085, .037), BRASS)
		city.box(eave - Vector3.UP * .09, outer + Vector3.UP * .09, Color("962e21"))
		city.box(eave - Vector3.UP * .25, r + Vector3(.25, .07, .25), TIMBER)
		city.box(ridge, inner + Vector3.UP * .075, BRASS)
		if tiers == 1:
			# Akash Bhairab's projecting timber balcony on the east frontage.
			city.box(p + Vector3(2.48, 3, 0), Vector3(.42, .1, 5.31), TIMBER)
			for k in range(-12, 13):
				city.box(p + Vector3(2.84, 3.42, k * .425), Vector3(.04, .37, .04), BRASS if k % 3 == 0 else TIMBER)
			city.box(p + Vector3(2.84, 3.79, 0), Vector3(.07, .07, 5.24), TIMBER)
		size *= TIER_SCALE
		y = ridge.y - p.y
	if tiers == 1:
		for j in 5:
			var radius = .25 - j * .046
			city.box(p + Vector3(0, y + .11 + j * .22, 0), Vector3(radius, .12, radius), BRASS)


# Keep small carvings in the neighbourhood window. Only the existing plinth
# and brickwork block movement. All fixtures face out along their local +Z.
static func ornaments(city, key: Vector2i, items: Dictionary):
	for row in ASAN_SHRINES:
		if Vector2i((Vector2(row[0], row[1]) / 80.).floor()) != key:
			continue
		var base = Vector3(row[0], city.height_at(row[0], row[1]) + PLINTH, row[1])
		var radius = row[2] * .44
		for tier in row[3]:
			var h = 2.5 if tier == 0 else 1.25
			for side in 4:
				var facing = Basis(Vector3.UP, side * PI * .5)
				var wall = base + facing.z * radius
				if tier == 0 and side in [0, 3]:
					items.get_or_add("Portal", []).append(Transform3D(facing, wall))
				var width = (radius + OVERHANG) * 2. / 4.7
				var support = facing.scaled_local(Vector3(width, 1., 1.))
				items.get_or_add("Tundal", []).append(Transform3D(support, wall + Vector3.UP * h))
			base.y += h + ROOF_RISE
			radius *= TIER_SCALE
		items.get_or_add("Gajura", []).append(Transform3D(Basis.IDENTITY, base))


static func stall(city, x, z, beads):
	var p = base(city, x, z, Vector3(2.24, 2.2, .94))
	if beads and (x == 291 or x == 304):
		shop_board(city, p + Vector3.UP * 2.69, Vector3.RIGHT, 1.8, 18 if x == 291 else 19)
	var seed = int(x - z)
	var shade = Color(CLOTH[seed % CLOTH.size()])
	city.box(p + Vector3.UP * .36, Vector3(1.12, .4, .47), TIMBER)
	for dx in [-1.08, 1.08]:
		city.box(p + Vector3(dx, 1.13, 0), Vector3(.043, 1.18, .043), TIMBER)
	var face = -1 if beads and z > -228 else 1
	for i in 8:
		var edge = p + Vector3(-1.28 + i * .32, 2.36, 0)
		var color = shade if i % 2 else shade.lightened(.28)
		for side in [-1, 1]:
			var lip = edge + Vector3(0, -.28, side * .81)
			var strip = Vector3.RIGHT * .32
			city.quad(edge, lip, lip + strip, edge + strip, color)
			city.box(lip + Vector3(.16, -.07, 0), Vector3(.16, .07, .012), color)
		if beads:
			var dye = Color(CLOTH[(seed + i) % CLOTH.size()])
			city.box(p + Vector3(i * .26 - .91, 1.47, 0), Vector3(.12, .68, .032), dye)
			for j in 7:
				city.box(
					p + Vector3(i * .26 - .91, .8 + j * .066, face * .24),
					Vector3(.126, .032, .2),
					Color(CLOTH[(i + j) % 6])
				)
			for j in 9:
				city.box(
					p + Vector3(i * .26 - 1.02 + j * .027, 1.95 - .04 * min(j, 8 - j), .055 * face),
					Vector3(.016, .019, .016),
					BRASS
				)
		else:
			var center = p + Vector3((i % 4) * .51 - .76, .76, (i / 4) * .45 - .22)
			var food = Color(["e57633", "a6bb44", "b5271c", "e9bd34", "60853f"][(seed + i) % 5])
			for j in 10:
				var a = Vector3.RIGHT.rotated(Vector3.UP, j * TAU / 10.)
				var b = Vector3.RIGHT.rotated(Vector3.UP, (j + 1) * TAU / 10.)
				var rim = center + Vector3.UP * .17
				var tip = rim + Vector3.UP * .14
				city.quad(center + a * .16, rim + a * .22, rim + b * .22, center + b * .16, Color("b18247"))
				city.quad(rim + a * .22, tip + a * .01, tip + b * .01, rim + b * .22, food)


static func thamel(city):
	# Park the cycle at the road edge beside the mapped rickshaw stand.
	var p = base(city, 482.65, -1143., Vector3(1.12, 2., 2.2))
	var metal = Color("2b3339")
	for offset in [Vector3(-.53, 0, .51), Vector3(.53, 0, .51), Vector3(0, 0, -.78)]:
		var hub = p + offset
		hub.y = city.height_at(hub.x, hub.z) + .33
		for i in 18:
			var a = Vector3.UP.rotated(Vector3.RIGHT, i * TAU / 18.)
			var b = Vector3.UP.rotated(Vector3.RIGHT, (i + 1) * TAU / 18.)
			city.quad(hub + a * .29, hub + a * .34, hub + b * .34, hub + b * .29, metal)
			city.quad(hub, hub + a * .3, hub + a * .3 + Vector3.RIGHT * .012, hub + Vector3.RIGHT * .012, metal)
		city.box(hub + Vector3.UP * .32, Vector3(.022, .32, .025), metal)
	city.box(p + Vector3(0, .57, -.22), Vector3(.06, .047, .61), BRASS)
	city.box(p + Vector3(0, .97, -.78), Vector3(.32, .034, .033), metal)
	city.box(p + Vector3(0, .74, -.14), Vector3(.11, .17, .09), metal)
	city.box(p + Vector3(0, .66, .51), Vector3(.51, .13, .32), Color("ae322a"))
	city.box(p + Vector3(0, 1.15, .8), Vector3(.53, .52, .054), Color("316859"))
	for side in [-1, 1]:
		city.box(p + Vector3(.5 * side, 1.19, .22), Vector3(.023, .47, .023), BRASS)
	city.box(p + Vector3(0, 1.69, .51), Vector3(.63, .081, .48), Color("bb3935"))
	# Colourful cloth flags sag between the upper floors on either side of Narsingh Chowk.
	for z in [-1145., -1139., -1135.]:
		var origin = Vector3(480.5, city.height_at(486., z) + 6., z)
		for i in 36:
			var a = i / 36.
			var b = (i + 1) / 36.
			var left = origin + Vector3(14. * a, -4.8 * a * (1 - a), 1.5 * a)
			var right = origin + Vector3(14. * b, -4.8 * b * (1 - b), 1.5 * b)
			city.quad(left, left + Vector3.UP * .024, right + Vector3.UP * .024, right, TIMBER)
			var drop = Vector3(0, -.49, .07 * sin(i))
			right = right.lerp(left, .07)
			var dye = Color(["354fa3", "ebe2c2", "cc3532", "248557", "e8b333"][i % 5])
			city.quad(left, left + drop, right + drop, right, dye)


static func panel(city, p, across, rise, color, kind := 0):
	var a = p - across * .5
	city.quad(a, a + rise, a + rise + across, a + across, color, kind)


static func shop_board(city, p, right, width, index):
	var across = right * width
	var depth = right.cross(Vector3.UP) * .065
	var rise = Vector3.UP * width * .375
	var foot = p - rise * .5
	panel(city, foot, across, depth, TIMBER)
	panel(city, foot + rise, across, depth, TIMBER)
	for side in [-1., 1.]:
		panel(city, foot + across * side * .5, depth, rise, TIMBER)
		panel(city, foot + depth * side * .5, across * side, rise, Color.WHITE, SIGN_START + index)


static func storefronts(city, ring, front):
	var a = ring[front[0]]
	var b = ring[(front[0] + 1) % ring.size()]
	var right = a.direction_to(b)
	var out = right.cross(Vector3.UP)
	var ids = front[1]
	var width = minf(3.55, a.distance_to(b) / ids.size() - .18)
	var across = right * width
	var up = Vector3.UP
	for i in ids.size():
		var id = ids[i]
		var p = a.lerp(b, (i + .5) / ids.size())
		p.y = city.height_at(p.x, p.z)
		# Recess the shop display behind the timber jambs.
		panel(city, p + out * .03 - up * .22, across, up * 2.72, TIMBER)
		panel(city, p + out * .055, across * .88, up * 2.18, Color("271d19"))
		for side in [-1, 1]:
			var jamb = p + across * side * .45
			panel(city, jamb + out * .14, across * .095, up * 2.32, Color("6e4332"))
			panel(city, jamb - across * side * .047, out * .15, up * 2.32, TIMBER)
		stock(city, p + out * .11, across, id)
		if id in [0, 2, 3, 4, 6, 8, 12, 15, 21, 22]:
			var arm = p + up * 3.62 + across * .32
			panel(city, arm + out * .88, out * 1.76, up * .057, TIMBER)
			panel(city, arm + out * .88, out * 1.76, right * .08, TIMBER)
			shop_board(city, arm + out * .91 - up * .31, out, 1.65, id)
		else:
			shop_board(city, p + up * 2.77 + out * .10, right, 2.28, id)
		var shade = Color(CLOTH[id % CLOTH.size()])
		var stripe = Color("e9d5a1") if id % 3 == 0 else shade.lightened(.17)
		var drop = out * 1.02 - up * .25
		for k in 10:
			var edge = p + up * 2.45 + across * ((k - 4.5) * .1)
			var cloth = shade if k % 2 else stripe
			panel(city, edge, across * .1, drop, cloth)
			panel(city, edge + drop, across * .1, -up * .12, cloth)


static func stock(city, p, across, id):
	var up = Vector3.UP
	var out = across.normalized().cross(up)
	var left = p - across * .39
	# Draped fabric, a framed travel poster or shelves of packets and jars.
	if id in [7, 14, 15, 16, 17, 22]:
		for i in 7:
			var edge = left + across * (.05 + i * .081) + up * 1.99
			var dye = Color(CLOTH[(i + id) % CLOTH.size()])
			var drop = up * (1.35 + .09 * ((i + id) % 4))
			panel(city, edge, across * .078, -drop, dye, GOODS)
			for y in [.08, .14, 1.19]:
				panel(city, edge - up * y + out * .008, across * .078, up * .026, BRASS, GOODS)
	elif id in [0, 1, 5, 6]:
		var frame = left + across * .22 + up * .97
		var w = across * .4
		panel(city, frame, w, up * .92, Color("f7dfae"), GOODS)
		panel(city, frame + out * .01 + up * .06, w * .92, up * .80, Color("608897"), GOODS)
		for i in 3:
			var foot = frame + up * .12 + out * (.02 + i * .01) + w * (i - 1) * .22
			var peak = foot + up * (.61 if i == 1 else .4)
			city.quad(foot - w * .21, peak, peak + w * .016, foot + w * .21, Color("fff2d6"), GOODS)
		panel(city, frame - up * .97, across * .51, up * .81, Color("825036"))
		panel(city, frame - up * .16, across * .53, up * .066, BRASS)
	else:
		var books = id in [4, 20]
		for level in 4:
			var shelf = left + across * .255 + up * (.39 + .396 * level)
			panel(city, shelf + out * .05, across * .54, up * .052, Color("bc8455"))
			for k in 10:
				var item = shelf + across * ((k - 4.5) * .051) + up * .052
				var dye = Color(CLOTH[(k * 3 + level + id + k / 3) % CLOTH.size()])
				var h = .19 + (id + k + level) % 4 * .045
				var w = across * .044
				panel(city, item, w, up * h, dye, GOODS)
				if not books:
					panel(city, item + up * h, w * .78, up * .035, BRASS, GOODS)
					panel(city, item + out * .008 + up * .07, w, up * .068, Color("f4daaa"), GOODS)
	panel(city, p + up * 2.06, across * .3, up * .03, Color("ebd9bb"), 6)


static func contact_shadow():
	var shade = GradientTexture2D.new()
	shade.fill = GradientTexture2D.FILL_RADIAL
	shade.fill_from = Vector2(.5, .5)
	shade.fill_to = Vector2(1., .5)
	shade.gradient = Gradient.new()
	shade.gradient.colors = PackedColorArray([Color("120c09c8"), Color("120c0900")])
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = shade
	var plane = PlaneMesh.new()
	plane.material = mat
	plane.size = Vector2(1.1, 2.45)
	return plane


static func park_bikes(city):
	var shade = contact_shadow()
	var paints = []
	var colors = [Color("b92a2a"), Color("245386"), Color("31303a"), Color("36817a")]
	for i in PARKING.size():
		var place = PARKING[i]
		var bike = preload("res://models/motorbike.glb").instantiate()
		var p = Vector3(place[0], 0., place[1])
		var axis = Basis(Vector3.UP, deg_to_rad(place[2]))
		var wheel = axis.z * .655
		var front = city.height_at(p.x - wheel.x, p.z - wheel.z)
		var rear = city.height_at(p.x + wheel.x, p.z + wheel.z)
		p.y = (front + rear) * .5
		bike.transform = Transform3D(axis * Basis(Vector3.RIGHT, atan2(front - rear, 1.31)), p)
		var paint = bike.get_node("paint")
		if i < colors.size():
			var material = paint.mesh.surface_get_material(0).duplicate()
			material.albedo_color = colors[i]
			paints.append(material)
		paint.material_override = paints[i % paints.size()]
		var shadow = MeshInstance3D.new()
		shadow.mesh = shade
		shadow.position.y = .025
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bike.add_child(shadow)
		for part in bike.get_children():
			part.visibility_range_end = 90.
		city.add_child(bike)
		city.obstacle(p, Vector3(.8, 1.3, 1.95), place[2]).add_to_group("parked_bikes")
