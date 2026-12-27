extends RefCounted

# A small directory stays resident. Payloads are independent DEFLATE streams.
var path: String
var source: FileAccess
var index := {}


func _init(kind: String):
	path = "res://map/stream_%s.bin" % kind
	source = FileAccess.open(path, FileAccess.READ)
	# Export templates strip assertions, including any reads inside them.
	if not source or source.get_buffer(4).get_string_from_ascii() != "KTM1":
		push_error("Missing or invalid map tile file: " + path)
		return
	var directory = source.get_32()
	if directory < 8 or directory > source.get_length() or (source.get_length() - directory) % 20 != 0:
		push_error("Invalid map tile directory: " + path)
		return
	source.seek(directory)
	var rows = source.get_buffer(source.get_length() - source.get_position()).to_int32_array()
	for i in range(0, rows.size(), 5):
		index[Vector2i(rows[i], rows[i + 1])] = Vector3i(rows[i + 2], rows[i + 3], rows[i + 4])


static func unpack(file: FileAccess, record: Vector3i) -> PackedByteArray:
	file.seek(record.x)
	var data = file.get_buffer(record.y).decompress(record.z, FileAccess.COMPRESSION_DEFLATE)
	if data.size() != record.z:
		push_error("Invalid map tile in " + file.get_path() + " at " + str(record.x))
	return data


func read(key: Vector2i) -> PackedByteArray:
	return unpack(source, index[key]) if index.has(key) else PackedByteArray()


func window(center: Vector2i, radius: int, active: Dictionary, people: bool):
	if active.get("center") == center:
		return
	for key in active.keys():
		if key is Vector2i and (absi(key.x - center.x) > radius or absi(key.y - center.y) > radius):
			active.erase(key)
	active.center = center
	for y in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius, center.x + radius + 1):
			var key = Vector2i(x, y)
			if index.has(key) and not active.has(key):
				var data = read(key)
				active[key] = data.to_vector4_array() if people else data.to_vector3_array()


# Navigation tables are linked by absolute row number, including long lanes
# spanning cells. Retain only the pages visited by the local simulation.
class Graph:
	const ROWS = 256
	const PAGES = 128
	var file: FileAccess
	var pages := {}
	var size: int

	func _init(name: String):
		file = FileAccess.open("res://map/" + name + ".bin", FileAccess.READ)
		size = file.get_length() / 16

	func row(i: int) -> Vector4:
		var page = i / ROWS
		if not pages.has(page):
			if pages.size() >= PAGES:
				pages.erase(pages.keys()[0])
			file.seek(page * ROWS * 16)
			pages[page] = file.get_buffer(mini(ROWS, size - page * ROWS) * 16).to_vector4_array()
		return pages[page][i % ROWS]
