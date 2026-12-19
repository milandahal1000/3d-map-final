extends RefCounted

const MAX_BYTES = 32 * 1024 * 1024
const MAX_PIXELS = 25_000_000
const LONG_EDGE = 2560


static func read(path: String) -> Image:
	var file = FileAccess.open(path, FileAccess.READ)
	if not file:
		return null
	var length = file.get_length()
	if length < 33 or length > MAX_BYTES:
		return null
	var data = file.get_buffer(length)
	if data.size() != length:
		return null

	# Check dimensions on the same bytes passed to the decoder.
	var header = StreamPeerBuffer.new()
	header.data_array = data
	header.big_endian = true
	var png = data.slice(0, 16).hex_encode() == "89504e470d0a1a0a0000000d49484452"
	var size: Vector2i
	if png and data.slice(-12).hex_encode() == "0000000049454e44ae426082":
		header.seek(16)
		size = Vector2i(header.get_u32(), header.get_u32())
	elif header.get_u16() == 0xffd8 and data[-2] == 0xff and data[-1] == 0xd9:
		size = _jpeg_size(header)
	if size.x <= 0 or size.y <= 0 or size.x * size.y > MAX_PIXELS:
		return null

	var image = Image.new()
	var error = image.load_png_from_buffer(data) if png else image.load_jpg_from_buffer(data)
	if error != OK or image.get_size() != size:
		return null
	var edge = maxi(size.x, size.y)
	if edge > LONG_EDGE:
		var scale = float(LONG_EDGE) / edge
		image.resize(maxi(1, roundi(size.x * scale)), maxi(1, roundi(size.y * scale)))
	return image


static func _jpeg_size(header: StreamPeerBuffer) -> Vector2i:
	# Skip metadata and tables until the JPEG frame header.
	while header.get_available_bytes() >= 4 and header.get_u8() == 0xff:
		var marker = header.get_u8()
		while marker == 0xff and header.get_available_bytes() >= 3:
			marker = header.get_u8()
		var length = header.get_u16()
		if length < 2 or length - 2 > header.get_available_bytes():
			break
		if marker in [0xc0, 0xc1, 0xc2] and length >= 11:
			header.get_u8()
			var height = header.get_u16()
			return Vector2i(header.get_u16(), height)
		if marker in [0xda, 0xd9]:
			break
		header.seek(header.get_position() + length - 2)
	return Vector2i.ZERO
