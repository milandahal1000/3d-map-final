extends SceneTree

# The colour channels are GIS data, including flow angles. Read the original
# bytes so the editor's import settings cannot modify them.
const NAMES = ["regional_cover", "bhaktapur_cover", "lalitpur_cover", "north_cover", "cover", "shade"]
const SIZE = 512
const PAD = 8
const SIDE = SIZE + 2 * PAD
var file: FileAccess
var index = PackedInt32Array()


func put(x, y, image):
	var raw = image.get_data()
	var data = raw.compress(FileAccess.COMPRESSION_DEFLATE)
	index.append_array([x, y, file.get_position(), data.size(), raw.size()])
	file.store_buffer(data)


func _initialize():
	file = FileAccess.open("res://map/stream_cover.bin", FileAccess.WRITE)
	file.store_buffer("KTM1".to_ascii_buffer())
	file.store_32(0)
	var sizes := PackedVector2Array()
	for layer in NAMES.size():
		var image = Image.load_from_file("res://map/" + NAMES[layer] + ".png")
		image.convert(Image.FORMAT_RGBA8)
		sizes.append(image.get_size())
		for y in range(0, image.get_height(), SIZE):
			for x in range(0, image.get_width(), SIZE):
				var tile = Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
				var src = Rect2i(x-PAD, y-PAD, SIDE, SIDE)
				var area = src.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
				tile.blit_rect(image, area, area.position - src.position)
				put(x / SIZE, layer * 32 + y / SIZE, tile)
		image.generate_mipmaps()
		image.resize(SIDE, SIDE, Image.INTERPOLATE_TRILINEAR)
		image.clear_mipmaps()
		put(-1, layer, image)
		print(NAMES[layer], " ", file.get_position())
	var raw = sizes.to_byte_array()
	var compressed = raw.compress(FileAccess.COMPRESSION_DEFLATE)
	index.append_array([-1, -1, file.get_position(), compressed.size(), raw.size()])
	file.store_buffer(compressed)
	var start = file.get_position()
	file.store_buffer(index.to_byte_array())
	file.seek(4)
	file.store_32(start)
	file.close()
	quit()
