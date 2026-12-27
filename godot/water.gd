extends Node

# Wave speed 2.4 m/s, 18 cm cells. The 30 Hz Courant number stays below 1/sqrt(2).
const SIDE = 96
const STEP = .18
const DT = 1. / 30.
const SPAN = SIDE * STEP
const WAVE = (2.4 * DT / STEP) ** 2
var pixel_scale: Vector2
var mask_origin: Vector2
var bank_limit := 0.

var tiles := {}
var samples = PackedVector3Array()
var nearby = PackedVector3Array()
var last = Vector3.INF
var city
var mirror = SubViewport.new()
var eye = Camera3D.new()
var plane := INF
var front := PackedFloat32Array()
var back := PackedFloat32Array()
var wet := PackedByteArray()
var origin := Vector2.ZERO
var current := Vector2.ZERO
var remaining := 0.
var elapsed := 0.
var field: ImageTexture


func setup(map):
	city = map
	var district = city.districts
	pixel_scale = Vector2(district.size) / district.bounds.size
	var data = FileAccess.open("res://map/water.bin", FileAccess.READ)
	while data.get_position() < data.get_length():
		var tile = Vector2i(data.get_16(), data.get_16())
		var pixel = tile * 16 + Vector2i(data.get_16(), data.get_16())
		tiles[tile] = data.get_buffer(512)
		var p = district.bounds.position + (Vector2(pixel) + Vector2(.5, .5)) / pixel_scale
		var level = city.terrain_height(p.x, p.y)
		if city.rani_cut.has_point(p):
			level = city.pond_level
		samples.append(Vector3(p.x, level, p.y))
	front.resize(SIDE * SIDE)
	back.resize(SIDE * SIDE)
	wet.resize(SIDE * SIDE)
	field = ImageTexture.create_from_image(height_image())
	city.ground.set_shader_parameter("splash", field)
	city.ground.set_shader_parameter("splash_size", SPAN)
	mirror.handle_input_locally = false
	mirror.gui_disable_input = true
	mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	mirror.positional_shadow_atlas_size = 0
	eye.cull_mask = 1
	eye.far = 550.
	add_child(mirror)
	mirror.add_child(eye)
	city.ground.set_shader_parameter("reflection", mirror.get_texture())


func height_image():
	return Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RF, front.to_byte_array())


# The index is the district atlas's water and flow channels, in 16-pixel squares.
func sample(point: Vector2) -> Vector2:
	return sample_pixel(Vector2i(((point - city.districts.bounds.position) * pixel_scale).floor()))


func sample_pixel(coord: Vector2i) -> Vector2:
	if coord.x < 0 or coord.y < 0:
		return Vector2.ZERO
	var tile = tiles.get(coord / 16)
	if tile == null:
		return Vector2.ZERO
	var i = 2 * ((coord.y % 16) * 16 + coord.x % 16)
	return Vector2(tile[i], tile[i + 1])


# Match flow_texel and flow_at in water.gdshaderinc, including slower high-water margins.
func flow_texel(coord: Vector2i) -> Vector2:
	var channel = sample_pixel(coord)
	if channel.x == 0. or channel.x == 255.:
		return Vector2.ZERO
	var speed = 1. if channel.x == 198. else (.4 if channel.y else 0.)
	return Vector2.from_angle((channel.y / 127.5 - 1.) * PI) * speed


func flow_at(point: Vector2) -> Vector2:
	var p = (point - city.districts.bounds.position) * pixel_scale - Vector2(.5, .5)
	var cell = Vector2i(p.floor())
	var f = p - Vector2(cell)
	var a = flow_texel(cell).lerp(flow_texel(cell + Vector2i.RIGHT), f.x)
	var b = flow_texel(cell + Vector2i.DOWN).lerp(flow_texel(cell + Vector2i.ONE), f.x)
	return a.lerp(b, f.y)


func reflect_view(camera, detail):
	var pos = camera.global_position
	if pos.distance_squared_to(last) > 12. * 12.:
		last = pos
		nearby.clear()
		for point in samples:
			if point.distance_squared_to(pos) < 310. * 310.:
				nearby.append(point)
	var best = (145. + 75. * detail) ** 2
	plane = INF
	for point in nearby:
		var dist = point.distance_squared_to(pos)
		if dist < best and pos.y > point.y and (dist < 16. * 16. or camera.is_position_in_frustum(point)):
			plane = point.y
			best = dist
	if pos.distance_squared_to(city.basin) < 45. * 45. and camera.is_position_in_frustum(city.basin):
		plane = city.basin.y
	var visible = is_finite(plane)
	city.ground.set_shader_parameter("mirror_level", plane if visible else -5000.)
	if not visible or DisplayServer.get_name() == "headless":
		mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var size = camera.get_viewport().get_visible_rect().size
	var width = [368, 640, 960, 1280][detail]
	mirror.size = Vector2i(width, roundi(width * size.y / size.x))
	eye.fov = camera.fov
	# Reflect all three axes, then invert the up axis to restore a right-handed camera.
	var basis = camera.global_basis
	var flip = Vector3(1, -1, 1)
	eye.transform = Transform3D(
		Basis(basis.x * flip, -basis.y * flip, basis.z * flip), Vector3(pos.x, 2. * plane - pos.y, pos.z)
	)
	mirror.render_target_update_mode = SubViewport.UPDATE_ONCE


func click(camera, screen, rain):
	var start = camera.project_ray_origin(screen)
	var ray = camera.project_ray_normal(screen)
	var query = PhysicsRayQueryParameters3D.create(start, start + ray * 340., 1)
	var hit = camera.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit or not hit.collider.has_meta("terrain"):
		return
	var point = Vector2(hit.position.x, hit.position.z)
	# Rani Pokhari has a separate, recessed surface below the walking floor.
	if Geometry2D.is_point_in_polygon(point, city.water[city.RANI]):
		if ray.y >= 0.:
			return
		var water = start + ray * ((city.pond_level - start.y) / ray.y)
		point = Vector2(water.x, water.z)
		if not Geometry2D.is_point_in_polygon(point, city.water[city.RANI]):
			return
		var deck = Geometry2D.get_closest_point_to_segment(point, city.bridge[0], city.bridge[1])
		if point.distance_to(deck) < 1.6:
			return
	disturb(point, rain)


func disturb(point: Vector2, rain: float):
	var channel = sample(point)
	var limit = lerpf(170., 103., rain)
	if channel.x < limit:
		return false
	var center = Vector2i((point - origin) / STEP)
	if remaining <= 0. or not Rect2i(23, 23, SIDE - 46, SIDE - 46).has_point(center):
		front.fill(0.)
		back.fill(0.)
		center = Vector2i(SIDE / 2, SIDE / 2)
		origin = point - (Vector2(center) + Vector2(.5, .5)) * STEP
		current = flow_at(point)
		update_banks(limit)
	# A short depression surrounded by a raised rim displaces water without adding a net wave.
	for y in range(-5, 6):
		for x in range(-5, 6):
			var i = (center.y + y) * SIDE + center.x + x
			var r = (x * x + y * y) * .38
			front[i] += .115 * (r - 1.) * exp(-r) * wet[i]
	remaining = 4.
	field.update(height_image())
	city.ground.set_shader_parameter("splash_origin", origin)
	city.ground.set_shader_parameter("splash_on", true)
	return true


# Keep the banks fixed in world space as the simulated patch travels downstream.
func update_banks(limit: float):
	mask_origin = origin
	bank_limit = limit
	for y in SIDE:
		var last_x = -1
		var water = false
		for x in SIDE:
			var p = origin + Vector2(x + .5, y + .5) * STEP
			var pixel = floori((p.x - city.districts.bounds.position.x) * pixel_scale.x)
			if pixel != last_x:
				water = sample(p).x >= limit
				last_x = pixel
			var i: int = y * SIDE + x
			wet[i] = int(water)
			if not water:
				front[i] = 0.
				back[i] = 0.


func advance(delta: float, rain: float):
	if remaining <= 0.:
		return
	elapsed += minf(.1, delta)
	if elapsed < DT:
		return
	while elapsed >= DT:
		elapsed -= DT
		remaining = maxf(0., remaining - DT)
		current = flow_at(origin + Vector2.ONE * (SIDE / 2 + .5) * STEP)
		origin += current * (.65 + 1.25 * rain) * DT
		var limit = lerpf(170., 103., rain)
		if origin.distance_squared_to(mask_origin) > .36 or (limit <= 148.) != (bank_limit <= 148.):
			update_banks(limit)
		for y in range(1, SIDE - 1):
			for x in range(1, SIDE - 1):
				var i: int = y * SIDE + x
				if not wet[i]:
					continue
				# No flux through the bank. Absorb outgoing waves at the edge of the local grid.
				var h := front[i]
				var laplace := (
					(front[i - 1] - h) * wet[i - 1] + (front[i + 1] - h) * wet[i + 1]
					+ (front[i - SIDE] - h) * wet[i - SIDE] + (front[i + SIDE] - h) * wet[i + SIDE]
				)
				var edge = mini(mini(x, SIDE - 1 - x), mini(y, SIDE - 1 - y))
				back[i] = h + (h - back[i]) * minf(.967, .60 + .054 * edge) + WAVE * laplace
		var tmp = front
		front = back
		back = tmp
	field.update(height_image())
	city.ground.set_shader_parameter("splash_origin", origin)
	city.ground.set_shader_parameter("splash_on", remaining > 0.)
