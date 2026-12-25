extends Node3D

const TILE := 112.
var stripes := FileAccess.get_file_as_bytes("res://map/markings.bin").to_float32_array()
var tiles := {}
var active := {}
var last := Vector2i.MAX
var paint := ShaderMaterial.new()


func _ready():
	paint.shader = preload("res://paint.gdshader")
	for i in range(0, stripes.size(), 5):
		var tile = Vector2i((Vector2(stripes[i], stripes[i + 1]) / TILE).floor())
		if not tiles.has(tile):
			tiles[tile] = PackedInt32Array()
		tiles[tile].append(i)


func corner(p: Vector2) -> Vector3:
	return Vector3(p.x, get_parent().height_at(p.x, p.y, true) + .024, p.y)


func draw_tile(tile):
	var vertices := PackedVector3Array()
	for i in tiles[tile]:
		var a = Vector2(stripes[i], stripes[i + 1])
		var b = Vector2(stripes[i + 2], stripes[i + 3])
		var side = a.direction_to(b).orthogonal() * stripes[i + 4] * .5
		# Keep the longer stop bars against the terrain and the curve of a bridge.
		var steps = ceili(a.distance_to(b) / 1.6)
		var left = corner(a - side)
		var right = corner(a + side)
		for k in steps:
			var p = a.lerp(b, float(k + 1) / steps)
			var next_left = corner(p - side)
			var next_right = corner(p + side)
			vertices.append_array([left, right, next_left, next_left, right, next_right])
			left = next_left
			right = next_right
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var node = MeshInstance3D.new()
	node.mesh = ArrayMesh.new()
	node.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.layers = get_parent().HIDE_FROM_MIRROR
	add_child(node)
	return node


func stream(p: Vector2):
	var tile = Vector2i((p / TILE).floor())
	if tile == last:
		return
	last = tile
	var near = Rect2i(tile - Vector2i(2, 2), Vector2i(5, 5))
	for key in active.keys():
		if not near.has_point(key):
			active[key].queue_free()
			active.erase(key)
	for y in range(near.position.y, near.end.y):
		for x in range(near.position.x, near.end.x):
			var key = Vector2i(x, y)
			if tiles.has(key) and not active.has(key):
				active[key] = draw_tile(key)


func _process(_delta):
	var camera = get_viewport().get_camera_3d()
	if camera:
		var p = camera.global_position
		stream(Vector2(p.x, p.z))
