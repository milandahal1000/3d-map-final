extends Node3D

const Kit = preload("res://valley_kit.gd")
const SHOPS = ["Sanjhya", "Masala", "Indigo", "Jade", "Produce", "Solar", "Cooler"]
const STORES = ["Chiya", "Kirana", "Dhaka"]
const VERGES = ["Understory", "Marigolds", "Bench"]
# Tea and snack shops, provision merchants and fabric sellers in shop_signs.py.
const SIGNS = [[2, 9, 21], [3, 10, 13], [15, 16, 22]]
# Illustrative square furniture, independent of the surveyed landmark models.
# East, south, heading, height and scale. Flag lengths are measured between eaves.
const COURTS = {
	"Ghanta": [[-61,-24,-14,0,.8],[40,-83,83,0,.66],[1781,3383,105,0,.86],
		[11940,3682,26,0,.74],[12056,3780,-28,0,.8],[4181,-664,40,0,.7],[12648,3541,61,0,.72]],
	"Chaitya": [[-1542,-1247,0,0,1.1],[5506,-1942,0,0,1.02],[1793,3405,0,0,.72],
		[11955,3696,0,0,.84],[-425,8372,0,0,.89],[4182,-672,0,0,.9]],
	"Flags": [[-1549,-1242,35,4.1,1.53],[5498,-1938,-8,4.7,1.75],[554, -392,82,5.3,1.1],
		[11949,3682,0,5.1,1.8],[12054,3789,4,5.4,1.3],[1788,3398,12,5.15,1.6],
		[12637,3536,82,4.92,1.17],[293,-234,3,4.95,1.11],[4168,-672,40,4.85,1.08]],
}
var shops = preload("res://tile_store.gd").new("shops")
var fronts = preload("res://tile_store.gd").new("fronts")
var utilities = preload("res://tile_store.gd").new("utilities")
var verges = preload("res://tile_store.gd").new("verges")
var leaves := ShaderMaterial.new()
var flowers := ShaderMaterial.new()
var lighting = preload("res://street_lighting.gd").new()
var wire := ShaderMaterial.new()
var active := {}
var last := Vector2i.MAX
var previous := -1
var flags := ShaderMaterial.new()


func _ready():
	add_child(lighting)
	flags.shader = preload("res://flags.gdshader")
	wire.shader = preload("res://cable.gdshader")
	leaves.shader = preload("res://verge.gdshader")
	flowers.shader = leaves.shader
	flowers.set_shader_parameter("soil_height", .462)


func stream(here: Vector2, modern: bool, detail: int):
	var tile = Vector2i((here / 80.).floor())
	var level = detail + (4 if modern else 0)
	if last == tile and previous == level:
		return
	if previous != level:
		for key in active:
			lighting.retire(key)
			active[key].queue_free()
		active.clear()
	last = tile
	previous = level
	var radius = [1, 2, 2, 3][detail]
	var rect = Rect2i(tile - Vector2i.ONE * radius, Vector2i.ONE * (radius * 2 + 1))
	for key in active.keys():
		if not rect.has_point(key):
			lighting.retire(key)
			active[key].queue_free()
			active.erase(key)
	for x in range(rect.position.x, rect.end.x):
		for z in range(rect.position.y, rect.end.y):
			var key = Vector2i(x,z)
			if not active.has(key):
				active[key] = block(key, modern, detail)


func block(key, modern, detail):
	var parent = Node3D.new()
	add_child(parent)
	var city = get_parent()
	var items = {}
	power_lines(key, parent, items, detail)
	storefronts(key, parent, items, detail)
	plant_verge(key, parent, items, detail)
	lighting.register_block(key, parent, items, detail)
	var rows = shops.read(key).to_float32_array()
	for i in range(0, rows.size(), 6):
		var kind = int(rows[i])
		if (kind >= 5 and not modern) or (kind == 4 and detail == 0):
			continue
		var x = rows[i+1]
		var z = rows[i+2]
		# Windows and rooftop fixtures use the wall's absolute floor datum.
		var pos = Vector3(x, rows[i+3], z)
		var basis = Basis(Vector3.UP, rows[i+4]).scaled_local(Vector3(rows[i+5], 1., 1.))
		items.get_or_add(SHOPS[kind], []).append(Transform3D(basis, pos))
	city.Markets.ornaments(city, key, items)
	for id in COURTS:
		for row in COURTS[id]:
			if Vector2i((Vector2(row[0], row[1]) / 80.).floor()) != key:
				continue
			var pos = Vector3(row[0], city.terrain_height(row[0], row[1]) + row[3], row[1])
			var basis = Basis(Vector3.UP, deg_to_rad(row[2])).scaled(Vector3.ONE * row[4])
			items.get_or_add(id, []).append(Transform3D(basis, pos))
			if id != "Flags":
				var body = city.obstacle(pos, (Vector3(1.9, 2.85, .4) if id == "Ghanta" else Vector3(1.45, 1.7, 1.45)) * row[4], row[2])
				body.reparent(parent)
	for id in items:
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Kit.mesh(id)
		mm.instance_count = items[id].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, items[id][i])
		var batch = MultiMeshInstance3D.new()
		batch.multimesh = mm
		batch.visibility_range_end = [55., 92., 130., 178.][detail]
		if id in ["PowerPole", "RoadLamp"]:
			batch.visibility_range_end = POLE_RANGE[detail]
		if id == "RoadLamp" or id in STORES:
			batch.material_override = lighting.fixtures
			if id in STORES and detail > 0:
				batch.set_instance_shader_parameter("store_kind", float(STORES.find(id) + 1))
		if id == "Flags":
			batch.material_override = flags
		if id in VERGES:
			batch.visibility_range_end = [45., 68., 90., 120.][detail]
			batch.layers = city.HIDE_FROM_MIRROR
			if id != "Bench":
				batch.material_override = leaves if id == "Understory" else flowers
		parent.add_child(batch)
	return parent


func plant_verge(key, parent, items, detail):
	var rows = verges.read(key).to_float32_array()
	var city = get_parent()
	var body: StaticBody3D
	for i in range(0, rows.size(), 6):
		var x = rows[i]
		var z = rows[i+1]
		var yaw = rows[i+2]
		var kind = int(rows[i+3])
		var size = rows[i+4]
		# Reduce soft planting on Low without changing physical obstacles.
		if kind == 0 and rows[i+5] > .5:
			if detail == 0:
				continue
			yaw += PI
		var basis = Basis(Vector3.UP, yaw)
		var pos = Vector3(x, city.terrain_height(x,z), z)
		if kind != 0:
			var end = basis.x * 1.12 * size
			var left = city.terrain_height(x-end.x,z-end.z)
			var right = city.terrain_height(x+end.x,z+end.z)
			var low = minf(pos.y, minf(left,right))
			if maxf(pos.y, maxf(left,right)) - low > .16:
				continue
			pos.y = low - .015
			if not body:
				body = StaticBody3D.new()
				parent.add_child(body)
			var box = BoxShape3D.new()
			box.size = (Vector3(2.04,.46,.82) if kind == 1 else Vector3(2.26,.96,.62)) * size
			var col = CollisionShape3D.new()
			col.shape = box
			col.transform = Transform3D(basis, pos + Vector3.UP * box.size.y * .5)
			body.add_child(col)
		var pose = Transform3D(basis.scaled_local(Vector3.ONE * size), pos)
		items.get_or_add(VERGES[kind], []).append(pose)


func storefronts(key, parent, items, detail):
	var rows = fronts.read(key).to_float32_array()
	if rows.is_empty():
		return
	var city = get_parent()
	var boards = SurfaceTool.new()
	boards.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	for i in range(0, rows.size(), 6):
		var x = rows[i]
		var z = rows[i+1]
		var yaw = rows[i+2]
		var width = rows[i+3]
		var kind = int(rows[i+4])
		var basis = Basis(Vector3.UP, yaw).scaled_local(Vector3(width,1.,1.))
		var origin = Vector3(x, city.terrain_height(x,z), z)
		# A flat shop threshold should sit on the ground at both ends.
		var corner = basis.x * 1.63
		var left = city.terrain_height(x-corner.x, z-corner.z)
		var right = city.terrain_height(x+corner.x, z+corner.z)
		if absf(left-right) > .26 or maxf(left,right)-origin.y > .18:
			continue
		origin.y = minf(origin.y, minf(left,right)) - .025
		var pose = Transform3D(basis,origin)
		items.get_or_add(STORES[kind], []).append(pose)
		var center = pose * Vector3(.52, 0., .34)
		var counter = city.obstacle(center, Vector3(2.04*width,.91,.62), rad_to_deg(yaw))
		counter.reparent(parent)
		var id = SIGNS[kind][int(rows[i+5])]
		boards.set_normal(basis.z)
		boards.set_uv2(Vector2(8+id,0.))
		for uv in [Vector2.ZERO,Vector2.DOWN,Vector2.ONE,Vector2.ONE,Vector2.RIGHT,Vector2.ZERO]:
			boards.set_uv(uv)
			boards.add_vertex(pose * Vector3((uv.x-.5)*3.25, 2.419+uv.y*.65, .247))
		count += 1
	if count:
		var signs = MeshInstance3D.new()
		signs.mesh = boards.commit()
		signs.material_override = city.facade
		signs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		signs.visibility_range_end = [55., 92., 130., 178.][detail]
		parent.add_child(signs)


# Keep an extra span of poles beyond the last visible wires. Each crossing
# belongs to its first pole's tile, even when the far end is in another tile.
const POLE_RANGE = [76., 154., 174., 232.]
# Crossarm offset, attachment height, sag at midspan and cable diameter.
const LINES = [
	Vector4(-.7, 7.57, .49, .034), Vector4(0., 7.57, .52, .034), Vector4(.7, 7.57, .46, .034),
	Vector4(.085, 6.34, .65, .045), Vector4(.085, 5.96, .79, .069)
]


func power_lines(key, parent, items, detail):
	var rows = utilities.read(key).to_float32_array()
	if rows.is_empty():
		return
	var city = get_parent()
	var vertices := PackedVector3Array()
	var tangents := PackedVector3Array()
	var widths := PackedVector2Array()
	var poles = items.get_or_add("PowerPole", [])
	var body = StaticBody3D.new()
	parent.add_child(body)
	var concrete = CylinderShape3D.new()
	concrete.height = 7.68
	concrete.radius = .14
	for i in range(0, rows.size(), 7):
		var x = rows[i]
		var z = rows[i+1]
		var a = Vector3(x, city.terrain_height(x,z), z)
		var basis = Basis(Vector3.UP, rows[i+2])
		poles.append(Transform3D(basis, a))
		if rows[i+6] != 0.:
			var arm = basis if rows[i+6] > 0. else basis.rotated(Vector3.UP, PI)
			items.get_or_add("RoadLamp", []).append(Transform3D(arm, a))
		var col = CollisionShape3D.new()
		col.shape = concrete
		col.position = a + Vector3.UP * concrete.height * .5
		body.add_child(col)
		if x == rows[i+3] and z == rows[i+4]:
			continue
		var b = Vector3(rows[i+3], city.terrain_height(rows[i+3],rows[i+4]), rows[i+4])
		# Do not string low cables through the stairs or across the upper walkway.
		if city.bridges.crosses_skybridge(Vector2(x, z), Vector2(b.x, b.z)):
			continue
		var axis = Basis(Vector3.UP, rows[i+5]).x
		var sag = minf(.95, a.distance_to(b) / 24.)
		# A steep convex ridge or raised deck can rise above the chord.
		for step in range(1, 8):
			var p = a.lerp(b, step / 8.)
			if city.height_at(p.x, p.z) > p.y + .45:
				sag = 0.
				break
		if sag == 0.:
			continue
		for line in LINES:
			if detail == 0 and line.x == 0.:
				continue
			var start = a + basis.x * line.x + Vector3.UP * line.y
			var end = b + axis * line.x + Vector3.UP * line.y
			var lo = Vector2(-.5, line.w)
			var hi = Vector2(.5, line.w)
			var tangent = start.direction_to(end)
			var left = start
			for step in range(1, 9):
				var t = step / 8.
				var right = start.lerp(end,t) - Vector3.UP * (4. * t * (1. - t) * line.z * sag)
				vertices.append_array([left, left, right, right, left, right])
				widths.append_array([lo, hi, lo, lo, hi, hi])
				tangents.append_array([tangent, tangent, tangent, tangent, tangent, tangent])
				left = right
	if vertices.is_empty():
		return
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = widths
	var cables = MeshInstance3D.new()
	cables.mesh = ArrayMesh.new()
	cables.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	cables.material_override = wire
	cables.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cables.layers = city.HIDE_FROM_MIRROR
	cables.visibility_range_end = POLE_RANGE[detail] - 26.
	parent.add_child(cables)
