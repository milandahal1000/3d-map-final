extends SceneTree

# Run with --main-pack against a desktop export, outside the project directory.
func _initialize():
	var failed := false
	for file in ["city.json", "cover.png", "shade.png", "bhaktapur_cover.png", "lalitpur_cover.png",
			"north_cover.png", "regional_cover.png", "valley.png", "markings.bin",
			"lalitpur_streets.bin", "lalitpur_places.json", "junctions.json"]:
		var path = "res://map/" + file
		if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".import"):
			failed = true
			push_error("Unused bake input in export " + file)
	for file in ["stream_city.json", "bridges.json", "stream_occluders.bin", "stream_terrain.bin",
			"stream_cover.bin", "stream_blocks.bin", "stream_paint.bin", "stream_stops.bin",
			"valley_streets.bin", "valley_map.json", "traffic.bin", "footpaths.bin"]:
		if not FileAccess.file_exists("res://map/" + file):
			failed = true
			push_error("Missing runtime data " + file)
	for file in ["welcome.tscn", "main.tscn", "map/bridge_trim.png", "map/valley_plan.png",
			"map/sites_cover.png", "audio/namaste_f3.wav", "audio/step0.wav"]:
		if not ResourceLoader.exists("res://" + file):
			failed = true
			push_error("Missing resource " + file)
	print("Desktop pack data checks ", "failed" if failed else "passed")
	quit(int(failed))
