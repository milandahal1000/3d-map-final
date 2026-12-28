extends Node3D

enum Period { BEFORE, AFTER, REBUILT, MODERN }

# One unit is one metre. UTM north is -Z. Roof indices reference unclosed rings.
const Markets = preload("res://markets.gd")
const FACADE = preload("res://facade.gdshader")
const GROUND = preload("res://ground.gdshader")
const BRICK = ["a65940", "b66647", "964c39", "b97457", "975842", "b06a50"]
const RCC = ["dfbe94", "cfa898", "ded1b4", "a9b5ac", "c7bb9d", "bea392", "d5987e", "cfb985", "9aafb1"]
const WOOD = Color("4d3026")
const BALCONY_WALL = -7
const ROOF = ["994832", "ae563d", "89513f", "b96445", "934333", "995945", "864333", "aa5136"]
const HIDE_FROM_MIRROR = 2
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
@onready var lalitpur = preload("res://districts.gd").new()
@onready var north = preload("res://districts.gd").new()
var northern_forest = preload("res://forest.gd").new()
var streets: Dictionary
var street_file: FileAccess
var street_key := Vector2i.MAX
const Store = preload("res://tile_store.gd")
const StreamWindow = preload("res://stream_window.gd")
@onready var land_store = Store.new("terrain")
@onready var occluder_store = Store.new("occluders")
@onready var block_store = Store.new("blocks")
@onready var neighborhood = preload("res://neighborhood.gd").new()
var land = StreamWindow.new()
@onready var stones = preload("res://stones.gd").new()
@onready var cover = preload("res://land_cover.gd").new()
var streetscape = StreamWindow.new()
var openings := []
var indices := {}
var height_rows := {}
var original: FileAccess
var border: FileAccess
var detail := 1
var masonry := {}
var live_sites := {}
var view_ahead := Vector2.ZERO
var forest = preload("res://forest.gd").new()
var last_floor := Vector2.INF
@onready var traffic = preload("res://traffic.gd").new()
@onready var markings = preload("res://markings.gd").new()
@onready var crowd = preload("res://crowd.gd").new()
@onready var contacts = preload("res://street_contacts.gd").new()
var grid: Dictionary
var ground = ShaderMaterial.new()
var facade = ShaderMaterial.new()
var halos = MultiMeshInstance3D.new()
var landmarks = PINS.duplicate()
var neighborhoods := {}
var entries := {}
var overview: Rect2
var bhaktapur: Rect2
var east_mask: PackedByteArray
var pins := {}
var models := {}
var period := Period.BEFORE
var after: bool:
	get:
		return period == Period.AFTER
var rebuilt: bool:
	get:
		return period in [Period.REBUILT, Period.MODERN]
var modern: bool:
	get:
		return period == Period.MODERN
var infill: Node3D
var tower: Vector3
var water = {}
var rani_cut: Rect2
var pond_level: float
var pond_surface: MeshInstance3D
var basin: Vector3
var bridge = PackedVector2Array()
var bridges = preload("res://bridges.gd").new()
var bounds: Rect2
var extent: Rect2
var picks := {}
var blocks := {}
var wall_faces := PackedVector3Array()
var tanks := PackedVector3Array()
var tank_groups := {}
var tank_nodes := {}
@onready var tank_mesh = preload("res://tanks.gd").tank_mesh()
var batch: SurfaceTool
var count := 0


func _ready():
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://map/stream_city.json"))
	grid = data.grid
	bounds = Rect2(grid.bounds[0], grid.bounds[1], grid.bounds[2], grid.bounds[3])
	var limits = grid.extent
	extent = Rect2(limits[0], -limits[3], limits[2] - limits[0], limits[3] - limits[1])
	var view = grid.overview
	overview = Rect2(view[0], view[1], view[2], view[3])
	var frame = grid.bhaktapur
	bhaktapur = Rect2(frame[0], frame[1], frame[2], frame[3])
	extent = extent.merge(bhaktapur)
	east_mask = FileAccess.get_file_as_bytes("res://map/bhaktapur_blocked.bin").decompress(
		ceili(frame[2] / 8.) * int(frame[3]), FileAccess.COMPRESSION_DEFLATE
	)
	ground.set_shader_parameter("bhaktapur", Vector4(frame[0], frame[1], frame[2], frame[3]))
	var regions = PackedVector4Array()
	ground.shader = GROUND
	for key in data.valley:
		var patch = data.valley[key]
		landmarks[key] = patch.pin
		entries[key] = patch.spawn
		var r = patch.bounds
		regions.append(Vector4(r[0], r[1], r[2], r[3]))
		neighborhoods[key] = Rect2(r[0], r[1], r[2], r[3])
		extent = extent.merge(neighborhoods[key])
	for id in data.water:
		var ring = PackedVector2Array()
		for point in data.water[id]:
			ring.append(Vector2(point[0], -point[1]))
		water[id] = ring
	for point in data.bridge:
		bridge.append(Vector2(point[0], -point[1]))
	facade.shader = FACADE
	facade.set_shader_parameter("masonry", preload("res://map/masonry.png"))
	ground.set_shader_parameter("asphalt", preload("res://map/asphalt.png"))
	facade.set_shader_parameter("shop_signs", preload("res://map/shop_signs.png"))
	ground.set_shader_parameter("core", Vector4(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y))
	ground.set_shader_parameter("relief", preload("res://map/relief.png"))
	ground.set_shader_parameter("site_cover", preload("res://map/sites_cover.png"))
	ground.set_shader_parameter("sites", regions)
	add_child(districts)
	districts.setup(data)
	add_child(lalitpur)
	var south = JSON.parse_string(FileAccess.get_file_as_string("res://map/lalitpur.json"))
	lalitpur.setup(south, "lalitpur_")
	add_child(north)
	var outer = JSON.parse_string(FileAccess.get_file_as_string("res://map/north.json"))
	north.setup(outer, "north_")
	streets = outer.streets
	street_file = FileAccess.open("res://map/valley_streets.bin", FileAccess.READ)
	load_grid(south.grid, outer.grid)
	extent = extent.merge(lalitpur.bounds).merge(north.bounds)
	var n = north.bounds
	ground.set_shader_parameter("north", Vector4(n.position.x, n.position.y, n.size.x, n.size.y))
	var r = lalitpur.bounds
	ground.set_shader_parameter("lalitpur", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	add_child(neighborhood)
	add_child(bridges)
	bridges.build(self)
	bridges.stream(Vector2.ZERO)
	add_child(traffic)
	add_child(markings)
	add_child(crowd)
	add_child(contacts)
	ground.set_shader_parameter(
		"region",
		Vector4(
			districts.bounds.position.x,
			districts.bounds.position.y,
			districts.bounds.size.x,
			districts.bounds.size.y
		)
	)
	cover.setup(ground, [districts.bounds, bhaktapur, r, n, bounds, bounds])
	count = districts.building_count + lalitpur.building_count + north.building_count
	terrain()
	count += data.detailed_count
	land.install = install_patch
	streetscape.install = install_block
	for key in landmarks:
		var p = landmarks[key]
		pins[key] = Vector3(p[0], height_at(p[0], -p[1]), -p[1])
		models[key] = []
		picks[key] = []
		for suffix in ["", "_after", "_today"]:
			var path = "res://models/" + key + suffix + ".glb"
			if not ResourceLoader.exists(path):
				continue
			# Keep tiny transform anchors for map labels and offering lights.
			var model = Node3D.new()
			model.set_meta("path", path)
			model.position = pins[key]
			model.rotation.y = deg_to_rad(p[2])
			model.visible = suffix.is_empty()
			if key == "dharahara" and suffix == "_today":
				tower = pins[key] + Vector3(29.53, 0., 7.56)
				tower.y = height_at(tower.x, tower.z)
				model.position = tower
			add_child(model)
			models[key].append(model)
			var body = StaticBody3D.new()
			body.collision_layer = 2 if model.visible else 0
			body.collision_mask = 0
			body.set_meta("landmark", key)
			model.add_child(body)
			picks[key].append(body)
	basin = pins.sundhara + Vector3.DOWN * 4.45
	for prefix in ["", "north_", "lalitpur_"]:
		tanks.append_array(FileAccess.get_file_as_bytes("res://map/" + prefix + "tanks.bin").to_vector3_array())
	tank_groups = preload("res://tanks.gd").group(tanks)
	tanks.clear()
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
	forest.plant(self)
	northern_forest.use_mask(north.bounds, "north", forest)
	add_child(preload("res://grass.gd").new())


func load_site(key, index):
	var model = models[key][index]
	var body = picks[key][index]
	var scene = load(model.get_meta("path")).instantiate()
	model.add_child(scene)
	if key == "dharahara" and index == Period.REBUILT:
		var memorial = load("res://models/dharahara_memorial.glb").instantiate()
		scene.add_child(memorial)
		memorial.global_position = pins[key]
	var finishes = {"lm_stone": 0, "lm_tile": 1, "lm_brick": 2, "lm_lime": 3}
	for mesh in scene.find_children("*", "MeshInstance3D", true, false):
		mesh.visibility_range_end = districts.VIEW_DISTANCE
		var source = mesh.get_active_material(0)
		var finish = source.resource_name
		if key == "sundhara" and finish == "lm_lime":
			# The model's shallow pool surrounds the slightly raised inner paving.
			basin = pins.sundhara + Vector3.DOWN * 4.45
			mesh.material_override = ground
			mesh.set_instance_shader_parameter("wave_scale", .16)
			mesh.layers = HIDE_FROM_MIRROR
		elif finish in finishes:
			# All landmark variants embed the same grain for each finish.
			if not masonry.has(finish):
				var mat = ShaderMaterial.new()
				mat.shader = preload("res://masonry.gdshader")
				mat.set_shader_parameter("finish", finishes[finish])
				if finish == "lm_stone":
					mat.set_shader_parameter("relief", preload("res://map/relief.png"))
				else:
					mat.set_shader_parameter("grain", source.albedo_texture)
				masonry[finish] = mat
			mesh.material_override = masonry[finish]
			mesh.set_instance_shader_parameter("tile_seed", (key.hash() % 255) / 255.)
		var shape = CollisionShape3D.new()
		shape.shape = mesh.mesh.create_trimesh_shape()
		shape.transform = model.global_transform.affine_inverse() * mesh.global_transform
		body.add_child(shape)
	live_sites[key] = [index, scene]


func stream_sites(here: Vector2):
	for key in models:
		var distance = here.distance_to(Vector2(pins[key].x, pins[key].z))
		var index = variant(key)
		if live_sites.has(key):
			var old = live_sites[key]
			if distance < 1350. and index == old[0]:
				continue
			old[1].free()
			for shape in picks[key][old[0]].get_children():
				shape.free()
			live_sites.erase(key)
		if distance < 1150.:
			load_site(key, index)


func variant(key):
	var requested = Period.REBUILT if modern else period
	return requested if requested < models[key].size() else Period.BEFORE


func change_time(value: Period):
	period = value
	facade.set_shader_parameter("contemporary", modern)
	if modern and not infill:
		infill = preload("res://districts.gd").new()
		add_child(infill)
		infill.setup_blocks(JSON.parse_string(FileAccess.get_file_as_string("res://map/modern.json")), "modern_")
		infill.stream(Vector3(last_floor.x, 0., last_floor.y))
	elif not modern and infill:
		infill.free()
		infill = null
	for key in models:
		var variants = models[key]
		# The rebuilt view changes two sites against the pre-quake map.
		var active = variant(key)
		for i in variants.size():
			variants[i].visible = i == active
			picks[key][i].collision_layer = 2 if i == active else 0
	stream_sites(last_floor)
	neighborhood.stream(last_floor, modern, detail)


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
	if bridges.deck_height(pos) != -INF:
		return false
	if bhaktapur.has_point(pos):
		var cell = Vector2i(pos - bhaktapur.position)
		var index = cell.y * ceili(bhaktapur.size.x / 8.) + (cell.x >> 3)
		return east_mask.is_empty() or (east_mask[index] & (128 >> (cell.x & 7))) != 0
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
	return districts.blocked(pos) and lalitpur.blocked(pos) and north.blocked(pos)


func _exit_tree():
	cover.window.close()
	land.close()
	streetscape.close()


func _process(_delta):
	var deadline = Time.get_ticks_usec() + 2400
	cover.window.pump(deadline)
	land.pump(deadline)
	streetscape.pump(deadline)


func install_block(key, bytes):
	var content = bytes_to_var(bytes)
	var parent = Node3D.new()
	add_child(parent)
	for surface in content[0]:
		var mesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
		var node = MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = facade
		parent.add_child(node)
	parent.set_meta("walls", content[1])
	update_walls(key, parent)
	if not content[2].is_empty():
		preload("res://tanks.gd").place(parent, content[2], tank_mesh)
	return parent


func add_occluder(key: Vector2i, body: StaticBody3D):
	if not get_viewport().use_occlusion_culling or not occluder_store.index.has(key):
		return
	var vertices = occluder_store.read(key).to_vector3_array()
	var indices = PackedInt32Array(range(vertices.size()))
	var proxy = OccluderInstance3D.new()
	var walls = ArrayOccluder3D.new()
	walls.set_arrays(vertices, indices)
	proxy.occluder = walls
	body.add_child(proxy)


func update_walls(key, parent):
	var distance = (Vector2(key) * 104. + Vector2(52, 52)).distance_to(last_floor)
	var body = parent.get_node_or_null("Walls")
	if distance < 240. and not body:
		body = collider(parent.get_meta("walls"))
		body.name = "Walls"
		add_occluder(key, body)
		parent.add_child(body)
	elif distance > 310. and body:
		body.free()


func stream_tanks(here):
	var center = Vector2i((here / 128.).floor())
	var rect = Rect2i(center - Vector2i(2, 2), Vector2i(5, 5))
	for key in tank_nodes.keys():
		if not rect.has_point(key):
			tank_nodes[key].queue_free()
			tank_nodes.erase(key)
	for x in range(rect.position.x, rect.end.x):
		for z in range(rect.position.y, rect.end.y):
			var key = Vector2i(x, z)
			if tank_groups.has(key) and not tank_nodes.has(key):
				tank_nodes[key] = preload("res://tanks.gd").place(self, tank_groups[key], tank_mesh)


func stream(pos: Vector3):
	var here = Vector2(pos.x, pos.z)
	if here.distance_squared_to(last_floor) < 42. * 42.:
		return
	last_floor = here
	var ahead = here + view_ahead.limit_length(240.)
	update_pond(here)
	cover.stream(here)
	stones.stream(self, here)
	bridges.stream(here)
	stream_sites(here)
	land.begin()
	var radius = [950., 1350., 1900., 2450.][detail]
	var x0 = maxi(0, grid.east.bsearch(here.x - radius - 300.) - 1) / 64 * 64
	var z0 = maxi(0, grid.south.bsearch(here.y - radius - 300.) - 1) / 64 * 64
	var x1 = mini(grid.east.size() - 1, grid.east.bsearch(here.x + radius + 300.))
	var z1 = mini(grid.south.size() - 1, grid.south.bsearch(here.y + radius + 300.))
	for z in range(z0, z1, 64):
		for x in range(x0, x1, 64):
			var key = Vector2i(x, z)
			var lo = Vector2(grid.east[x], grid.south[z])
			var hi = Vector2(grid.east[mini(x + 64, grid.east.size() - 1)], grid.south[mini(z + 64, grid.south.size() - 1)])
			var dist = here.distance_to(here.clamp(lo, hi))
			var priority = minf(dist, ahead.distance_to(ahead.clamp(lo, hi)))
			if priority < radius or (dist < radius + 170. and key in land.active):
				land.request(key, land_store, priority, dist < 240.)
				if key in land.active:
					update_floor(land.active[key], dist)
	land.commit()
	streetscape.begin()
	for key in block_store.index:
		var center = Vector2(key) * 104. + Vector2(52, 52)
		var d = here.distance_to(center)
		var priority = minf(d, ahead.distance_to(center))
		if priority < radius or (d < radius + 160. and key in streetscape.active):
			streetscape.request(key, block_store, priority, d < 260.)
			if key in streetscape.active:
				update_walls(key, streetscape.active[key])
	streetscape.commit()
	districts.stream(pos)
	lalitpur.stream(pos)
	north.stream(pos)
	if infill:
		infill.stream(pos)
	forest.stream(self, here)
	northern_forest.stream(self, here)
	stream_tanks(here)
	neighborhood.stream(here, modern, detail)
	var tile = Vector2i((here / streets.step).floor())
	if tile == street_key:
		return
	street_key = tile
	var record = streets.tiles.get("%d,%d" % [tile.x, tile.y])
	if not record:
		ground.set_shader_parameter("street_frame", Vector3.ZERO)
		return
	var side = int(streets.step + 2 * streets.pad)
	street_file.seek(int(record[0]))
	var pixels = street_file.get_buffer(int(record[1])).decompress(side * side, FileAccess.COMPRESSION_DEFLATE)
	var image = Image.create_from_data(side, side, false, Image.FORMAT_R8, pixels)
	image.generate_mipmaps()
	var corner = Vector2(tile) * streets.step - Vector2.ONE * streets.pad
	ground.set_shader_parameter("street_frame", Vector3(corner.x, corner.y, side))
	ground.set_shader_parameter("street_detail", ImageTexture.create_from_image(image))


func pond_edge():
	var ring = water[RANI]
	var level = pins.rani_pokhari.y
	# Match old_core_models.causeway and ease the 15 cm step at the west bank.
	var deck = StaticBody3D.new()
	var profile = CollisionPolygon3D.new()
	profile.depth = 3.2
	profile.polygon = PackedVector2Array([
		Vector2(-85.8, -.13), Vector2(-85.8, 0), Vector2(-85, .15), Vector2(-6.9, .15), Vector2(-6.9, -.13)
	])
	deck.position = pins.rani_pokhari
	deck.rotation.y = deg_to_rad(landmarks.rani_pokhari[2])
	deck.add_child(profile)
	add_child(deck)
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


func height_at(x: float, z: float, lower := false) -> float:
	var deck = bridges.deck_height(Vector2(x, z), lower)
	return deck if deck != -INF else terrain_height(x, z)


func nearby_height(p: Vector3) -> float:
	# A rider beneath an overpass should follow the ground even when looking up.
	var deck = bridges.deck_height(Vector2(p.x, p.z))
	return deck if deck != -INF and deck <= p.y + 1.5 else terrain_height(p.x, p.z)


func load_grid(inner, outer):
	grid.east = PackedFloat32Array(outer.east)
	grid.south = PackedFloat32Array(outer.south)
	grid.erase("y")
	grid.insert_at = outer.insert
	grid.inner_width = inner.east.size()
	original = FileAccess.open("res://map/lalitpur_heights.bin", FileAccess.READ)
	border = FileAccess.open("res://map/north_heights.bin", FileAccess.READ)


func height_row(j: int):
	if height_rows.has(j):
		return height_rows[j]
	if not original:
		return grid.y[j]
	var left = int(grid.insert_at[0])
	var top = int(grid.insert_at[1])
	var rim = int(grid.insert_at[2])
	var width = grid.inner_width - 2 * rim
	var cols = grid.east.size()
	var row: PackedFloat32Array
	if j < top:
		border.seek(j * cols * 4)
		row = border.get_buffer(cols * 4).to_float32_array()
	else:
		border.seek((top * cols + (j - top) * (cols - width)) * 4)
		row = border.get_buffer(left * 4).to_float32_array()
		original.seek(((j - top + rim) * grid.inner_width + rim) * 4)
		row.append_array(original.get_buffer(width * 4).to_float32_array())
		row.append_array(border.get_buffer((cols - left - width) * 4).to_float32_array())
	if height_rows.size() >= 160:
		height_rows.erase(height_rows.keys()[0])
	height_rows[j] = row
	return row


func terrain_height(x: float, z: float) -> float:
	var i = clampi(grid.east.bsearch(x, false) - 1, 0, grid.east.size() - 2)
	var j = clampi(grid.south.bsearch(z, false) - 1, 0, grid.south.size() - 2)
	var u: float = i + (x - grid.east[i]) / (grid.east[i + 1] - grid.east[i])
	var v: float = j + (z - grid.south[j]) / (grid.south[j + 1] - grid.south[j])
	var a = height_row(j)
	var b = height_row(j + 1)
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
	return body


func collider(faces: PackedVector3Array):
	var body = StaticBody3D.new()
	var col = CollisionShape3D.new()
	col.shape = ConcavePolygonShape3D.new()
	col.shape.backface_collision = true
	col.shape.set_faces(faces)
	body.add_child(col)
	return body


func terrain():
	for cut in grid.cuts:
		var first = cut.rim[0]
		var last = cut.rim[2]
		var rect = Rect2(first[0], first[1], last[0] - first[0], last[1] - first[1])
		openings.append(rect)
		if cut.site == "rani_pokhari":
			rani_cut = rect
	install_horizon(land_store.read(Vector2i(-1, -1)))
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var offset = 0
	for cut in grid.cuts:
		var level = height_at(cut.rim[0][0], cut.rim[0][1])
		for point in cut.rim:
			tool.set_uv((Vector2(point[0], point[1]) - bounds.position) / bounds.size)
			tool.add_vertex(Vector3(point[0], level, point[1]))
		for index in cut.faces:
			tool.add_index(offset + int(index))
		offset += cut.rim.size()
		if cut.site == "rani_pokhari":
			# The recessed water can move independently of the bridge collision floor.
			pond_level = level - 2.65
			var center = rani_cut.get_center()
			pond_surface = add_ground(null)
			pond_surface.position = Vector3(center.x, pond_level, center.y)
			pond_surface.set_instance_shader_parameter("wave_scale", 1.)
	ground_surface(tool)


# Only the waves close to the observer need a sub-metre vertex grid. The water
# shader, mirror height, bridge and walkable collision surface remain unchanged.
func update_pond(here: Vector2):
	if not pond_surface:
		return
	var distance = here.distance_to(here.clamp(rani_cut.position, rani_cut.end))
	var cells = 320 if distance < 160. else (80 if distance < 430. else 20)
	if pond_surface.mesh and pond_surface.mesh.subdivide_width == cells - 1:
		return
	var surface = PlaneMesh.new()
	surface.size = rani_cut.size
	surface.subdivide_width = cells - 1
	surface.subdivide_depth = cells * 3 / 4 - 1
	pond_surface.mesh = surface


func update_floor(node, distance):
	if node.has_meta("cut"):
		return
	if distance < 180. and not node.get_child_count():
		var body = collider(node.mesh.get_faces())
		body.set_meta("terrain", true)
		node.add_child(body)
	elif distance > 320. and node.get_child_count():
		node.get_child(0).free()


func grid_faces(width: int, depth: int) -> PackedInt32Array:
	var dims := Vector2i(width, depth)
	if not indices.has(dims):
		var faces := PackedInt32Array()
		for j in range(1, depth):
			for i in range(1, width):
				var a = j * width + i
				faces.append_array([a - width - 1, a - width, a - 1, a - 1, a - width, a])
		indices[dims] = faces
	return indices[dims]


func draw_patch(vertices, normals, faces, layer: float):
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node = add_ground(mesh)
	node.set_instance_shader_parameter("terrain_patch", layer)
	return node


# Keep the original coarse skyline samples, but give the renderer independent
# bounds for culling sectors outside the camera frustum. Shared border vertices
# and normals come from the same row of the elevation cache on both sides.
func install_horizon(data: PackedByteArray):
	const CELLS = 48
	var width = data.decode_u32(0)
	var depth = data.decode_u32(4)
	var mid = 8 + width * depth * 12
	var points = data.slice(8, mid).to_vector3_array()
	var slopes = data.slice(mid).to_vector3_array()
	for z in range(0, depth - 1, CELLS):
		for x in range(0, width - 1, CELLS):
			var w = mini(CELLS + 1, width - x)
			var h = mini(CELLS + 1, depth - z)
			var vertices := PackedVector3Array()
			var normals := PackedVector3Array()
			for j in h:
				var start = (z + j) * width + x
				vertices.append_array(points.slice(start, start + w))
				normals.append_array(slopes.slice(start, start + w))
			var node = draw_patch(vertices, normals, grid_faces(w, h), 2.)
			# The vertex shader lowers the nearby part behind the fine terrain.
			var bounds3d = node.mesh.get_aabb()
			bounds3d.position.y -= 151.
			bounds3d.size.y += 151.
			node.custom_aabb = bounds3d


func install_patch(key: Vector2i, data: PackedByteArray):
	var width = mini(65, grid.east.size() - key.x)
	var depth = mini(65, grid.south.size() - key.y)
	var mid_offset = width * depth * 12
	var vertices = data.slice(0, mid_offset).to_vector3_array()
	var normals = data.slice(mid_offset).to_vector3_array()
	var area = Rect2(Vector2(vertices[0].x, vertices[0].z), Vector2.ZERO)
	area = area.expand(Vector2(vertices[-1].x, vertices[-1].z))
	var visible_faces: PackedInt32Array = grid_faces(width, depth)
	var cut_body
	if openings.any(func(rect): return rect.intersects(area)):
		# The collision floor continues under the Rani Pokhari footbridge.
		var floor_faces := PackedVector3Array()
		var trimmed := PackedInt32Array()
		for i in range(0, visible_faces.size(), 6):
			var mid = (vertices[visible_faces[i]] + vertices[visible_faces[i + 5]]) * .5
			var cut := openings.any(func(rect): return rect.has_point(Vector2(mid.x, mid.z)))
			for k in range(i, i + 6):
				floor_faces.append(vertices[visible_faces[k]])
				if not cut:
					trimmed.append(visible_faces[k])
		cut_body = collider(floor_faces)
		cut_body.set_meta("terrain", true)
		visible_faces = trimmed
	var node = draw_patch(vertices, normals, visible_faces, 1.)
	if cut_body:
		node.set_meta("cut", true)
		node.add_child(cut_body)
	else:
		update_floor(node, last_floor.distance_to(last_floor.clamp(area.position, area.end)))
	return node


func ground_surface(tool):
	tool.generate_normals()
	add_ground(tool.commit())


func add_ground(mesh):
	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.layers = HIDE_FROM_MIRROR
	node.material_override = ground
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func vertex(a: Vector3, uv: Vector2):
	batch.set_uv(uv)
	batch.add_vertex(a)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, kind := 0, u := 1., v := 1., shop := false, bottom := 0.):
	batch.set_color(color)
	batch.set_uv2(Vector2(kind, 1 if shop else 0))
	batch.set_normal((c - a).cross(b - a).normalized())
	vertex(a, Vector2(0, bottom))
	vertex(b, Vector2(0, v))
	vertex(c, Vector2(u, v))
	vertex(c, Vector2(u, v))
	vertex(d, Vector2(u, bottom))
	vertex(a, Vector2(0, bottom))


func box(center: Vector3, half: Vector3, color: Color, kind := 0):
	var lo = center - half
	var hi = center + half
	var r = [lo, Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z)]
	var rise = Vector3.UP * 2. * half.y
	for i in 4:
		quad(r[i], r[i] + rise, r[i - 1] + rise, r[i - 1], color, kind)
	quad(r[0] + rise, r[1] + rise, r[2] + rise, r[3] + rise, color, kind)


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
	neighborhood.lighting.electricity(amount)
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


func balcony(a: Vector3, d: Vector3, tint: Color):
	var right = a.direction_to(d)
	var depth = right.cross(Vector3.UP) * .78
	var span = d - a - right * .76
	var front = (a + d) * .5 + depth
	var steel = Color("384142")
	Markets.panel(self, front, span, -depth, tint.darkened(.2))
	Markets.panel(self, front - Vector3.UP * .13, span, Vector3.UP * .33, tint.lightened(.12))
	for side in [-.5, .5]:
		Markets.panel(self, front + side * span - depth * .5, depth * side * 2., Vector3.UP * .92, tint)
	for h in [.39, .65, .91]:
		Markets.panel(self, front + Vector3.UP * h, span, Vector3.UP * .044, steel)
	var posts = ceili(span.length() / .94)
	for j in posts + 1:
		var foot = front + span * (float(j) / posts - .5) + Vector3.UP * .2
		Markets.panel(self, foot, right * .046, Vector3.UP * .75, steel)


func building(b: Dictionary, replaced: bool):
	var low = INF
	var high = -INF
	var pivot = Vector3.ZERO
	var rings = []
	var flat = []
	for ring in [b.outer] + b.holes:
		var points = []
		for i in ring.size() - 1:
			var p = ring[i]
			if not b.has("ground"):
				var y = terrain_height(p[0], -p[1])
				low = minf(low, y)
				high = maxf(high, y)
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
	var terrace = simple and b["class"] == "rcc_modern" and h > 5.
	if roof != "":
		base = h * (.22 if roof == "dome" else .64)
		tint = Color("d3c7ae") if roof == "dome" else Color("a78262")
	# The opaque facade shader uses vertex alpha to match the roof and wall palettes.
	tint.a = (1 + b.id.hash() % 254) / 255.
	var pitched = simple and wood and not palace and h >= 2.5 and rings.size() == 1 and rings[0].size() <= 7
	# The cache includes hill crests between corners and inside the lot.
	if b.has("ground"):
		low = b.ground[0]
		high = b.ground[1]
	var floor_y = high + .06
	var skirt = Vector3.UP * (low - .08)
	var top = floor_y + base
	if pitched:
		top -= h * .54 if temple else 1.6
	var ridge = Vector3.UP * top
	# Keep the parapet at the mapped height and recess the usable roof.
	var cap = ridge - Vector3.UP * .34 if terrace else ridge
	var closing = Vector3.UP * (floor_y + h + 2.)
	var axis = Vector3.ZERO
	for r in rings:
		for i in r.size():
			var a = r[i]
			var d = r[(i + 1) % r.size()]
			wall_faces.append_array([a + skirt, a + closing, d + closing, d + closing, d + skirt, a + skirt])
			if replaced:
				continue
			if r == rings[0] and a.distance_squared_to(d) > axis.length_squared():
				axis = d - a
			if base < 2.5 or roof != "":
				quad(a + skirt, a + ridge, d + ridge, d + skirt, tint.darkened(.14), -6)
				continue
			var wall_type = style
			if r == rings[0] and b.party_wall_edges.has(float(i)):
				wall_type = 4
			var width = a.distance_to(d)
			var bays = maxf(1., floor(width / 2.5))
			var street = r == rings[0] and b.street_facing_edges.has(float(i))
			var shop = street and seed_id % 10 < 7
			if terrace and street and wall_type == 2 and seed_id % 5 in [0, 2] and width >= 3.8 and width <= 16.:
				var storey = Vector3.UP * (top - floor_y) / b.levels
				if b.levels > 1 and storey.y >= 2.8 and b.id not in Markets.FRONTS:
					wall_type = BALCONY_WALL
					for level in range(1, int(b.levels)):
						var floor_pos = Vector3.UP * floor_y + storey * level
						balcony(a + floor_pos, d + floor_pos, tint)
			var levels = 2. if temple else float(b.levels)
			quad(
				a + skirt,
				a + ridge,
				d + ridge,
				d + skirt,
				tint,
				wall_type,
				bays,
				levels,
				shop,
				levels * (skirt.y - floor_y) / (top - floor_y)
			)
			var normal = (d - a).cross(Vector3.UP).normalized()
			if terrace:
				var lip = normal * .16
				quad(a + ridge, a + ridge - lip, d + ridge - lip, d + ridge, tint.lightened(.18))
				quad(a + ridge - lip, a + cap - lip, d + cap - lip, d + ridge - lip, tint.darkened(.16))
				continue
			var out = normal * .09
			quad(
				a + ridge + out - Vector3.UP * .21,
				a + ridge + out,
				d + ridge + out,
				d + ridge + out - Vector3.UP * .21,
				WOOD if wood else tint.darkened(.25)
			)
	if replaced:
		if b.id == "way/194744621":
			preload("res://clock_tower.gd").build(self, pivot + Vector3.UP * floor_y, tint.a)
		return
	if b.id in Markets.FRONTS:
		var front = Markets.FRONTS[b.id].duplicate()
		front[0] = int(b.get("wall_map", {}).get(str(front[0]), front[0]))
		Markets.storefronts(self, rings[0], front)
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
		}, floor_y, tint.a, dome)
		return
	var roof_color = Color(ROOF[seed_id % ROOF.size()]) if wood else tint.darkened(.19)
	roof_color.a = tint.a
	if pitched:
		var tiers = 2 if temple else 1
		for tier in tiers:
			var y = ridge + Vector3.UP * tier * (floor_y + h - top) / tiers
			cap = ridge + Vector3.UP * (tier + 1) * (floor_y + h - top) / tiers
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
	batch.set_uv2(Vector2(-5 if wood else -4, 0))
	batch.set_normal(Vector3.UP)
	# Align every triangle and courtyard edge to the same metre grid.
	axis = axis.normalized()
	var across = axis.cross(Vector3.UP)
	for i in range(0, b.roof_faces.size(), 3):
		for k in [2, 1, 0]:
			var point = flat[b.roof_faces[i + k]]
			var delta = point - flat[0]
			vertex(point + cap, Vector2(delta.dot(axis), delta.dot(across)))
	for part in b.get("parts", []):
		upper_part(part, floor_y, tint.a)
	if b.has("tank"):
		tanks.append(Vector3(b.tank[0], cap.y, b.tank[1]))


# Mapped upper parts share their plinth's elevation and exterior collision.
func upper_part(part, low, tile_seed, dome := false):
	var center = Vector3(part.center[0], low, -part.center[1])
	var color = Color(part.color)
	color.a = tile_seed
	var ring = PackedVector3Array()
	for point in part.outer:
		ring.append(Vector3(point[0], low, -point[1]) - center)
	# Corner walls can be concave. Use the same triangulation as the footprint roofs.
	batch.set_color(color)
	var finish = -5 if part.profile[-1][1] < part.profile[-2][1] else -4
	for side in [0, -1]:
		var level = part.profile[side]
		batch.set_uv2(Vector2.ZERO if side == 0 else Vector2(-6 if dome else finish, 0))
		batch.set_normal(Vector3.DOWN if side == 0 else Vector3.UP)
		for i in part.faces.size():
			var index = part.faces[i if side == 0 else -i - 1]
			var offset = ring[index] * level[1]
			vertex(center + offset + Vector3.UP * level[0], Vector2(offset.x, offset.z))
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
					quad(prev_a, u, v, prev_d, color, -6)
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
