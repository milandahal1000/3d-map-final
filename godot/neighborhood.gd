extends Node3D

const Kit = preload("res://valley_kit.gd")
const SHOPS = ["Sanjhya", "Masala", "Indigo", "Jade", "Produce", "Solar", "Cooler"]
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
var active := {}
var last := Vector2i.MAX
var previous := -1
var flags := ShaderMaterial.new()


func _ready():
	flags.shader = preload("res://flags.gdshader")


func stream(here: Vector2, modern: bool, detail: int):
	var tile = Vector2i((here / 80.).floor())
	var level = detail + (4 if modern else 0)
	if last == tile and previous == level:
		return
	if previous != level:
		for node in active.values():
			node.queue_free()
		active.clear()
	last = tile
	previous = level
	var radius = [1, 2, 2, 3][detail]
	var rect = Rect2i(tile - Vector2i.ONE * radius, Vector2i.ONE * (radius * 2 + 1))
	for key in active.keys():
		if not rect.has_point(key):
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
	var rows = shops.read(key).to_float32_array()
	for i in range(0, rows.size(), 6):
		var kind = int(rows[i])
		if (kind >= 5 and not modern) or (kind == 4 and detail == 0):
			continue
		var x = rows[i+1]
		var z = rows[i+2]
		var pos = Vector3(x, city.terrain_height(x, z) + rows[i+3], z)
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
		if id == "Flags":
			batch.material_override = flags
		parent.add_child(batch)
	return parent
