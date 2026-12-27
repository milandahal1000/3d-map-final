extends Control

const SCENE = "res://main.tscn"
const PAPER = Color("fff2d9")
const INK = Color("12201f")
const GOLD = Color("ffc076")
var SANS = preload("res://fonts/NotoSans-Medium.ttf")
var SERIF = preload("res://fonts/NotoSerif-Medium.ttf")
const DEV = preload("res://fonts/NotoSansDevanagari-Regular.ttf")
const SITES = ["asan", "patan", "bhaktapur"]
const HOURS = [8.5, 17.14, 18.36, 21.]
const ROWS = [
	[["Start in", "Asan", "Patan", "Bhaktapur"], ["स्थान", "असन", "पाटन", "भक्तपुर"]],
	[["Era", "April 2015", "Modern"], ["समय", "अप्रिल २०१५", "आधुनिक"]],
	[["Light", "Morning", "Sunset", "Dusk", "Night"], ["प्रकाश", "बिहान", "सूर्यास्त", "साँझ", "रात"]],
	[["Graphics", "Low", "Medium", "High", "Ultra"], ["ग्राफिक्स", "न्यून", "मध्यम", "उच्च", "अति उच्च"]]
]
var picks := [0, 0, 1, 1]
var ne := false
var content = Control.new()
var keys := []
var starting := false
var notice: Label
var view: Label


func _ready():
	if "--capture" in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		get_tree().change_scene_to_file.call_deferred(SCENE)
		return
	SANS.fallbacks = [DEV]
	SERIF.fallbacks = [DEV]
	var picture = TextureRect.new()
	picture.texture = preload("res://durbar.jpg")
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(picture)
	picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var gradient = GradientTexture2D.new()
	gradient.gradient = Gradient.new()
	gradient.gradient.offsets = PackedFloat32Array([0., .28, .42, .69, 1.])
	gradient.gradient.colors = PackedColorArray([Color("0f1e1efa"), Color("0e1d1de9"),
		Color("0d1a1ab7"), Color("0c151511"), Color("0c151500")])
	gradient.fill_to = Vector2(1, 0)
	var shade = TextureRect.new()
	shade.texture = gradient
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(content)
	content.size = Vector2(535, 580)
	view = caption(self, "", 0, 0, 340, 30, 15, PAPER)
	view.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	view.add_theme_constant_override("outline_size", 6)
	view.add_theme_color_override("font_outline_color", Color("10202099"))
	resized.connect(layout)
	layout()
	build()
	ResourceLoader.load_threaded_request(SCENE)


func layout():
	content.position = Vector2(minf(86., size.x * .056), (size.y - content.size.y) * .5).round()
	view.position = size - Vector2(386, 64)


func caption(parent, text, x, y, w, h, px, color, font = SANS):
	var item = Label.new()
	parent.add_child(item)
	item.position = Vector2(x, y)
	item.size = Vector2(w, h)
	item.text = text
	item.add_theme_font_override("font", font)
	item.add_theme_font_size_override("font_size", px)
	item.add_theme_color_override("font_color", color)
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return item


func style(fill, line):
	var box = StyleBoxFlat.new()
	box.set_corner_radius_all(6)
	box.set_border_width_all(1)
	box.bg_color = fill
	box.border_color = line
	return box


func button(text, x, y, w, h, action, active := false, primary := false):
	var item = Button.new()
	content.add_child(item)
	item.position = Vector2(x, y)
	item.size = Vector2(w, h)
	item.text = text
	item.pressed.connect(action)
	item.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	item.add_theme_font_override("font", SANS)
	item.add_theme_font_size_override("font_size", 19 if primary else 15)
	var fill = GOLD if primary else Color("ffe2ad28") if active else Color("0c1a1b66")
	var edge = GOLD if active or primary else Color("e6ebdb48")
	var ink = INK if primary else GOLD if active else PAPER
	item.add_theme_stylebox_override("normal", style(fill, edge))
	item.add_theme_stylebox_override("hover", style(Color("ffd499") if primary else Color("46504a"), GOLD))
	item.add_theme_stylebox_override("focus", style(Color.TRANSPARENT, PAPER))
	item.add_theme_stylebox_override("pressed", style(fill, GOLD))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		item.add_theme_color_override(state, ink)
	return item


func build():
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	keys.clear()
	caption(content, "K A T H M A N D U   V A L L E Y" if ne else "काठमाडौं उपत्यका", 1, 0, 383, 42, 21 if ne else 25, GOLD)
	button("English" if ne else "नेपाली", 432, 2, 91, 37, language)
	caption(content, "काठमाडौं" if ne else "Kathmandu", -3, 40, 550, 105, 80, PAPER, SERIF)
	caption(content, "काठमाडौं   /   ललितपुर   /   भक्तपुर" if ne else "Kathmandu     /     Lalitpur     /     Bhaktapur",
		2, 149, 518, 33, 17, Color("c6d6c8"))
	for i in ROWS.size():
		var row = ROWS[i][int(ne)]
		var y = 226 + 58 * i
		caption(content, row[0], 1, y, 110, 43, 16, PAPER)
		var w = 416. / (row.size()-1)
		var choices = []
		for j in row.size()-1:
			choices.append(button(row[j+1], 115+w*j, y, w-8, 43, choose.bind(i, j), picks[i] == j))
		keys.append(choices)
	button("मोटरसाइकल चढ्नुहोस्" if ne else "Start riding", 0, 493, 252, 61, start.bind(true), false, true)
	button("पैदल घुम्नुहोस्" if ne else "Explore on foot", 266, 493, 257, 61, start.bind(false))
	view.text = "काठमाडौं दरबार क्षेत्र   ·   नेपाल" if ne else "Kathmandu Durbar Square   ·   Nepal"


func language():
	ne = not ne
	build()


func choose(row, value):
	picks[row] = value
	build()
	keys[row][value].grab_focus()


func start(ride: bool):
	if starting:
		return
	starting = true
	for child in content.get_children():
		if child.position.y >= 220:
			child.hide()
	notice = caption(content, "नक्सा खोल्दै…" if ne else "Loading the valley…", 0, 253, 542, 51, 26, GOLD)
	caption(content, "M   नक्सा      V   मोटरसाइकल      Y   समय" if ne else "M   Map       V   Mount or dismount       Y   Switch era",
		0, 321, 540, 36, 17, PAPER)
	while ResourceLoader.load_threaded_get_status(SCENE) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	if ResourceLoader.load_threaded_get_status(SCENE) != ResourceLoader.THREAD_LOAD_LOADED:
		notice.text = "नक्सा खुलेन" if ne else "Couldn't open the map"
		return
	var place = ROWS[0][int(ne)][picks[0]+1]
	notice.text = place + " तयार हुँदैछ…" if ne else "Preparing the streets of " + place + "…"
	await RenderingServer.frame_post_draw
	var game = ResourceLoader.load_threaded_get(SCENE).instantiate()
	game.nepali = ne
	game.hour = HOURS[picks[2]]
	game.start_site = SITES[picks[0]]
	game.start_preset = picks[3]
	game.start_modern = picks[1] == 1
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	hide()
	if ride:
		for i in 12:
			await get_tree().physics_frame
			if game.walker.grounded:
				break
		if game.mode == "walk" and not game.walker.bike.visible:
			if game.walker.toggle_bike(game.city, game.camera):
				game.hud.refresh()
			else:
				game.hud.bike_hint()
	queue_free()
