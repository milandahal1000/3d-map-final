extends SceneTree

const Kit = preload("res://valley_kit.gd")
const TYPES = ["PowerPole", "RoadLamp", "Chiya", "Kirana", "Dhaka", "Understory", "Marigolds", "Bench"]
var failures := 0
var seen := {}


func _initialize():
	run.call_deferred()


func check(ok, message):
	if not ok:
		failures += 1
		push_error(message)


func inspect_tile(key, tile):
	var solid = 0
	var poles = 0
	var shapes = 0
	var cylinders = 0
	for batch in tile.get_children():
		if batch is StaticBody3D:
			for col in batch.get_children():
				if col is CollisionShape3D and not col.disabled:
					shapes += 1
					if col.shape is CylinderShape3D:
						cylinders += 1
		if not batch is MultiMeshInstance3D:
			continue
		var mm = batch.multimesh
		for id in TYPES:
			if mm.mesh != Kit.mesh(id):
				continue
			seen[id] = seen.get(id, 0) + mm.instance_count
			if id == "PowerPole":
				poles += mm.instance_count
			if id not in ["Understory", "RoadLamp"]:
				solid += mm.instance_count
			# The dummy renderer discards the per-instance transform buffer.
			# test_street_details.py also checks every tile in the baked files.
			if DisplayServer.get_name() == "headless":
				continue
			var store = ["Chiya", "Kirana", "Dhaka"].find(id)
			if store >= 0:
				check(batch.get_instance_shader_parameter("store_kind") == float(store + 1),
						id + " uses the right interior after streaming")
			for i in mm.instance_count:
				var p = mm.get_instance_transform(i).origin
				check(Vector2i((Vector2(p.x,p.z) / 80.).floor()) == key, id + " in wrong tile")
	check(cylinders == poles, "Pole collision count in " + str(key))
	# Some tiles also contain historic square furniture.
	check(shapes >= solid, "Missing street furniture collisions in " + str(key))


func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process_unhandled_input(false)
	var street = game.city.neighborhood
	var old_tiles = []
	for stop in ["kalimati", "patan", "jagati", "new_baneshwor"]:
		game.graphics(1)
		game.visit(stop)
		game.switch_mode("walk")
		for tick in 5:
			await physics_frame
		for tile in old_tiles:
			check(not is_instance_valid(tile), stop + " kept a distant street tile")
		var p = game.walker.position
		var center = Vector2i((Vector2(p.x,p.z) / 80.).floor())
		check(street.active.size() == 25, stop + " Medium window")
		check(street.lighting.blocks.size() == street.active.size(), stop + " retained old lights")
		for key in street.active:
			check(street.lighting.blocks.has(key), stop + " missing light records")
			var offset = (key - center).abs()
			check(maxi(offset.x,offset.y) <= 2, stop + " loaded a distant tile")
			inspect_tile(key, street.active[key])
		print(stop, " street tiles ", street.active.size())
		old_tiles = street.active.values()
	for id in TYPES:
		check(seen.get(id, 0) > 0, "Missing " + id)
	for preset in [0, 2, 3]:
		game.graphics(preset)
		await process_frame
		check(street.active.size() == [9,25,25,49][preset], "Street window at preset " + str(preset))
	game.engines.muted = true
	game.engines.advance(0., game.city, game.walker, true)
	OS.delay_msec(125)
	await process_frame
	print("Street instances ", seen, " failures = ", failures)
	quit(int(failures > 0))
