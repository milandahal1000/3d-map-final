# Ghantaghar as seen across Rani Pokhari in refs/rani_pokhari/002 and 008.
# Estimated proportions from the 7.6 m short edge of OSM way 194744621.
const WHITE = Color("f1eee5")
const GOLD = Color("dcac59")
const INK = Color("302b2c")


static func build(city, pivot: Vector3, tile_seed: float):
	var up = Vector3.UP
	var trim = Color("d7c7aa")
	trim.a = tile_seed
	var plaster = Color(WHITE, tile_seed)
	city.box(pivot + up * 2.75, Vector3(3.8, 3.25, 6.1), trim, -6)
	city.box(pivot + up * 16., Vector3(3.72, 12., 3.72), plaster, -6)
	for band in [[27.45, 3.98, .15], [27.92, 4.22, .34], [28.53, 4.4, .3], [31.23, 5.18, .23]]:
		city.box(pivot + up * band[0], Vector3(band[1], band[2], band[1]), trim)
	for i in 4:
		var out = Vector3.BACK.rotated(up, i * PI / 2.)
		var right = up.cross(out)
		var wall = pivot + out * 3.72
		city.box(wall + up * 22.47, right.abs() * 1.64 + up * .29 + out.abs() * .066, GOLD)
		city.box(
			pivot + up * 2.36 + out * (6.1 if i % 2 == 0 else 3.8),
			right.abs() * 1.22 + up * 2.37 + out.abs() * .07,
			INK
		)
		for j in [-1, 0, 1]:
			var bay = wall + right * j * 1.22
			var width = right.abs() * .33 + out.abs() * .035
			city.box(bay + up * 14., width + up * 7.6, GOLD)
			for h in [8.4, 16.65]:
				city.box(bay + up * h + out * .042, width + up * 1.27, INK)
			city.box(pivot + up * 29.9 + out * 2.8 + right * j * 1.94, Vector3(.32, 1.17, .32), WHITE)
		var center = wall + up * 25. + out * .05
		for step in 24:
			var a = up.rotated(-out, step * TAU / 24.)
			var b = up.rotated(-out, (step + 1) * TAU / 24.)
			city.quad(center + a * 1.3, center + a * 1.49, center + b * 1.49, center + b * 1.3, GOLD)
			if step % 2 == 0:
				var tick = center + a * 1.03
				city.quad(tick, tick + a * .26, tick + b * .26, tick + (b - a) * .26, INK)
		# Fixed hands for the backdrop.
		for hand in [up * .49 - right * .61, right * .88 + up * .51]:
			var edge = out.cross(hand).normalized() * .088
			city.quad(center - edge, center + edge, center + hand + edge, center + hand - edge, INK)
	city.box(pivot + up * 30., Vector3(2.17, .94, 2.17), INK)
	city.box(pivot + up * 32., Vector3(2.46, .55, 2.46), trim)
	for i in 16:
		var a = Vector3.RIGHT.rotated(up, i * TAU / 16.)
		var b = Vector3.RIGHT.rotated(up, (i + 1) * TAU / 16.)
		var last = pivot + up * 32.54
		var r = 2.95
		for j in range(1, 7):
			var next = pivot + up * (32.54 + 3. * sin(j * PI / 12.))
			var radius = maxf(.08, 2.95 * cos(j * PI / 12.))
			city.quad(last + a * r, next + a * radius, next + b * radius, last + b * r, plaster, -6)
			last = next
			r = radius
	city.box(pivot + up * 36.21, Vector3(.18, .82, .18), GOLD)
