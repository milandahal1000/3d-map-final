extends Node3D

const TILE := 112.
var tiles = preload("res://tile_store.gd").new("paint")
var window = preload("res://stream_window.gd").new()
var active = window.active
var last := Vector2i.MAX
var paint := ShaderMaterial.new()


func _ready():
	window.install = draw_tile
	paint.shader = preload("res://paint.gdshader")


func corner(p: Vector2) -> Vector3:
	return Vector3(p.x, get_parent().height_at(p.x, p.y, true) + .024, p.y)


func draw_tile(_tile, data: PackedByteArray):
	var vertices := PackedVector3Array()
	var stripes = data.to_float32_array()
	for i in range(0, stripes.size(), 5):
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
	window.street_tiles(tile, tiles)


func _exit_tree():
	window.close()


func _process(_delta):
	var camera = get_viewport().get_camera_3d()
	if camera:
		var p = camera.global_position
		stream(Vector2(p.x, p.z))
	window.pump(Time.get_ticks_usec() + 650)
