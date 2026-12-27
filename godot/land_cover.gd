extends RefCounted

# Keep a small overview and a wrapping 3 x 3 grid of full-resolution pages
# for each source. Crossing one edge replaces only the three new pages.
const PAGE = 512
const SIDE = 528
const CHANNELS = 6
const STRIDE = 10
var store = preload("res://tile_store.gd").new("cover")
var window = preload("res://stream_window.gd").new()
var sizes: PackedVector2Array
var frames: Array
var slots := PackedVector2Array()
var texture := Texture2DArray.new()
var ground: ShaderMaterial


func page(bytes):
	var image = Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGBA8, bytes)
	image.generate_mipmaps()
	return image


func setup(material, bounds):
	ground = material
	frames = bounds
	sizes = store.read(Vector2i(-1, -1)).to_vector2_array()
	var images: Array[Image] = []
	for layer in CHANNELS:
		var mini = page(store.read(Vector2i(-1, layer)))
		for slot in STRIDE:
			images.append(mini)
			slots.append(Vector2(-99, -99))
	if texture.create_from_images(images) != OK:
		push_error("Unable to allocate land cover texture")
	ground.set_shader_parameter("atlas", texture)
	ground.set_shader_parameter("map_sizes", sizes)
	ground.set_shader_parameter("page_keys", slots)
	window.install = install


func install(key: Vector2i, data):
	var layer = key.y / 32
	var cell = Vector2i(key.x, key.y % 32)
	var i = STRIDE * layer + 1 + cell.x % 3 + 3 * (cell.y % 3)
	texture.update_layer(page(data), i)
	slots[i] = Vector2(cell)
	ground.set_shader_parameter("page_keys", slots)
	return i


func stream(here):
	window.begin()
	for layer in CHANNELS:
		var bounds = frames[layer]
		var pixel = (here - bounds.position) / bounds.size * sizes[layer]
		var center = Vector2i((pixel / PAGE).floor())
		for y in range(center.y - 1, center.y + 2):
			for x in range(center.x - 1, center.x + 2):
				if x < 0 or y < 0 or x * PAGE >= sizes[layer].x or y * PAGE >= sizes[layer].y:
					continue
				var key = Vector2i(x, y + 32 * layer)
				var start = Vector2(x, y) * PAGE
				var gap = pixel.distance_to(pixel.clamp(start, start + Vector2.ONE * PAGE))
				window.request(key, store, gap, gap < 160.)
	window.commit()
