extends RefCounted

# Illustrative street details around mapped market areas and shrine nodes.
const TIMBER = Color("512c21")
const BRASS = Color("dda94a")
const CLOTH = ["bd4037", "2b7679", "e9b345", "a13567", "378b54", "3a5397"]


static func build(city):
	# The Annapurna point sits on the edge of Siddhidas Marga. Set the base back from the lane.
	shrine(city, 573.5, -389.8, 3.3, 3.3, 3)
	shrine(city, 562.33, -399.23, 3.15, 3.15, 2)
	shrine(city, 287.5, -235., 5., 12., 1)
	for point in [[550, -392], [553, -392.5], [551, -389], [560, -384], [570.9, -392.5], [575, -394], [578, -394]]:
		stall(city, point[0], point[1], false)
	for point in [[302, -230], [305, -231], [304, -226], [301, -226], [291, -242.5], [293.8, -242], [283.2, -226]]:
		stall(city, point[0], point[1], true)
	thamel(city)


static func base(city, x, z, size):
	var p = Vector3(x, city.height_at(x, z), z)
	city.select_block(p)
	city.obstacle(p, size)
	return p


static func shrine(city, x, z, width, depth, tiers):
	var size = Vector3(width, 0, depth)
	var p = base(city, x, z, size + Vector3.UP * 8.)
	city.box(p, size * .5 + Vector3.UP * .27, Color("91816d"))
	var y = .27
	for i in tiers:
		var h = 5.5 if tiers == 1 else (2.5 if i == 0 else 1.25)
		var r = size * .44
		var corners = [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]
		var floor_pos = p + Vector3.UP * y
		var eave = floor_pos + Vector3.UP * h
		var ridge = eave + Vector3.UP * (1.65 if tiers == 1 else 1.08)
		var outer = r + Vector3(.93, 0, .93)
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
				Color("a35838"),
				1,
				bays,
				2. if tiers == 1 else 1.
			)
			city.quad(
				eave + outer * a,
				ridge + inner * a,
				ridge + inner * b,
				eave + outer * b,
				Color("b14d34") if tiers == 1 else BRASS,
				5,
				bays * 2.,
				2.
			)
			for k in int(bays):
				var side = a.lerp(b, k / bays)
				city.box(floor_pos + side * r + Vector3.UP * h * .5, Vector3(.075, h * .5, .075), TIMBER)
				city.box(eave + side * r - Vector3.UP * .34, Vector3(.11, .09, .11), BRASS)
			var count = roundi((outer * (b - a)).length() / .38)
			for k in count:
				var bell = eave + outer * a.lerp(b, float(k) / count) - Vector3.UP * .23
				city.box(bell, Vector3(.037, .085, .037), BRASS)
		city.box(eave - Vector3.UP * .09, outer + Vector3.UP * .09, Color("962e21"))
		city.box(eave - Vector3.UP * .25, r + Vector3(.25, .07, .25), TIMBER)
		city.box(ridge, inner + Vector3.UP * .075, BRASS)
		if tiers > 1 and i == 0:
			for side in [-1, 1]:
				city.box(p + Vector3(-r.x - .08, 1.41, side * .73), Vector3(.08, 1.12, .07), BRASS)
				city.box(p + Vector3(side * .73, 1.41, r.z + .08), Vector3(.07, 1.12, .08), BRASS)
			city.box(p + Vector3(-r.x - .08, 2.45, 0), Vector3(.13, .12, .92), BRASS)
			city.box(p + Vector3(0, 2.45, r.z + .08), Vector3(.92, .12, .13), BRASS)
		if tiers == 1:
			# Akash Bhairab's projecting timber balcony on the east frontage.
			city.box(p + Vector3(2.48, 3, 0), Vector3(.42, .1, 5.31), TIMBER)
			for k in range(-12, 13):
				city.box(p + Vector3(2.84, 3.42, k * .425), Vector3(.04, .37, .04), BRASS if k % 3 == 0 else TIMBER)
			city.box(p + Vector3(2.84, 3.79, 0), Vector3(.07, .07, 5.24), TIMBER)
		size *= .68
		y = ridge.y - p.y
	for j in 5:
		var radius = .25 - j * .046
		city.box(p + Vector3(0, y + .11 + j * .22, 0), Vector3(radius, .12, radius), BRASS)


static func stall(city, x, z, beads):
	var p = base(city, x, z, Vector3(2.24, 2.2, .94))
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
	for xz in [[481.6, -1148, -1], [481.4, -1144, -1], [493.45, -1144, 1], [493.32, -1141, 1]]:
		var x = xz[0]
		var z = xz[1]
		var side = xz[2]
		var sign = Vector3(x - side * .72, city.height_at(x, z) + 3.45, z)
		var color = Color(CLOTH[abs(int(z)) % 6])
		city.box(sign - Vector3.UP * .8, Vector3(.86, .074, 1.42), color)
		city.box(sign, Vector3(.87, .38, .065), color)
		var peak = sign + Vector3(.02, .26, -.071)
		var low = sign + Vector3(-.65, -.22, -.071)
		city.quad(low, peak, peak + Vector3.RIGHT * .03, low + Vector3.RIGHT * .95, Color.WHITE)
		peak += Vector3(.35, -.13, -.003)
		low.z -= .003
		city.quad(
			low + Vector3.RIGHT * .61, peak, peak + Vector3.RIGHT * .03, low + Vector3.RIGHT * 1.32, Color("efe0a1")
		)
