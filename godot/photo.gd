extends Node

const Geo = preload("res://view_coordinates.gd")
const Reference = preload("res://reference_photo.gd")
const FOLDER = "user://photos"

var active := false
var busy := false
var saved_view: Transform3D
var saved_fov: float
var saved_ui: bool
var focus := 25.
var blur := 0.
var lens = MeshInstance3D.new()
var reference: ImageTexture
var dialog: FileDialog
var message := ""
var fov_slider: HSlider
var bearing_label: Label
@onready var game = get_parent()
@onready var camera: Camera3D = game.camera
@onready var hud = game.hud


func _ready():
	var quad = QuadMesh.new()
	quad.size = Vector2(2, 2)
	lens.mesh = quad
	lens.layers = game.City.HIDE_FROM_MIRROR
	lens.extra_cull_margin = 16384.
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lens.material_override = ShaderMaterial.new()
	lens.material_override.shader = preload("res://photo_focus.gdshader")
	lens.material_override.render_priority = 126
	lens.hide()
	camera.add_child(lens)
	get_window().files_dropped.connect(drop_files)


func open():
	if active or hud.page == "split":
		return
	saved_view = camera.transform
	saved_fov = camera.fov
	saved_ui = hud.visible
	active = true
	blur = 0.
	var depth = -camera.to_local(game.city.location(game.selected)).z
	focus = clampf(roundf(depth), 1., 2000.) if depth > 0. else 25.
	message = ""
	hud.show()
	hud.panel("photo")


func leave():
	active = false
	camera.transform = saved_view
	camera.fov = saved_fov
	lens.hide()
	reference = null
	hud.visible = saved_ui


func update_lens():
	lens.material_override.set_shader_parameter("focus_m", focus)
	lens.material_override.set_shader_parameter("strength", blur)
	lens.visible = blur > 0.


func location():
	var p = camera.position
	var ll = Geo.lat_lon(p.x, p.z)
	return "%.6f, %.6f" % [ll.x, ll.y]


func view_data():
	var dates = ["2015-04-01", "April-May 2015", "Rebuilt Dharahara and Kasthamandap / 2015-04-01 map"]
	var p = camera.position
	var ll = Geo.lat_lon(p.x, p.z)
	return {
		"latitude": ll.x,
		"longitude": ll.y,
		"elevation_m": game.city.grid.origin_height_m + p.y,
		"heading_deg": Geo.heading(p.x, p.z, -camera.basis.z),
		"pitch_deg": camera.rotation_degrees.x,
		"vertical_fov_deg": camera.fov,
		"focus_m": focus,
		"blur": blur,
		"date": dates[game.city.period],
		"hour": game.hour,
		"monsoon": game.rain > 0.,
		"rain_percent": roundi(game.rain * 100.),
		"load_shedding": game.load_shedding,
		"map_credit": "© OpenStreetMap contributors, https://www.openstreetmap.org/copyright"
	}


func copy_location():
	if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		notify_user(hud.lang("Clipboard unavailable", "क्लिपबोर्ड उपलब्ध छैन"))
		return
	DisplayServer.clipboard_set(location())
	notify_user(hud.lang("Coordinates copied", "निर्देशाङ्क प्रतिलिपि भयो"))


func notify_user(text):
	message = text
	hud.show()
	hud.refresh()


func ensure_folder():
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER)) != OK:
		notify_user(hud.lang("Could not create the photo folder.", "तस्बिर फोल्डर बनाउन सकिएन।"))
		return false
	return true


func show_folder():
	if ensure_folder() and OS.shell_open(ProjectSettings.globalize_path(FOLDER)) != OK:
		notify_user(hud.lang("Could not open the photo folder.", "तस्बिर फोल्डर खोल्न सकिएन।"))


func write_photo(image: Image, folder: String):
	var stem = folder.path_join(
		"Kathmandu-" + Time.get_datetime_string_from_system().replace(":", "-")
	)
	var path = stem
	var number = 1
	while FileAccess.file_exists(path + ".png") or FileAccess.file_exists(path + ".json"):
		number += 1
		path = stem + "-" + str(number)
	if image.save_png(path + ".png") != OK:
		return hud.lang("Could not save PNG.", "तस्बिर सुरक्षित गर्न सकिएन।")
	var file = FileAccess.open(path + ".json", FileAccess.WRITE)
	if file:
		var data = view_data()
		data["width_px"] = image.get_width()
		data["height_px"] = image.get_height()
		file.store_string(JSON.stringify(data, "  ", true, true) + "\n")
		file.flush()
		if file.get_error() == OK:
			return (
				hud.lang("Saved PNG and JSON", "PNG र JSON सुरक्षित भए")
				+ "   ·   "
				+ path.get_file()
			)
	return hud.lang(
		"PNG saved. Could not save coordinates.", "तस्बिर सुरक्षित भयो। निर्देशाङ्क सुरक्षित भएन।"
	)


func capture(comparing := false):
	if busy or not active or hud.page != "photo":
		return
	if comparing and not reference:
		choose()
		return
	if not comparing and not ensure_folder():
		return
	busy = true
	game.dragging = false
	hud.hide()
	await RenderingServer.frame_post_draw
	var shot = get_viewport().get_texture().get_image()
	busy = false
	if comparing:
		game.city.hide()
		lens.hide()
		hud.frames = [reference, ImageTexture.create_from_image(shot)]
		hud.split = .5
		hud.show()
		hud.panel("split")
	else:
		notify_user(write_photo(shot, FOLDER))


func choose():
	if not dialog:
		dialog = FileDialog.new()
		dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		dialog.access = FileDialog.ACCESS_FILESYSTEM
		var pictures = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
		if DirAccess.dir_exists_absolute(pictures):
			dialog.current_dir = pictures
		dialog.filters = PackedStringArray(["*.jpg,*.jpeg,*.png ; JPEG / PNG"])
		dialog.file_selected.connect(load_photo)
		add_child(dialog)
	dialog.title = hud.lang("Choose a local photo", "स्थानीय तस्बिर छान्नुहोस्")
	dialog.popup_centered_ratio(.75)


func drop_files(files):
	if hud.page == "photo" and not busy and files.size() == 1:
		load_photo(files[0])


func load_photo(path):
	if not active or busy or hud.page != "photo":
		return
	if dialog:
		dialog.hide()
	var image = Reference.read(path)
	if not image:
		notify_user(
			hud.lang(
				"Choose a valid JPG or PNG up to 32 MiB and 25 MP.",
				"३२ MiB र २५ MP सम्मको JPG वा PNG छान्नुहोस्।"
			)
		)
		return
	reference = ImageTexture.create_from_image(image)
	message = ""
	capture(true)


func rotate_reference():
	var image = reference.get_image()
	image.rotate_90(CLOCKWISE)
	reference.set_image(image)
	hud.queue_redraw()


func handle(event):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE, KEY_P:
				hud.close()
			KEY_H:
				hud.visible = not hud.visible
			KEY_B:
				game.compare()
			KEY_R:
				game.toggle_rebuilt()
			KEY_C:
				capture(true)
			KEY_F12:
				capture()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			game.dragging = event.pressed
		elif (
			event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
		):
			fov_slider.value += -2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 2
	elif (
		event is InputEventMouseMotion
		and game.dragging
		and event.button_mask & MOUSE_BUTTON_MASK_LEFT
	):
		var delta = event.relative * .004 * camera.fov / saved_fov
		camera.rotation = Vector3(
			clampf(camera.rotation.x - delta.y, -1.55, 1.55), camera.rotation.y - delta.x, 0.
		)
		update_bearing()


func update_bearing():
	var p = camera.position
	bearing_label.text = "%03d°" % (roundi(Geo.heading(p.x, p.z, -camera.basis.z)) % 360)


func slider(panel, y, title, unit, low, high, current, change, exponential := false):
	hud.label(panel, 22, y, 235, 26, title, 15, hud.PAPER)
	var amount = hud.label(panel, 257, y, 82, 26, "", 15, hud.GOLD)
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var control = HSlider.new()
	control.position = Vector2(22, y + 30)
	control.size = Vector2(316, 24)
	control.min_value = low
	control.max_value = high
	control.exp_edit = exponential
	control.value = current
	panel.add_child(control)
	var update = func(v):
		amount.text = str(roundi(v)) + unit
		change.call(v)
	control.value_changed.connect(update)
	update.call(current)
	return control


func draw_panel():
	var panel = hud.rect(
		hud, hud.size.x - 384, (hud.size.y - 632) * .5, 360, 632, hud.INK, 14, hud.LINE
	)
	hud.label(panel, 21, 10, 266, 42, hud.lang("Photo mode", "तस्बिर मोड"), 23, hud.PAPER, true)
	hud.button(panel, 305, 12, 36, 36, "×", hud.close)
	hud.label(
		panel,
		22,
		52,
		321,
		26,
		hud.lang(
			"Drag to aim    ·    Scroll to zoom",
			"दिशा मिलाउन तान्नुहोस्  ·  जुम गर्न स्क्रोल गर्नुहोस्"
		),
		14,
		hud.MUTE
	)
	fov_slider = slider(
		panel,
		91,
		hud.lang("Field of view", "दृष्टि क्षेत्र"),
		"°",
		20,
		95,
		camera.fov,
		func(v): camera.fov = v
	)
	slider(
		panel,
		156,
		hud.lang("Focus distance", "फोकस दूरी"),
		" m",
		1,
		2000,
		focus,
		func(v):
			focus = v
			update_lens(),
		true
	)
	slider(
		panel,
		221,
		hud.lang("Lens blur", "धमिलोपन"),
		"%",
		0,
		100,
		blur * 100.,
		func(v):
			blur = v / 100.
			update_lens()
	)
	hud.label(panel, 22, 287, 254, 28, location(), 16, hud.GOLD)
	bearing_label = hud.label(panel, 270, 287, 69, 28, "", 16, hud.GOLD)
	bearing_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	update_bearing()
	hud.button(
		panel,
		20,
		324,
		320,
		37,
		hud.lang("Copy coordinates", "निर्देशाङ्क प्रतिलिपि गर्नुहोस्"),
		copy_location,
		false,
		Color("354443")
	)
	if reference:
		hud.button(
			panel,
			20,
			374,
			171,
			39,
			hud.lang("Compare   C", "तुलना   C"),
			capture.bind(true),
			false,
			Color("354443")
		)
		hud.button(
			panel,
			197,
			374,
			143,
			39,
			hud.lang("Change photo", "तस्बिर बदल्नुहोस्"),
			choose,
			false,
			Color("354443")
		)
	else:
		hud.button(
			panel,
			20,
			374,
			320,
			39,
			hud.lang("Compare with a photo   C", "तस्बिरसँग तुलना   C"),
			choose,
			false,
			Color("354443")
		)
	hud.button(
		panel,
		20,
		427,
		320,
		46,
		hud.lang("Save photo   F12", "तस्बिर सुरक्षित गर्नुहोस्   F12"),
		capture,
		true
	)
	hud.button(panel, 20, 483, 157, 38, hud.lang("Open folder", "फोल्डर खोल्नुहोस्"), show_folder)
	hud.button(panel, 183, 483, 157, 38, hud.lang("Hide panel   H", "लुकाउनुहोस्   H"), hud.hide)
	var text = (
		message
		if message
		else hud.lang(
			"Saves a clean PNG and the camera position as JSON.",
			"PNG तस्बिर र क्यामेराको स्थान JSON मा सुरक्षित हुन्छ।"
		)
	)
	hud.label(panel, 22, 534, 316, 74, text, 15, hud.MUTE).autowrap_mode = (
		TextServer.AUTOWRAP_WORD_SMART
	)
	var date_text = (
		hud.lang("After quake", "भूकम्पपछि")
		if game.city.after
		else hud.lang("Before quake", "भूकम्पअघि")
	)
	if game.city.rebuilt:
		date_text = hud.lang("2015 map", "२०७१ को नक्सा")
	hud.button(hud, 24, 24, 183, 42, date_text + "    B", game.compare, false, hud.INK)
	hud.button(
		hud,
		215,
		24,
		155,
		42,
		hud.lang("Rebuilt   R", "पुनर्निर्मित  R"),
		game.toggle_rebuilt,
		game.city.rebuilt,
		hud.INK
	)
	(
		hud
		. label(hud, 22, hud.size.y - 39, 272, 28, "© OpenStreetMap contributors", 13)
		. add_theme_constant_override("outline_size", 5)
	)
