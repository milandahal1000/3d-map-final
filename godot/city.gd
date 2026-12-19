extends Node3D

enum Period { BEFORE, AFTER, REBUILT }

# One unit is one metre. UTM north is -Z. Roof indices reference unclosed rings.
const Markets = preload("res://markets.gd")
const FACADE = preload("res://facade.gdshader")
const GROUND = preload("res://ground.gdshader")
const BRICK = ["a65940", "b66647", "964c39", "b97457", "975842", "b06a50"]
const RCC = ["dfbe94", "cfa898", "ded1b4", "a9b5ac", "c7bb9d", "bea392", "d5987e", "cfb985", "9aafb1"]
const WOOD = Color("4d3026")
const ROOF = Color("994832")
const RANI = "way/21565774"
const PODIUM_RADIUS = 13.5
const PINS = {
	"rani_pokhari": [874.46, 426.61, -2.32, 12., "way/112448570"],
	"sundhara": [581.4, -342.9, -13.43, 1., "way/70954208"],
	"dharahara": [522.77, -370.86, -4., 61.88, "way/196249779"],
	"kasthamandap": [-75.84, 11.65, -11.09, 17.2, "way/183558418"],
	"maju_dega": [-35.67, 45.75, -17.5, 23.54, "way/183562980"],
	"trailokya": [-22.52, 10.51, -11.8, 17.35, "way/111984928"],
	"narayan": [-23.24, 65.29, -22.24, 15.6, "way/111984927"],
	"hanuman_dhoka": [82.427, 53.992, -12., 14., "relation/2678582"],
	"basantapur_tower": [96.495, -.064, -12., 26., "node/2659104416"],
	"gaddi_baithak": [29.101, 18.351, -12., 15., "way/247501389"],
	"kumari_ghar": [-7.30, -14.51, -10.99, 10., "relation/2688997"],
	"taleju": [138.64, 110.98, -13.44, 36.6, "way/200398438"],
	"jagannath": [67.77, 88.93, -11.33, 12.6, "way/169429518"],
	"kal_bhairav": [55.94, 102.24, -20.2, 5.8, "way/196261745"]
}
var districts = preload("res://districts.gd").new()
var grid: Dictionary
var ground = ShaderMaterial.new()
var facade = ShaderMaterial.new()
var halos = MultiMeshInstance3D.new()
var landmarks = PINS.duplicate()
var neighborhoods := {}
var entries := {}
var overview: Rect2
var pins := {}
var models := {}
var period := Period.BEFORE
var after: bool:
	get:
		return period == Period.AFTER
var rebuilt: bool:
	get:
		return period == Period.REBUILT
var tower: Vector3
var water = {}
var bridge = PackedVector2Array()
var bounds: Rect2
var extent: Rect2
var picks := {}
var blocks := {}
var wall_faces := PackedVector3Array()
var batch: SurfaceTool
var count := 0


func _ready():
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://map/city.json"))
	grid = data.grid
	bounds = Rect2(grid.bounds[0], grid.bounds[1], grid.bounds[2], grid.bounds[3])
	var limits = grid.extent
	extent = Rect2(limits[0], -limits[3], limits[2] - limits[0], limits[3] - limits[1])
	var view = grid.overview
	overview = Rect2(view[0], view[1], view[2], view[3])
	var regions = PackedVector4Array()
	data.buildings.append_array(data.district_details)
	for key in data.valley:
		var patch = data.valley[key]
		landmarks[key] = patch.pin
		entries[key] = patch.spawn
		var r = patch.bounds
		regions.append(Vector4(r[0], r[1], r[2], r[3]))
		neighborhoods[key] = Rect2(r[0], r[1], r[2], r[3])
		extent = extent.merge(neighborhoods[key])
		data.buildings.append_array(patch.buildings)
	for id in data.water:
		var ring = PackedVector2Array()
		for point in data.water[id]:
			ring.append(Vector2(point[0], -point[1]))
		water[id] = ring
	for point in data.bridge:
		bridge.append(Vector2(point[0], -point[1]))
	facade.shader = FACADE
	facade.set_shader_parameter("shop_signs", preload("res://map/shop_signs.png"))
	ground.shader = GROUND
	ground.set_shader_parameter("site_cover", preload("res://map/sites_cover.png"))
	ground.set_shader_parameter("sites", regions)
	ground.set_shader_parameter("cover", preload("res://map/cover.png"))
	ground.set_shader_parameter("shade", preload("res://map/shade.png"))
	add_child(districts)
	districts.setup(data)
	ground.set_shader_parameter("regional_cover", preload("res://map/regional_cover.png"))
	ground.set_shader_parameter(
		"region",
		Vector4(
			districts.bounds.position.x,
			districts.bounds.position.y,
			districts.bounds.size.x,
			districts.bounds.size.y
		)
	)
	count = districts.building_count
	terrain()
	var replaced = {"way/194744621": true}
	for key in landmarks:
		var p = landmarks[key]
		pins[key] = Vector3(p[0], height_at(p[0], -p[1]), -p[1])
		var variants = []
		picks[key] = []
		for suffix in ["", "_after", "_today"]:
			var path = "res://models/" + key + suffix + ".glb"
			if ResourceLoader.exists(path):
				var model = load(path).instantiate()
				add_child(model)
				model.visible = suffix.is_empty()
				model.position = pins[key]
				model.rotation.y = deg_to_rad(p[2])
				if key == "dharahara" and suffix == "_today":
					# Preserve the separation between OSM markers in the April 2015 frame.
					tower = pins[key] + Vector3(29.53, 0., 7.56)
					tower.y = height_at(tower.x, tower.z)
					model.position = tower
					var memorial = preload("res://models/dharahara_memorial.glb").instantiate()
					model.add_child(memorial)
					memorial.global_position = pins[key]
				variants.append(model)
				# Layer two is for mouse picking only.
				var body = StaticBody3D.new()
				body.collision_layer = 2 if model.visible else 0
				body.collision_mask = 0
				body.set_meta("landmark", key)
				model.add_child(body)
				for mesh in model.find_children("*", "MeshInstance3D", true, false):
					mesh.visibility_range_end = districts.VIEW_DISTANCE
					var shape = CollisionShape3D.new()
					shape.shape = mesh.mesh.create_trimesh_shape()
					shape.transform = model.global_transform.affine_inverse() * mesh.global_transform
					body.add_child(shape)
				picks[key].append(body)
		if not variants.is_empty():
			models[key] = variants
			if key != "hanuman_dhoka":
				replaced[p[4]] = true
				if key == "dharahara":
					replaced["way/257438046"] = true
	for b in data.buildings:
		building(b, replaced.has(b.id))
		count += 1
	utilities(data.poles)
	Markets.build(self)
	pond_edge()
	for group in blocks.values():
		var node = MeshInstance3D.new()
		node.mesh = group.commit()
		node.visibility_range_end = districts.VIEW_DISTANCE
		node.material_override = facade
		add_child(node)
	blocks.clear()
	batch = null
	# The mapped temple is the tower at the top of the much larger Taleju plinth.
	obstacle(pins.taleju, Vector3(40., 13., 40.), PINS.taleju[2])
	obstacle(pins.kal_bhairav, Vector3(5.3, 4., 3.45), PINS.kal_bhairav[2])
	obstacle(pins.sundhara, Vector3(26., 1., 26.), PINS.sundhara[2])
	obstacle(pins.bhaktapur, Vector3(9.6, 4, 9.6), landmarks.bhaktapur[2])
	obstacle(
		pins.bhaktapur + Vector3(0, 0, -7.7).rotated(Vector3.UP, deg_to_rad(landmarks.bhaktapur[2])),
		Vector3(8, 5, 5.8),
		landmarks.bhaktapur[2]
	)
	obstacle(
		pins.patan + Vector3(13.68, 0, 0).rotated(Vector3.UP, deg_to_rad(landmarks.patan[2])),
		Vector3(1.4, 7, 1.4),
		landmarks.patan[2]
	)
	add_child(collider(wall_faces))
	wall_faces.clear()
	forest(data.trees)


func change_time(value: Period):
	period = value
	for key in models:
		var variants = models[key]
		# The rebuilt view changes two sites against the pre-quake map.
		var active = period if period < variants.size() else Period.BEFORE
		for i in variants.size():
			variants[i].visible = i == active
			picks[key][i].collision_layer = 2 if i == active else 0


func location(key):
	return tower if rebuilt and key == "dharahara" else pins[key]


func on_podium(pos: Vector2):
	return pos.distance_to(Vector2(tower.x, tower.z)) < PODIUM_RADIUS + .32


func pick(camera, screen):
	var start = camera.project_ray_origin(screen)
	var ray = PhysicsRayQueryParameters3D.create(start, start + camera.project_ray_normal(screen) * 1600., 2)
	var hit = get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.collider.get_meta("landmark") if hit else ""


func blocked(pos):
	if rebuilt and on_podium(pos):
		return true
	for id in water:
		if Geometry2D.is_point_in_polygon(pos, water[id]):
			if id != RANI:
				return true
			var deck = Geometry2D.get_closest_point_to_segment(pos, bridge[0], bridge[1])
			return pos.distance_to(deck) > 1.05
	for key in neighborhoods:
		if neighborhoods[key].has_point(pos):
			return key == "boudha" and pos.distance_to(Vector2(pins.boudha.x, pins.boudha.z)) < 49.
	return districts.blocked(pos)


func pond_edge():
	var ring = water[RANI]
	var level = pins.rani_pokhari.y
	select_block(pins.rani_pokhari)
	for i in range(1, ring.size()):
		var a = Vector3(ring[i - 1].x, level, ring[i - 1].y)
		var b = Vector3(ring[i].x, level, ring[i].y)
		quad(a - Vector3.UP * 2.7, a, b, b - Vector3.UP * 2.7, Color("8a5943"))
		var out = (b - a).normalized().cross(Vector3.UP) * .4
		var lip = Vector3.UP * .11
		quad(a, a + lip, b + lip, b, Color("bbab92"))
		quad(a + lip, a + out + lip, b + out + lip, b + lip, Color("ded5c4"))
		# Leave the bridge entrance open in the white railing around the bank.
		var start = a + out
		var end = b + out
		var direction = (b - a).normalized()
		if ring[i - 1] == bridge[0]:
			start += direction * 2.
		if ring[i] == bridge[0]:
			end -= direction * 2.
		var plaster = Color("eee7d6")
		for rise in [.24, .56, .88]:
			var base = Vector3.UP * rise
			quad(start + base, start + base + lip, end + base + lip, end + base, plaster)
		var bays = ceili(start.distance_to(end) / .87)
		for j in bays + 1:
			box(start.lerp(end, float(j) / bays) + Vector3.UP * .48, Vector3(.061, .57, .061), plaster)
		for drop in [.25, 2.17]:
			var offset = Vector3.DOWN * drop - out * .06
			quad(a + offset, a + offset + lip, b + offset + lip, b + offset, Color("bfad90"))


func height_at(x: float, z: float) -> float:
	var i = clampi(grid.east.bsearch(x, false) - 1, 0, grid.east.size() - 2)
	var j = clampi(grid.south.bsearch(z, false) - 1, 0, grid.south.size() - 2)
	var u: float = i + (x - grid.east[i]) / (grid.east[i + 1] - grid.east[i])
	var v: float = j + (z - grid.south[j]) / (grid.south[j + 1] - grid.south[j])
	var a = grid.y[j]
	var b = grid.y[j + 1]
	# Same diagonal as the rendered triangles.
	if (u - i) + (v - j) <= 1.:
		return a[i] + (a[i + 1] - a[i]) * (u - i) + (b[i] - a[i]) * (v - j)
	return b[i + 1] + (b[i] - b[i + 1]) * (1. - u + i) + (a[i + 1] - b[i + 1]) * (1. - v + j)


func obstacle(pos: Vector3, size: Vector3, yaw := 0.):
	var body = StaticBody3D.new()
	var box_col = CollisionShape3D.new()
	box_col.shape = BoxShape3D.new()
	box_col.shape.size = size
	body.position = pos + Vector3.UP * (size.y * .5)
	body.rotation.y = deg_to_rad(yaw)
	body.add_child(box_col)
	add_child(body)


func collider(faces: PackedVector3Array):
	var body = StaticBody3D.new()
	var col = CollisionShape3D.new()
	col.shape = ConcavePolygonShape3D.new()
	col.shape.backface_collision = true
	col.shape.set_faces(faces)
	body.add_child(col)
	return body


func terrain():
	var openings = []
	for cut in grid.cuts:
		var first = cut.rim[0]
		var last = cut.rim[2]
		openings.append(Rect2(first[0], first[1], last[0] - first[0], last[1] - first[1]))
	# Let the renderer cull terrain behind the camera and outside the view.
	for z in range(0, grid.south.size() - 1, 64):
		for x in range(0, grid.east.size() - 1, 64):
			terrain_patch(x, z, openings)
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var offset = 0
	for cut in grid.cuts:
		var level = height_at(cut.rim[0][0], cut.rim[0][1])
		for point in cut.rim:
			tool.set_uv2(Vector2.ZERO)
			tool.set_uv((Vector2(point[0], point[1]) - bounds.position) / bounds.size)
			tool.set_uv2(Vector2.ZERO)
			tool.add_vertex(Vector3(point[0], level, point[1]))
		for index in cut.faces:
			tool.add_index(offset + int(index))
		offset += cut.rim.size()
		if cut.site == "rani_pokhari":
			for point in cut.rim.slice(0, 4):
				tool.set_uv2(Vector2.ONE)
				tool.add_vertex(Vector3(point[0], level - 2.65, point[1]))
			for index in [0, 1, 3, 3, 1, 2]:
				tool.add_index(offset + index)
			offset += 4
	ground_surface(tool)


func terrain_patch(x0, z0, openings):
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width = mini(65, grid.east.size() - x0)
	var depth = mini(65, grid.south.size() - z0)
	var floor_faces = PackedVector3Array()
	var verts = PackedVector3Array()
	var playable = extent.grow(40.)
	for j in depth:
		for i in width:
			var x = grid.east[x0 + i]
			var z = grid.south[z0 + j]
			var v = Vector3(x, grid.y[z0 + j][x0 + i], z)
			verts.append(v)
			tool.set_uv((Vector2(x, z) - bounds.position) / bounds.size)
			tool.set_uv2(Vector2.ZERO)
			tool.add_vertex(v)
			if i == 0 or j == 0:
				continue
			var a = j * width + i
			var center = Vector2(x + grid.east[x0 + i - 1], z + grid.south[z0 + j - 1]) * .5
			var cut_out = false
			for opening in openings:
				if opening.has_point(center):
					cut_out = true
					break
			# Keep the walking floor at bridge level even where the visual surface has a cutout.
			var on_map = playable.has_point(center)
			for index in [a - width - 1, a - width, a - 1, a - 1, a - width, a]:
				if not cut_out:
					tool.add_index(index)
				if on_map:
					floor_faces.append(verts[index])
	ground_surface(tool)
	if not floor_faces.is_empty():
		add_child(collider(floor_faces))


func ground_surface(tool):
	tool.generate_normals()
	var node = MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = ground
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func vertex(a: Vector3, uv: Vector2):
	batch.set_uv(uv)
	batch.add_vertex(a)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, kind := 0, u := 1., v := 1., shop := false):
	batch.set_color(color)
	batch.set_uv2(Vector2(kind, 1 if shop else 0))
	batch.set_normal((c - a).cross(b - a).normalized())
	vertex(a, Vector2.ZERO)
	vertex(b, Vector2(0, v))
	vertex(c, Vector2(u, v))
	vertex(c, Vector2(u, v))
	vertex(d, Vector2(u, 0))
	vertex(a, Vector2.ZERO)


func box(center: Vector3, half: Vector3, color: Color):
	var lo = center - half
	var hi = center + half
	var r = [lo, Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z)]
	var rise = Vector3.UP * 2. * half.y
	for i in 4:
		quad(r[i], r[i] + rise, r[i - 1] + rise, r[i - 1], color)
	quad(r[0] + rise, r[1] + rise, r[2] + rise, r[3] + rise, color)


func select_block(pivot):
	var key = Vector2i(floor(pivot.x / 104.), floor(pivot.z / 104.))
	if not blocks.has(key):
		blocks[key] = SurfaceTool.new()
		blocks[key].begin(Mesh.PRIMITIVE_TRIANGLES)
	batch = blocks[key]


func streetlight(pole, direction):
	# Poles run along the left edge of each street. Aim the arm back over the road.
	var road = direction.cross(Vector3.UP).normalized()
	var base = pole + Vector3.UP * 4.7
	var tip = base + road * 1.18
	var side = Vector3.UP.cross(road)
	var trim = Color("414748")
	for axis in [side, Vector3.UP]:
		var edge = axis * .04
		quad(base - edge, base + edge, tip + edge, tip - edge, trim)
	box(tip, Vector3(.27, .09, .19), trim)
	var lamp = tip - Vector3.UP * .095
	var x = Vector3.RIGHT * .23
	var z = Vector3.BACK * .16
	quad(lamp - x - z, lamp + x - z, lamp + x + z, lamp - x + z, Color("dfd4b4"), 6)
	return lamp


func lamp_glow(positions):
	# One draw for the warm haze around the bulbs, with depth testing against buildings.
	var glow = GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(.5, .5)
	glow.fill_to = Vector2(1., .5)
	glow.gradient = Gradient.new()
	glow.gradient.offsets = PackedFloat32Array([0., .14, .4, 1.])
	glow.gradient.colors = PackedColorArray([Color("ffedba"), Color("ffa23b99"), Color("ff903931"), Color("ff903900")])
	var mat = StandardMaterial3D.new()
	mat.albedo_texture = glow
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halos.material_override = mat
	halos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.mesh.size = Vector2(2.6, 2.6)
	mm.instance_count = positions.size()
	for i in positions.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, positions[i]))
	halos.multimesh = mm
	add_child(halos)


func electricity(amount):
	ground.set_shader_parameter("electricity", amount)
	facade.set_shader_parameter("electricity", amount)
	halos.visible = amount > 0.
	halos.material_override.albedo_color.a = amount


func utilities(groups):
	# Project the lights onto a shared 1 m grid to avoid hundreds of live lights.
	var lights = Image.create_empty(int(bounds.size.x), int(bounds.size.y), false, Image.FORMAT_LA8)
	lights.fill(Color.BLACK)
	var pool = Image.create_empty(29, 29, false, Image.FORMAT_LA8)
	for x in 29:
		for y in 29:
			var r = Vector2(x - 14, y - 14).length()
			var falloff = (1. - smoothstep(6., 14., r)) / (1. + .054 * r * r)
			pool.set_pixel(x, y, Color(1., 1., 1., falloff))
	var wire = Color("302e2b")
	var lamps = PackedVector3Array()
	for group in groups:
		var prev = Vector3.ZERO
		for index in group.size():
			var point = group[index]
			var pos = Vector3(point[0], height_at(point[0], -point[1]), -point[1])
			select_block(pos)
			box(pos + Vector3.UP * 3.36, Vector3(.094, 3.5, .094), Color("88847d"))
			box(pos + Vector3.UP * 6.53, Vector3(.62, .052, .072), wire)
			box(pos + Vector3.UP * 1.42, Vector3(.11, .21, .11), Color("c87540"))
			if index % 3 == 1:
				var lamp = streetlight(pos, pos - prev)
				lamps.append(lamp)
				var pixel = Vector2i(Vector2(lamp.x, lamp.z) - bounds.position)
				lights.blend_rect(pool, Rect2i(0, 0, 29, 29), pixel - Vector2i(14, 14))
			if prev != Vector3.ZERO:
				for j in 4:
					var offset = Vector3((j - 1.5) * .32, 6.6 - j * .085, 0)
					var last = prev + offset
					for i in range(1, 7):
						var t = i / 6.
						var target = prev.lerp(pos, t) + offset - Vector3.UP * (4. * t * (1. - t) * (.43 + .26 * j))
						var thickness = Vector3.UP * .038
						quad(last, last + thickness, target + thickness, target, wire)
						last = target
			prev = pos
	lamp_glow(lamps)
	lights.convert(Image.FORMAT_L8)
	lights.generate_mipmaps()
	var texture = ImageTexture.create_from_image(lights)
	ground.set_shader_parameter("streetlights", texture)
	facade.set_shader_parameter("streetlights", texture)
	facade.set_shader_parameter(
		"core", Vector4(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y)
	)


func building(b: Dictionary, replaced: bool):
	var low = INF
	var pivot = Vector3.ZERO
	var rings = []
	var flat = []
	for ring in [b.outer] + b.holes:
		var points = []
		for i in ring.size() - 1:
			var p = ring[i]
			low = minf(low, height_at(p[0], -p[1]))
			points.append(Vector3(p[0], 0., -p[1]))
		rings.append(points)
		flat.append_array(points)
	for v in rings[0]:
		pivot += v
	pivot /= rings[0].size()
	select_block(pivot)
	var temple = b["class"] == "temple_pagoda"
	var palace = b.id == "relation/2678582"
	var wood = temple or b["class"] == "newari_traditional"
	var seed_id = int(b.seed)
	var palette = BRICK if wood else RCC
	var tint = Color(palette[seed_id % palette.size()])
	var style = 1 if wood else 2
	if b["class"] == "rana_palace":
		tint = Color("eddcc5")
		style = 3
	var h = 10. if palace else b.height_m
	var base = b.get("base_m", h)
	var roof = b.get("roof_shape", "")
	var simple = not b.has("parts") and roof == ""
	if roof != "":
		base = h * (.22 if roof == "dome" else .64)
		tint = Color("d3c7ae") if roof == "dome" else Color("a78262")
	var pitched = simple and wood and not palace and h >= 2.5 and rings.size() == 1 and rings[0].size() <= 7
	var top = low + base
	if pitched:
		top -= h * .54 if temple else 1.6
	var skirt = Vector3.UP * (low - .48)
	var ridge = Vector3.UP * top
	var closing = Vector3.UP * (low + h + 2.)
	for r in rings:
		for i in r.size():
			var a = r[i]
			var d = r[(i + 1) % r.size()]
			wall_faces.append_array([a + skirt, a + closing, d + closing, d + closing, d + skirt, a + skirt])
			if replaced:
				continue
			if base < 2.5 or roof != "":
				quad(a + skirt, a + ridge, d + ridge, d + skirt, tint.darkened(.14))
				continue
			var wall_type = style
			if r == rings[0] and b.party_wall_edges.has(float(i)):
				wall_type = 4
			var bays = maxf(1., floor(a.distance_to(d) / 2.5))
			var shop = r == rings[0] and b.street_facing_edges.has(float(i)) and seed_id % 10 < 7
			quad(
				a + skirt,
				a + ridge,
				d + ridge,
				d + skirt,
				tint,
				wall_type,
				bays,
				2. if temple else float(b.levels),
				shop
			)
			var out = Vector3.UP.cross(d - a).normalized() * .09
			quad(
				a + ridge + out - Vector3.UP * .21,
				a + ridge + out,
				d + ridge + out,
				d + ridge + out - Vector3.UP * .21,
				WOOD if wood else tint.darkened(.25)
			)
	if replaced:
		if b.id == "way/194744621":
			preload("res://clock_tower.gd").build(self, pivot + Vector3.UP * low)
		return
	if b.id in Markets.FRONTS:
		Markets.storefronts(self, rings[0], Markets.FRONTS[b.id])
	if roof != "":
		# The dated outline supplies the roof type. The division into walls and roof is estimated.
		var dome = roof == "dome"
		var profile = [[base, 1.]]
		if dome:
			for i in range(1, 8):
				var angle = i * PI / 16.
				profile.append([base + (h - base) * sin(angle), cos(angle)])
		profile.append([h, .04])
		upper_part({
			"center": [pivot.x, -pivot.z], "profile": profile, "outer": b.outer, "faces": b.roof_faces,
			"color": "f1e9d8" if dome else "775647"
		}, low, dome)
		return
	var roof_color = ROOF.lightened((seed_id % 8) * .032) if wood else tint.darkened(.19)
	var cap = ridge
	if pitched:
		var tiers = 2 if temple else 1
		for tier in tiers:
			var y = ridge + Vector3.UP * tier * (low + h - top) / tiers
			cap = ridge + Vector3.UP * (tier + 1) * (low + h - top) / tiers
			for i in rings[0].size():
				var a = rings[0][i] - pivot
				var b2 = rings[0][i - 1] - pivot
				var e = 1.08 if tier == 0 else .78
				var f = .58 if tier == 0 and temple else .17
				quad(
					pivot + y + b2 * e,
					pivot + cap + b2 * f,
					pivot + cap + a * f,
					pivot + y + a * e,
					roof_color,
					5,
					a.distance_to(b2),
					2.
				)
				if tier == 1:
					quad(
						pivot + y + b2 * .55 - Vector3.UP * .65,
						pivot + y + b2 * .55,
						pivot + y + a * .55,
						pivot + y + a * .55 - Vector3.UP * .65,
						WOOD
					)
		for i in flat.size():
			flat[i] = pivot + (flat[i] - pivot) * .17
	batch.set_color(roof_color)
	batch.set_uv2(Vector2.ZERO)
	batch.set_normal(Vector3.UP)
	for i in range(0, b.roof_faces.size(), 3):
		for k in [2, 1, 0]:
			vertex(flat[b.roof_faces[i + k]] + cap, Vector2.ZERO)
	for part in b.get("parts", []):
		upper_part(part, low)
	if simple and not wood and seed_id % 3 == 0 and b["class"] == "rcc_modern" and h > 5.:
		box(pivot + ridge + Vector3.UP * .6, Vector3(.66, .6, .66), Color("393937"))


# Mapped upper parts share their plinth's elevation and exterior collision.
func upper_part(part, low, dome := false):
	var center = Vector3(part.center[0], low, -part.center[1])
	var color = Color(part.color)
	var ring = PackedVector3Array()
	for point in part.outer:
		ring.append(Vector3(point[0], low, -point[1]) - center)
	# Corner walls can be concave. Use the same triangulation as the footprint roofs.
	batch.set_color(color)
	batch.set_uv2(Vector2.ZERO)
	for side in [0, -1]:
		var level = part.profile[side]
		batch.set_normal(Vector3.DOWN if side == 0 else Vector3.UP)
		for i in part.faces.size():
			var index = part.faces[i if side == 0 else -i - 1]
			vertex(center + ring[index] * level[1] + Vector3.UP * level[0], Vector2.ZERO)
	for i in ring.size() - 1:
		var a = ring[i]
		var d = ring[i + 1]
		var width = a.distance_to(d)
		var prev_a: Vector3
		var prev_d: Vector3
		for j in part.profile.size():
			var level = part.profile[j]
			var axis = center + Vector3.UP * level[0]
			var u = axis + a * level[1]
			var v = axis + d * level[1]
			if j > 0:
				var previous = part.profile[j - 1]
				var rise = level[0] - previous[0]
				if dome:
					quad(prev_a, u, v, prev_d, color)
				elif level[1] < previous[1]:
					quad(prev_a, u, v, prev_d, color, -3, width)
					# Timber fascia beneath the eaves. Keep the mapped roof's outer edge.
					var lip = Vector3.DOWN * minf(.22, width * .045)
					quad(prev_a + lip, prev_a, prev_d, prev_d + lip, WOOD)
				elif rise > 2.95 and width > 2.:
					quad(prev_a, u, v, prev_d, color, -1, maxf(1, round(width / 2.6)), maxf(1, round(rise / 3.6)))
				else:
					quad(prev_a, u, v, prev_d, color, -2, width, rise)
			prev_a = u
			prev_d = v


func forest(points: Array):
	# Cull by district and keep the six smaller leaf clusters only on nearby trees.
	var rng = RandomNumberGenerator.new()
	rng.seed = 2071
	var groups = {}
	for p in points:
		var tile = Vector2i(floor(p[0] / 175.), floor(p[1] / 175.))
		if not tile in groups:
			groups[tile] = []
		var color = Color("9264a6") if rng.randf() < .09 else Color("526835").lerp(Color("899749"), rng.randf())
		groups[tile].append([Vector3(p[0], height_at(p[0], -p[1]), -p[1]), p[2], color])
	var leaves = SphereMesh.new()
	leaves.radial_segments = 7
	leaves.rings = 3
	var trunk = CylinderMesh.new()
	trunk.radial_segments = 6
	trunk.rings = 1
	var mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	for group in groups.values():
		for part in 3:
			var node = MultiMeshInstance3D.new()
			var mm = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = leaves if part else trunk
			var copies = 6 if part == 2 else 1
			mm.instance_count = group.size() * copies
			node.visibility_range_end = 280. if part == 2 else 1050.
			node.material_override = mat
			var i = 0
			for p in group:
				var pos = p[0]
				var h = p[1]
				for j in copies:
					var offset = Vector3.UP * .30
					var size = Vector3(.043, .34, .043)
					if part == 1:
						offset = Vector3.UP * .69
						size = Vector3(.456, .307, .45)
					elif part == 2:
						var angle = j * TAU / 6.
						offset = Vector3(cos(angle) * .174, rng.randf_range(.53, .72), sin(angle) * .174)
						size = Vector3(.396, rng.randf_range(.158, .26), .387)
					var basis = Basis.IDENTITY.scaled(size * h).rotated(Vector3.UP, rng.randf() * TAU)
					mm.set_instance_transform(i, Transform3D(basis, pos + offset * h))
					mm.set_instance_color(i, p[2].lightened(rng.randf() * .084) if part else Color("594333"))
					i += 1
			node.multimesh = mm
			add_child(node)
