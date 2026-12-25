extends Control

const PAPER = Color("fff4d9")
const GOLD = Color("f8bb70")
const INK = Color("162322f5")
const MUTE = Color("bdd0c7")
const PANEL = Color("182626f2")
const LINE = Color("ffedcf36")
var TYPE = preload("res://fonts/NotoSans-Medium.ttf")
var DISPLAY = preload("res://fonts/NotoSerif-Medium.ttf")
const DEV = preload("res://fonts/NotoSansDevanagari-Regular.ttf")
const PLAN = preload("res://map/plan.png")
const REGION = preload("res://map/regional_plan.png")
const BHAKTAPUR = preload("res://map/bhaktapur_plan.png")
const LALITPUR = preload("res://map/lalitpur_plan.png")
const VALLEY = preload("res://map/valley.png")
const SITES = preload("res://map/sites_plan.png")
var district_places = JSON.parse_string(FileAccess.get_file_as_string("res://map/lalitpur_places.json"))
const HILL_STOPS = {
	"node/2313807931": "प्युटार",
	"node/2313808010": "ठूलो चैनपुर",
	"node/2313807771": "गिम्दी",
	"node/2313807716": "चिरडाँडा"
}
var sheet_id = "core"
const MODES = {
	"fly": ["Fly", "उडान", "F"],
	"walk": ["Walk", "पैदल", "G"],
	"orbit": ["Orbit", "परिक्रमा", "O"],
	"tour": ["Tour", "भ्रमण", "T"]
}
const STATUS = {
	"collapsed": ["Collapsed", "ध्वस्त"],
	"major": ["Major damage", "ठूलो क्षति"],
	"minor": ["Minor damage", "सामान्य क्षति"],
	"unknown": ["Condition unverified", "अवस्था अपुष्ट"]
}
var game
var page := ""
var labels := {}
var show_names = true
var placed := {}
var frames = []
var split := .5
var frame
var rate: Label
var tips: Label


func setup(node):
	game = node
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	TYPE.fallbacks = [DEV]
	DISPLAY.fallbacks = [DEV]
	resized.connect(refresh)
	refresh()


func lang(en, ne):
	return ne if game.nepali else en


func style(fill, r = 8, edge = Color.TRANSPARENT):
	var s = StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(r)
	s.set_border_width_all(1)
	s.border_color = edge
	return s


func rect(parent, x, y, w, h, fill, r = 8, edge = Color.TRANSPARENT):
	var box = Panel.new()
	box.add_theme_stylebox_override("panel", style(fill, r, edge))
	box.position = Vector2(x, y)
	box.size = Vector2(w, h)
	parent.add_child(box)
	return box


func label(parent, x, y, w, h, text, sz = 16, col = PAPER, title = false):
	var item = Label.new()
	item.position = Vector2(x, y)
	item.size = Vector2(w, h)
	item.text = text
	item.add_theme_font_override("font", DISPLAY if title else TYPE)
	item.add_theme_font_size_override("font_size", sz)
	item.add_theme_color_override("font_color", col)
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.clip_text = true
	item.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(item)
	return item


func button(parent, x, y, w, h, text, action, active = false, fill = Color.TRANSPARENT):
	var item = Button.new()
	item.position = Vector2(x, y)
	item.size = Vector2(w, h)
	item.text = text
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.add_theme_font_override("font", TYPE)
	item.add_theme_font_size_override("font_size", 16)
	item.add_theme_color_override("font_color", INK if active else PAPER)
	item.add_theme_color_override("font_hover_color", INK)
	item.add_theme_color_override("font_pressed_color", INK)
	item.add_theme_color_override("font_focus_color", INK if active else PAPER)
	item.add_theme_color_override("font_hover_pressed_color", INK)
	item.add_theme_stylebox_override("normal", style(GOLD if active else fill, 7))
	item.add_theme_stylebox_override("hover", style(PAPER, 7))
	item.add_theme_stylebox_override("pressed", style(GOLD, 7))
	item.add_theme_stylebox_override("focus", style(Color.TRANSPARENT, 7, GOLD))
	item.pressed.connect(action)
	parent.add_child(item)
	return item


func image_rect(parent, texture, x, y, w, h):
	var item = TextureRect.new()
	item.position = Vector2(x, y)
	item.size = Vector2(w, h)
	item.texture = texture
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(item)
	return item


func close():
	if page != "":
		if page == "photo":
			game.photo.leave()
		page = "photo" if game.photo.active else ""
		game.city.visible = true
		frames.clear()
		game.dragging = false
		refresh()


func panel(key):
	page = key if page != key else ""
	if page == "map":
		var pos = game.map_position()
		var here = Vector2(pos.x, pos.z)
		sheet_id = "core" if game.city.bounds.has_point(here) else "region"
		if (
			not game.city.districts.bounds.has_point(here)
			or (game.selected in game.city.entries and game.city.neighborhoods[game.selected].has_point(here))
		):
			sheet_id = "valley"
		if game.city.bhaktapur.has_point(here):
			sheet_id = "bhaktapur_map"
		elif on_lalitpur_map(here):
			sheet_id = "lalitpur"
	game.dragging = false
	refresh()


func site_name(key):
	return game.sites[key]["name_ne" if game.nepali else "name_en"]


func current_record():
	var site = game.sites[game.selected]
	return site.rebuilt if game.city.rebuilt and "rebuilt" in site else site


func description():
	return current_record()["description_ne" if game.nepali else "description_en"]


func bike_hint():
	tips.text = lang("Stand on open ground to mount the motorbike.", "मोटरसाइकल चढ्न खुला ठाउँमा उभिनुहोस्।")
	tips.create_tween().tween_callback(refresh).set_delay(2.)


func refresh():
	if not game:
		return
	game.sync_mouse()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	rate = null
	labels.clear()
	placed.clear()
	var w = size.x
	var h = size.y
	var mid = w * .5
	if page == "photo":
		game.photo.draw_panel()
		queue_redraw()
		return
	if page == "split":
		var left_title = (
			lang("Your photo", "तपाईंको तस्बिर") if game.photo.active else lang("Before quake", "भूकम्पअघि")
		)
		var right_title = lang("3D view", "३डी दृश्य") if game.photo.active else lang("After quake", "भूकम्पपछि")
		if game.city.rebuilt and not game.photo.active:
			if game.previous_period == game.City.Period.AFTER:
				left_title = lang("After quake", "भूकम्पपछि")
			right_title = lang("Rebuilt · 2 sites", "पुनर्निर्मित · २ स्थल")
		var left = rect(self, 25, 25, 168, 46, INK)
		label(left, 0, 0, 168, 46, left_title, 18).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if game.photo.active:
			button(
				self,
				202,
				25,
				130,
				46,
				lang("Rotate   R", "घुमाउनुहोस्   R"),
				game.photo.rotate_reference,
				false,
				INK
			)
		var right = rect(self, w - 193, 25, 168, 46, INK)
		label(right, 0, 0, 168, 46, right_title, 18, GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var bar = rect(self, mid - 245, h - 79, 490, 56, INK)
		label(
			bar,
			17,
			4,
			353,
			48,
			lang("Drag or use ← → to compare", "तुलना गर्न तान्नुहोस् वा ← → प्रयोग गर्नुहोस्"),
			16
		)
		button(bar, 371, 7, 112, 42, lang("Done  C", "बन्द  C"), close, true)
		label(self, 22, h - 39, 264, 28, "© OpenStreetMap contributors", 13).add_theme_constant_override(
			"outline_size", 5
		)
		return
	var city = game.city
	var brand = rect(self, 24, 22, 274, 70, PANEL, 11, LINE)
	image_rect(brand, preload("res://icon.svg"), 11, 11, 48, 48)
	label(brand, 69, 5, 201, 34, lang("Kathmandu 2071", "काठमाडौं २०७१"), 22, PAPER, true)
	var period = lang("01 APR 2015   /   NEPAL", "१८ चैत २०७१   /   नेपाल")
	if city.after:
		period = lang("APR – MAY 2015", "वैशाख – जेठ २०७२")
	elif city.rebuilt:
		period = lang("2 REBUILT   /   2015 MAP", "२ पुनर्निर्मित  /  २०७१ को नक्सा")
	label(brand, 69, 36, 201, 24, period, 13, GOLD)
	var switch = rect(self, mid - 201, 24, 402, 48, PANEL, 10, LINE)
	var names = lang(["Before", "After", "Rebuilt   R"], ["भूकम्पअघि", "भूकम्पपछि", "पुनर्निर्मित  R"])
	var left = 5
	for i in names.size():
		var width = [88, 84, 116][i]
		var item = button(switch, left, 5, width, 38, names[i], game.set_period.bind(i), city.period == i)
		if i == game.City.Period.BEFORE:
			item.tooltip_text = lang("Before the earthquake", "भूकम्पअघि")
		elif i == game.City.Period.AFTER:
			item.tooltip_text = lang("After the earthquakes", "भूकम्पपछि")
		else:
			item.tooltip_text = lang(
				"Rebuilt Dharahara and Kasthamandap on the 2015 map",
				"२०७१ को नक्सामा पुनर्निर्मित धरहरा र काष्ठमण्डप"
			)
		left += width + 3
	button(switch, left, 5, 95, 38, lang("Split  C", "तुलना  C"), game.split_view)
	if city.rebuilt and not page:
		var jumps = rect(self, 24, 99, 274, 44, PANEL, 9, LINE)
		for i in 2:
			var id = ["kasthamandap", "dharahara"][i]
			button(
				jumps, 5 + i * 139, 5, 135 - 10 * i, 34, site_name(id), game.visit.bind(id), game.selected == id
			)
	var tools = rect(self, w - 247, 24, 223, 48, PANEL, 10, LINE)
	var photo = button(self, w - 360, 24, 104, 48, lang("Photo  P", "तस्बिर  P"), game.photo.open, false, PANEL)
	photo.tooltip_text = lang("Open photo mode", "तस्बिर मोड खोल्नुहोस्")
	button(
		tools,
		4,
		5,
		61,
		38,
		lang("नेपाली", "EN"),
		func():
			game.nepali = not game.nepali
			refresh()
	)
	button(tools, 67, 5, 61, 38, lang("Map", "नक्सा"), panel.bind("map"), page == "map")
	button(
		tools,
		130,
		5,
		88,
		38,
		lang("Settings", "सेटिङ"),
		panel.bind("settings"),
		page in ["settings", "graphics", "credits"]
	)
	var dock = rect(self, mid - 208, h - 81, 416, 57, PANEL, 11, LINE)
	var x = 6
	for key in MODES:
		var s = MODES[key]
		var item = button(
			dock, x, 6, 101, 45, lang(s[0], s[1]) + "   " + s[2], game.switch_mode.bind(key), game.mode == key
		)
		item.tooltip_text = lang(s[0], s[1]) + "   [" + s[2] + "]"
		x += 101
	if not page:
		var nav = rect(self, w - 312, h - 90, 288, 66, PANEL, 10, LINE)
		button(nav, 5, 8, 36, 50, "‹", game.step_site.bind(-1))
		button(nav, 247, 8, 36, 50, "›", game.step_site.bind(1))
		var no = game.stops.keys().find(game.selected) + 1
		label(nav, 44, 5, 202, 22, lang("STOP  %02d / %02d", "गन्तव्य  %02d / %02d") % [no, game.stops.size()], 12, GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var jump = button(nav, 41, 26, 206, 34, site_name(game.selected), game.visit.bind(game.selected, true))
		jump.add_theme_font_size_override("font_size", 15)
		jump.clip_text = true
		jump.tooltip_text = lang("About this stop  [I]", "थप विवरण  [I]")
		var hint = lang(
			"WASD  move     ·     Drag  look     ·     Q / E  down / up     ·     Scroll  speed",
			"WASD  चाल     ·     माउस  दृश्य     ·     Q / E  तल / माथि"
		)
		if game.mode == "walk":
			hint = lang(
				"WASD walk  ·  Shift run  ·  Space jump  ·  V motorbike  ·  " + (
					"Drag look  ·  Alt lock" if game.free_cursor else "Mouse look  ·  Alt cursor"
				),
				"WASD हिँड्नुहोस्  ·  Shift दौड  ·  Space उफ्रनुहोस्  ·  V मोटरसाइकल  ·  " + (
					"Alt  कर्सर लुकाउनुहोस्" if game.free_cursor else "Alt  कर्सर देखाउनुहोस्"
				)
			)
			if game.walker.bike.visible:
				hint = lang(
					"W accelerate  ·  A/D steer  ·  S reverse  ·  Space brake  ·  Shift faster  ·  V dismount",
					"W अगाडि  ·  A/D मोड्नुहोस्  ·  S पछाडि  ·  Space ब्रेक  ·  Shift छिटो  ·  V ओर्लनुहोस्"
				)
		if game.mode == "orbit":
			hint = lang(
				"Drag  rotate      ·      Scroll  zoom      ·      [  ]  change site",
				"माउस  घुमाउनुहोस्     ·     स्क्रोल  जुम     ·     [  ]  सम्पदा"
			)
		if game.mode == "tour":
			var caption = rect(self, mid - 291, h - 192, 582, 102, INK)
			label(caption, 18, 6, 546, 29, site_name(game.selected), 19, GOLD, true)
			label(caption, 18, 34, 546, 61, description(), 15).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		else:
			tips = label(self, mid - 287, h - 114, 574, 25, hint, 14)
			tips.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tips.add_theme_constant_override("outline_size", 5)
			tips.add_theme_color_override("font_outline_color", Color("172222c9"))
		if show_names and game.mode == "fly":
			for key in game.sites:
				var title = site_name(key)
				var len_px = TYPE.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 21
				var marker = button(
					self, 0, 0, len_px, 29, title, game.visit.bind(key, true), false, Color("192425dc")
				)
				marker.add_theme_font_size_override("font_size", 14)
				labels[key] = marker
		var map_button = button(self, 24, h - 200, 161, 161, "", panel.bind("map"))
		map_button.flat = true
		map_button.tooltip_text = lang("Open city map  [M]", "नक्सा  [M]")
		for state in ["hover", "focus", "pressed"]:
			map_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		var credit = label(self, 23, h - 33, 287, 24, "© OpenStreetMap contributors", 12)
		credit.add_theme_constant_override("outline_size", 4)
		credit.add_theme_color_override("font_outline_color", INK)
	elif page == "map":
		full_map()
	else:
		frame = rect(self, w - 411, 87, 387, h - 104, INK, 12, LINE)
		button(frame, 338, 9, 37, 37, "×", close)
		if page == "settings":
			settings()
		elif page == "graphics":
			graphics_options()
		elif page == "info":
			information()
		else:
			credits()
	queue_redraw()


func change_map(id):
	sheet_id = id
	refresh()


func map_uv(pos, bounds):
	return (Vector2(pos.x, pos.z) - bounds.position) / bounds.size


func on_lalitpur_map(here):
	return game.city.lalitpur.bounds.has_point(here) and (
		not game.city.districts.bounds.has_point(here) or not game.city.lalitpur.blocked(here)
	)


func full_map():
	var base = rect(self, size.x / 2 - 525, 91, 1050, size.y - 189, INK, 12, LINE)
	var regional = sheet_id == "region"
	var valley = sheet_id == "valley"
	var east = sheet_id == "bhaktapur_map"
	var south = sheet_id == "lalitpur"
	var wide = valley or east
	var title = lang("Kathmandu & Patan", "काठमाडौं र पाटन") if regional else lang("Landmarks", "सम्पदा")
	if valley:
		title = lang("Valley heritage", "उपत्यकाका सम्पदा")
	if east:
		title = lang("Bhaktapur", "भक्तपुर")
	if south:
		title = lang("Lalitpur District", "ललितपुर जिल्ला")
	label(base, 25, 10, 275, 40, title, 22, PAPER, true)
	var heading = "" if wide else lang("Old city walks", "पुरानो सहरको यात्रा")
	if regional:
		heading = lang("City map", "सहरको नक्सा")
	if south:
		heading = lang("Maps", "नक्साहरू")
	label(base, 770, 10, 222, 40, heading, 22, PAPER, true)
	button(base, 994, 8, 40, 38, "×", close)
	var sheet = REGION if regional else PLAN
	var bounds = game.city.districts.bounds if regional else game.city.bounds
	if valley:
		sheet = VALLEY
		bounds = game.city.overview
	if east:
		sheet = BHAKTAPUR
		bounds = game.city.bhaktapur
	if south:
		sheet = LALITPUR
		bounds = game.city.lalitpur.bounds
	var max_width = 681. if wide else 423.
	var margin = 88. if east else 62.
	var dim = sheet.get_size() * minf((base.size.y - margin) / sheet.get_height(), max_width / sheet.get_width())
	var origin = Vector2(662 if wide else 533, base.size.y * .5 - 12) - dim * .5
	if east:
		origin.y += 13.
	var plan = image_rect(base, sheet, origin.x, origin.y, dim.x, dim.y)
	if regional or east or south:
		var outline := PackedVector2Array()
		if south:
			for pair in district_places.outline:
				outline.append(Vector2(pair[0], pair[1]))
		plan.mouse_filter = MOUSE_FILTER_STOP
		plan.mouse_default_cursor_shape = Control.CURSOR_CROSS
		plan.gui_input.connect(
			func(event):
				if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
					var point = bounds.position + event.position / dim * bounds.size
					if not south or Geometry2D.is_point_in_polygon(point, outline):
						game.fly_to(point, south)
		)
	var landmarks = game.City.PINS.size()
	var keys = game.stops.keys()
	var pins = game.SPAWNS.keys()
	if regional:
		pins = keys.filter(func(k):
			return (k not in game.SPAWNS and k not in game.city.entries
				and k not in game.bhaktapur_walks and k not in game.lalitpur_walks))
	if south:
		pins = ["patan"] + game.lalitpur_walks
	if valley:
		pins = game.city.entries.keys()
	if east:
		pins = game.bhaktapur_walks + ["bhaktapur"]
	for index in pins.size():
		var key = pins[index]
		var walk = sheet_id == "core" and key not in game.City.PINS
		var rows = pins.size() if regional or south else landmarks
		var gap = 45. if walk or valley else minf(45., (base.size.y - 71.) / rows)
		if east:
			gap = minf(44., (base.size.y - 174.) / pins.size())
		var row = index - (landmarks if walk else 0)
		var t = button(
			base,
			763 if walk else 18,
			54 + row * gap,
			268 if walk else 286,
			gap - 2,
			"%02d    %s" % [keys.find(key) + 1, site_name(key)],
			game.visit.bind(key),
			key == game.selected
		)
		t.alignment = HORIZONTAL_ALIGNMENT_LEFT
		t.mouse_entered.connect(highlight.bind(key))
		t.focus_entered.connect(highlight.bind(key))
		var pt = origin + map_uv(game.city.location(key), bounds) * dim
		var mark = rect(base, pt.x - 4, pt.y - 4, 8, 8, INK, 4, GOLD)
		mark.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mark.tooltip_text = site_name(key)
		mark.gui_input.connect(
			func(event):
				if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
					game.visit(key)
		)
		placed[key] = mark
		if wide:
			var caption = site_name(key)
			var length = TYPE.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 16
			var x = pt.x - length * .5
			var y = pt.y - 37
			if east and key != "bhaktapur":
				x = pt.x - length - 9 if key in ["siddha_pokhari", "suryabinayak"] else pt.x + 9
				y = pt.y - 13
			x = clampf(x, origin.x, origin.x + dim.x - length)
			var tag = button(base, x, y, length, 27, caption, game.visit.bind(key), false, INK)
			tag.add_theme_font_size_override("font_size", 14)
			tag.mouse_entered.connect(highlight.bind(key))
	var here = map_uv(game.map_position(), bounds)
	if Rect2(Vector2.ZERO, Vector2.ONE).has_point(here):
		here = origin + here * dim
		var dot = rect(base, here.x - 5, here.y - 5, 10, 10, Color("218fe0"), 5, Color.WHITE)
		dot.mouse_filter = MOUSE_FILTER_IGNORE
	var x = 24 if wide else 765
	var y = 245 if valley else (58 if regional or south else 290)
	if east:
		y = base.size.y - 116
	var zoom = "core" if regional or valley else "region"
	var switch_label = (
		lang("Old city and landmarks", "पुरानो सहर र सम्पदा")
		if zoom == "core"
		else lang("Kathmandu & Patan", "काठमाडौं र पाटन")
	)
	button(base, x, y, 258, 41, switch_label, change_map.bind(zoom), false, Color("354443"))
	button(
		base,
		x,
		y + 48,
		258,
		41,
		lang("Kathmandu & Patan", "काठमाडौं र पाटन") if valley else lang("Valley heritage", "उपत्यकाका सम्पदा"),
		change_map.bind("region" if valley else "valley"),
		not south, Color("354443")
	)
	if east:
		label(base, 322, 10, 620, 33, lang("Choose a stop to visit, or click the map to fly there.",
			"गन्तव्य छान्नुहोस् वा उडेर पुग्न नक्सामा क्लिक गर्नुहोस्।"), 15, MUTE)
		button(base, x, y - 48, 258, 41, lang("Lalitpur District", "ललितपुर जिल्ला"), change_map.bind("lalitpur"), false, Color("354443"))
	else:
		button(base, x, y + 96, 258, 41, lang("Bhaktapur", "भक्तपुर"), change_map.bind("bhaktapur_map"), false, Color("354443"))
		if not south:
			button(base, x, y + 144, 258, 41, lang("Lalitpur District", "ललितपुर जिल्ला"), change_map.bind("lalitpur"), false, Color("354443"))
			y += 48
		y += 141
		rect(base, x + 7, y + 13, 10, 10, Color("218fe0"), 5, Color.WHITE)
		label(base, x + 29, y, 225, 35, lang("Your viewpoint", "तपाईंको स्थान"), 15)
		var tips = lang(
			"Choose a walk to start at street level. Select a landmark to orbit it. Press I for details.",
			"पैदल हिँड्न गन्तव्य छान्नुहोस्। परिक्रमा गर्न सम्पदा छान्नुहोस्। थप विवरणका लागि I थिच्नुहोस्।"
		)
		if regional:
			tips = lang(
				"Click land inside the outline to fly there. Choose a neighbourhood to walk its streets. Press I for details.",
				"उड्नका लागि सीमाभित्रको जमिनमा क्लिक गर्नुहोस्। हिँड्नका लागि टोल छान्नुहोस्। थप विवरणका लागि I थिच्नुहोस्।"
			)
		if valley:
			tips = lang(
				"Choose a landmark to orbit it. Press G to walk nearby or C to compare the two dates.",
				"परिक्रमा गर्न सम्पदा छान्नुहोस्। वरपर हिँड्न G र दुवै समयका दृश्य तुलना गर्न C थिच्नुहोस्।"
			)
		if south:
			place_finder(base, x, y + 39, origin, dim)
		elif base.size.y >= y + 119:
			label(base, x + 8, y + 33, 249, 104, tips, 15, MUTE).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label(base, 441 if wide else 312, base.size.y - 37, 442, 26, lang("North up    /    1 Apr 2015    ·    © OpenStreetMap contributors", "उत्तर माथि     ·     © OpenStreetMap contributors"), 13, MUTE).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	highlight(game.selected)


func place_finder(base, x, y, origin, dim):
	var hint = lang("Click the map to fly. Press G to walk nearby. Fewer roads were mapped in the hills in 2015.",
		"उड्न नक्सामा क्लिक गर्नुहोस्। नजिकै हिँड्न G थिच्नुहोस्। पहाडमा थोरै सडक नक्सामा छन्।")
	label(base, x + 8, y, 249, 74, hint, 15, MUTE).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var field := LineEdit.new()
	field.position = Vector2(x, y + 80)
	field.size = Vector2(258, 38)
	field.placeholder_text = lang("Fly to a place…", "ठाउँ खोजेर उड्नुहोस्…")
	field.clear_button_enabled = true
	field.add_theme_font_override("font", TYPE)
	field.add_theme_color_override("font_color", PAPER)
	field.add_theme_color_override("font_placeholder_color", MUTE)
	field.add_theme_stylebox_override("normal", style(Color("354443"), 6, LINE))
	base.add_child(field)
	var results := ItemList.new()
	results.position = Vector2(x, y + 125)
	results.size = Vector2(258, base.size.y - y - 144)
	results.add_theme_font_override("font", TYPE)
	results.add_theme_color_override("font_color", PAPER)
	results.add_theme_color_override("font_hovered_color", GOLD)
	results.add_theme_font_size_override("font_size", 15)
	results.add_theme_constant_override("v_separation", 9)
	results.add_theme_stylebox_override("panel", style(Color.TRANSPARENT, 0, Color.TRANSPARENT))
	base.add_child(results)
	var marker = rect(base, 0, 0, 12, 12, GOLD, 6, INK)
	marker.mouse_filter = MOUSE_FILTER_IGNORE
	var show_point = func(index):
		marker.visible = index >= 0
		if marker.visible:
			var uv = (results.get_item_metadata(index) - game.city.lalitpur.bounds.position) / game.city.lalitpur.bounds.size
			marker.position = origin + uv * dim - Vector2(6, 6)
	var search = func(query):
		var term = query.strip_edges().to_lower()
		results.clear()
		for key in HILL_STOPS.keys() if term.is_empty() else district_places.places.keys():
			var entry = district_places.places[key]
			var local = HILL_STOPS.get(key, entry[1])
			if not term.is_empty() and term not in entry[0].to_lower() and term not in local:
				continue
			var index = results.add_item(lang(entry[0], local))
			results.set_item_metadata(index, Vector2(entry[2], entry[3]))
		show_point.call(0 if results.item_count and not term.is_empty() else -1)
		if not results.item_count:
			results.add_item(lang("No places found", "ठाउँ भेटिएन"), null, false)
	results.item_selected.connect(func(i): game.fly_to(results.get_item_metadata(i), true))
	results.gui_input.connect(func(event):
		if event is InputEventMouseMotion and results.get_item_metadata(0) != null:
			show_point.call(results.get_item_at_position(event.position, true)))
	results.mouse_exited.connect(show_point.bind(-1))
	field.text_changed.connect(search)
	field.text_submitted.connect(func(_query):
		if results.get_item_metadata(0) != null:
			game.fly_to(results.get_item_metadata(0), true))
	search.call("")


func highlight(selected):
	for key in placed:
		var dot = placed[key]
		dot.add_theme_stylebox_override("panel", style(Color("ee5526") if key == selected else INK, 6, PAPER))
		dot.pivot_offset = Vector2(4, 4)
		dot.scale = Vector2.ONE * (1.9 if key == selected else 1.)
		dot.z_index = 1 if key == selected else 0


func settings_slider(id, y, maximum, interval, value):
	var slider = HSlider.new()
	slider.name = id
	slider.position = Vector2(22, y)
	slider.size = Vector2(340, 24)
	slider.max_value = maximum
	slider.step = interval
	slider.value = value
	frame.add_child(slider)
	return slider


func settings():
	label(frame, 21, 10, 307, 40, lang("Explore", "अन्वेषण"), 23, PAPER, true)
	label(frame, 23, 54, 256, 26, lang("Time of day  /  Kathmandu", "स्थानीय समय"), 16, GOLD)
	var clock = label(frame, 293, 52, 80, 29, "", 18)
	var slider = settings_slider("Clock", 84, 23.75, .25, game.hour)
	slider.accessibility_name = lang("Time of day", "स्थानीय समय")
	var offer_morning = func(t): return t < 6. or t >= 18.5
	var quick = button(
		frame,
		20,
		117,
		145,
		37,
		"",
		func(): slider.value = 8.5 if offer_morning.call(game.hour) else 20.,
		false,
		Color("354443")
	)
	var update = func(t):
		clock.text = "%02d:%02d" % [int(t), roundi(fmod(t, 1) * 60)]
		quick.text = (
			lang("Morning  08:30", "बिहान  08:30")
			if offer_morning.call(t)
			else lang("Night  20:00", "राति  20:00")
		)
		game.hour = t
		game.light()
	slider.value_changed.connect(update)
	update.call(game.hour)
	var power = button(
		frame,
		172,
		117,
		194,
		37,
		(
			lang("Load shedding  ·  On", "लोडसेडिङ  ·  चालु")
			if game.load_shedding
			else lang("Load shedding  ·  Off", "लोडसेडिङ  ·  बन्द")
		),
		toggle_power,
		game.load_shedding,
		Color("354443")
	)
	power.tooltip_text = lang(
		"Simulate a power cut at night. Butter lamps stay lit.",
		"राति बिजुली काटिएको दृश्य हेर्नुहोस्। बत्ती निभे पनि दियो बलिरहन्छ।"
	)
	var rain = settings_slider("Rain", 207, 100, 5, game.rain * 100.)
	rain.accessibility_name = lang("Rain intensity", "वर्षाको तीव्रता")
	var caption = lang("Rain   %d%%", "वर्षा   %d%%")
	var intensity = label(frame, 23, 165, 127, 36, caption % rain.value, 16, GOLD)
	rain.value_changed.connect(
		func(value):
			intensity.text = caption % value
			game.rain = value / 100.
			game.light()
	)
	button(
		frame, 150, 165, 108, 36, lang("Dry season", "सुक्खा"), func(): rain.value = 0, false, Color("354443")
	)
	button(
		frame, 264, 165, 102, 36, lang("Monsoon", "मनसुन"), func(): rain.value = 100, false, Color("354443")
	)
	preset_row(247, lang("Graphics", "दृश्य गुणस्तर"))
	button(
		frame,
		201,
		246,
		165,
		34,
		lang("Adjust graphics", "दृश्य मिलाउनुहोस्"),
		panel.bind("graphics"),
		false,
		Color("354443")
	)
	button(
		frame,
		21,
		334,
		167,
		38,
		lang(
			"Hide names" if show_names else "Show names",
			"नाम लुकाउनुहोस्" if show_names else "नाम देखाउनुहोस्"
		),
		toggle_labels,
		false,
		Color("354443")
	)
	button(
		frame, 194, 334, 172, 38,
		lang("Sound off  ·  N", "ध्वनि बन्द  ·  N") if game.engines.muted else lang("Sound on  ·  N", "ध्वनि चालु  ·  N"),
		toggle_sound, not game.engines.muted, Color("354443")
	)
	var tips = lang(
		"B    Compare dates       H    Hide interface\nI     About this stop               M    Map\n[  ]  Previous / next     Home    Start view\nF11   Fullscreen           Esc    Back",
		"B   तुलना     H   मेनु लुकाउनुहोस्\nI    सम्पदा     M   नक्सा\n[  ]   अघि / पछि     Home   सुरुको दृश्य\nF11   पूर्ण स्क्रिन     Esc    फर्कनुहोस्"
	)
	label(frame, 24, 378, 347, 113, tips, 15, MUTE)
	button(
		frame,
		21,
		500,
		345,
		40,
		lang("Sources & accuracy", "स्रोत र शुद्धता"),
		panel.bind("credits"),
		false,
		Color("354443")
	)
	button(frame, 21, 552, 345, 40, lang("Return to Durbar Square", "दरबार क्षेत्रमा फर्कनुहोस्"), game.home, true)


func toggle_sound():
	game.engines.muted = not game.engines.muted
	if page == "settings":
		refresh()


func toggle_power():
	game.load_shedding = not game.load_shedding
	refresh()


func option_row(y, title, choices, selected, key):
	label(frame, 23, y, 330, 31, title, 16, GOLD)
	var width = 348. / choices.size()
	for i in choices.size():
		button(frame, 20 + width * i, y + 37, width - 5, 36, choices[i], select_option.bind(key, i), selected == i)


func preset_row(y, title):
	var names = lang(["Low", "Medium", "High"], ["न्यून", "मध्यम", "उच्च"])
	var selected = game.PRESETS.find(game.options)
	if selected == -1:
		title += lang("  ·  Custom", "  ·  आफ्नै")
	option_row(y, title, names, selected, "preset")


func select_option(key, index):
	if key == "preset":
		game.graphics(index)
	else:
		game.options[key] = index
		game.apply_graphics()
	refresh()


func graphics_options():
	label(frame, 21, 10, 215, 40, lang("Graphics", "दृश्य गुणस्तर"), 22, PAPER, true)
	rate = label(frame, 229, 10, 95, 40, "", 16, GOLD)
	rate.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	preset_row(59, lang("Preset", "पूर्वनिर्धारित"))
	var opts = game.options
	var scales = []
	for scale in game.SCALES:
		scales.append(str(scale) + "%")
	option_row(151, lang("3D resolution", "३डी रिजोल्युसन"), scales, opts.scale, "scale")
	var off = lang("Off", "बन्द")
	option_row(
		243, lang("Edge smoothing", "किनारा मिलाउने"), [off, lang("Fast", "छिटो"), "2×", "4×"], opts.aa, "aa"
	)
	option_row(335, lang("Shadow distance", "छायाको दूरी"), [off, "175 m", "310 m"], opts.shadows, "shadows")
	var detail = lang(["Low", "Medium", "High"], ["न्यून", "मध्यम", "उच्च"])
	option_row(427, lang("Models and effects", "नमुना र प्रभावहरू"), detail, opts.detail, "detail")
	button(
		frame,
		21,
		frame.size.y - 64,
		345,
		40,
		lang("Back to settings", "सेटिङमा फर्कनुहोस्"),
		panel.bind("settings"),
		true
	)


func toggle_labels():
	show_names = not show_names
	refresh()


func article(y, height):
	var text = RichTextLabel.new()
	text.position = Vector2(22, y)
	text.size = Vector2(344, height)
	text.bbcode_enabled = true
	text.add_theme_font_override("normal_font", TYPE)
	text.add_theme_font_size_override("normal_font_size", 15)
	text.add_theme_color_override("default_color", PAPER)
	text.add_theme_constant_override("line_separation", 5)
	text.meta_clicked.connect(
		func(url):
			if str(url).begins_with("https://"):
				OS.shell_open(url)
	)
	frame.add_child(text)
	return text


func link(title, url):
	return "[color=#f8bb70][url=%s]%s[/url][/color]" % [url, title]


func information():
	var site = game.sites[game.selected]
	label(frame, 20, 11, 313, 37, site_name(game.selected), 21, PAPER, true)
	var text = article(268, frame.size.y - 342)
	var record = current_record()
	var updated = game.city.rebuilt and "rebuilt" in site
	var detail = description() + "\n\n"
	if game.city.rebuilt and not updated:
		detail = lang("This stop shows April 2015.", "यो ठाउँमा २०७१ चैतको दृश्य छ।") + "\n\n" + detail
	if "target" in site:
		if game.selected in ["thamel", "asan", "indra_chowk"]:
			detail += lang(
				"Shop names are fictional. The displays and parked motorbikes are estimates.\n\n",
				"पसलका नाम काल्पनिक हुन्। सामानको सजावट र मोटरसाइकल राखिएका ठाउँ अनुमानमा आधारित छन्।\n\n"
			)
		label(
			frame,
			21,
			49,
			345,
			23,
			lang("City walk  /  Estimated scenery", "सहरको यात्रा  /  अनुमानित दृश्य"),
			14,
			GOLD
		)
		var detail_map = AtlasTexture.new()
		detail_map.atlas = REGION if "spawn" in site else PLAN
		var bounds = game.city.districts.bounds if "spawn" in site else game.city.bounds
		if game.selected in game.bhaktapur_walks:
			detail_map.atlas = BHAKTAPUR
			bounds = game.city.bhaktapur
		if game.selected in game.lalitpur_walks:
			detail_map.atlas = LALITPUR
			bounds = game.city.lalitpur.bounds
		var center = map_uv(game.city.pins[game.selected], bounds) * detail_map.atlas.get_size()
		detail_map.region = Rect2(center - Vector2(172, 86), Vector2(345, 172))
		image_rect(frame, detail_map, 21, 83, 345, 172)
		rect(frame, 188, 164, 10, 10, Color("ee5526"), 5, INK)
		detail += (
			link("© OpenStreetMap contributors", "https://www.openstreetmap.org/" + site.osm_id + "/history") + "\n"
		)
	else:
		var grade = record.accuracy if game.selected in game.city.models else "D"
		if game.city.after and site.accuracy_after:
			grade = site.accuracy_after
		var status = STATUS[site.damage_2015][int(game.nepali)]
		if game.city.rebuilt:
			status = lang("Rebuilt", "पुनर्निर्मित") if updated else lang("April 2015", "चैत २०७१")
		label(frame, 21, 49, 345, 23, lang("Accuracy ", "शुद्धता ") + grade + "    /    " + status, 14, GOLD)
		rect(frame, 21, 83, 345, 172, Color("101918"))
		var filename = site.id + ("_today" if updated else "") + ".jpg"
		image_rect(frame, load("res://photos/" + filename), 21, 83, 345, 172)
		var photo = record.photo
		if not updated:
			if site.built:
				detail += str(site.built) + "  "
			if site.built_by:
				detail += str(site.built_by)
			if site.built or site.built_by:
				detail += "\n\n"
		if game.city.after and game.city.models.get(game.selected, []).size() < 2:
			detail += (
				lang(
					"The original model remains visible. Damage geometry is unavailable.",
					"क्षतिको छुट्टै नमुना उपलब्ध छैन।"
				)
				+ "\n\n"
			)
		detail += (
			link(photo.author, photo.url)
			+ "  ·  "
			+ photo.date
			+ "\n"
			+ link(photo.license, photo.license_url)
			+ "\n\n"
		)
	detail += lang("Sources", "स्रोत") + "\n"
	for source in record.sources:
		detail += link(source.title, source.url) + "\n"
	text.text = detail
	button(
		frame,
		21,
		frame.size.y - 59,
		166,
		39,
		lang("Walk here", "यहाँ हिँड्नुहोस्"),
		game.switch_mode.bind("walk"),
		false,
		Color("354443")
	)
	button(
		frame, 196, frame.size.y - 59, 170, 39, lang("Orbit site", "परिक्रमा"), game.switch_mode.bind("orbit"), true
	)


func credits():
	label(frame, 20, 10, 306, 40, lang("Sources & accuracy", "स्रोत र शुद्धता"), 22, PAPER, true)
	var text = article(65, frame.size.y - 143)
	text.text = (
		lang(
			"The map shows 1 April 2015. After shows reported damage through May 2015, including aftershocks. Some buildings were missing from the map. Unknown damage is left unchanged. Rebuilt shows the new Dharahara and Kasthamandap in their 2015 surroundings.\n\nA   Measured      B   Photo estimates\nC   General form      D   Placeholder\n\nMost heights, trees, façades, street details and collapsed remains are estimates. Traffic, rain, night lighting and power cuts are illustrative.",
			"नक्सा १ अप्रिल २०१५ को हो। भूकम्पपछिको दृश्यमा मेसम्मको क्षति समावेश छ। केही भवन नक्सामा छैनन्। क्षति अपुष्ट भए मूल स्वरूप देखाइएको छ। पुनर्निर्मित दृश्यमा धरहरा र काष्ठमण्डप मात्र परिवर्तन हुन्छन्।\n\nA   नापिएको      B   तस्बिरबाट अनुमान\nC   सामान्य रूप      D   नमुना\n\nअधिकांश उचाइ, रुख र भग्नावशेष अनुमानित हुन्। सवारी आवागमन, वर्षा, रातको प्रकाश र लोडसेडिङ उदाहरणका लागि देखाइएका हुन्।"
		)
		+ "\n\n"
		+ FileAccess.get_file_as_string("res://credits.txt")
	)
	button(
		frame,
		21,
		frame.size.y - 62,
		345,
		40,
		lang("Back to settings", "सेटिङमा फर्कनुहोस्"),
		panel.bind("settings"),
		true
	)


func _process(_delta):
	if not game or not visible:
		return
	if rate:
		rate.text = "%d FPS" % Engine.get_frames_per_second()
		return
	queue_redraw()
	var bounds = []
	if game.city.rebuilt:
		bounds.append(Rect2(20, 95, 282, 52))
	var order = labels.keys()
	order.sort_custom(
		func(a, b):
			return (
				game.camera.position.distance_squared_to(game.city.pins[a])
				< game.camera.position.distance_squared_to(game.city.pins[b])
			)
	)
	var total = 0
	for key in order:
		var item = labels[key]
		var height = game.city.landmarks[key][3] if key in game.city.landmarks else 10.
		if game.city.after and game.sites[key].get("damage_2015") == "collapsed":
			height = 11. if key == "dharahara" else 2.
		if game.city.rebuilt and key == "dharahara":
			height = 82.
		var world = game.city.location(key) + Vector3.UP * (height + 1.6)
		var dist = world.distance_to(game.camera.position)
		item.visible = false
		if dist > 245. or total >= 3 or game.camera.is_position_behind(world):
			continue
		var pt = game.camera.unproject_position(world)
		var area = Rect2((pt - Vector2(item.size.x * .5, 41)).round(), item.size)
		if not Rect2(12, 103, size.x - 24, size.y - 247).encloses(area):
			continue
		var clear = true
		for other in bounds:
			if other.intersects(area.grow(12)):
				clear = false
		if not clear:
			continue
		var ray = PhysicsRayQueryParameters3D.create(game.camera.position, world, 2)
		if game.get_world_3d().direct_space_state.intersect_ray(ray):
			continue
		item.position = area.position
		item.visible = true
		bounds.append(area)
		total += 1


func clip_minimap(circle, bounds):
	var a = bounds.position
	var b = bounds.end
	var tile = PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
	return Geometry2D.intersect_polygons(circle, tile)[0]


func draw_frame(texture, limit):
	var source = texture.get_size()
	var fitted = source * minf(size.x / source.x, size.y / source.y)
	var start = (size - fitted) * .5
	var fraction = clampf((limit - start.x) / fitted.x, 0., 1.)
	draw_rect(Rect2(0, 0, limit, size.y), Color(INK, 1.))
	if fraction > 0.:
		var scale = Vector2(fraction, 1.)
		draw_texture_rect_region(texture, Rect2(start, fitted * scale), Rect2(Vector2.ZERO, source * scale))


func _draw():
	if page == "split" and frames.size() == 2:
		var x = size.x * split
		draw_frame(frames[1], size.x)
		draw_frame(frames[0], x)
		draw_line(Vector2(x, 0), Vector2(x, size.y), PAPER, 3.)
		draw_circle(Vector2(x, size.y * .5), 23, INK, true, -1., true)
		draw_string(TYPE, Vector2(x - 14, size.y * .5 + 6), "‹  ›", HORIZONTAL_ALIGNMENT_CENTER, 28, 22, GOLD)
		return
	if not game or page:
		return
	for key in labels:
		var item = labels[key]
		if item.visible:
			var p = item.position + Vector2(item.size.x * .5, item.size.y)
			draw_line(p, p + Vector2(0, 11), PAPER, 1.5)
			draw_circle(p + Vector2(0, 12), 4., INK)
			draw_circle(p + Vector2(0, 12), 2.5, GOLD)
	var center = Vector2(104, size.y - 119)
	draw_circle(center, 81., PANEL, true, -1., true)
	var pos = game.map_position()
	var wide = not game.city.bounds.grow(-157).has_point(Vector2(pos.x, pos.z))
	var bounds = game.city.districts.bounds if wide else game.city.bounds
	var sheet = REGION if wide else PLAN
	var tile = -1
	var here = Vector2(pos.x, pos.z)
	if game.city.bhaktapur.has_point(here):
		sheet = BHAKTAPUR
		bounds = game.city.bhaktapur
	elif on_lalitpur_map(here):
		sheet = LALITPUR
		bounds = game.city.lalitpur.bounds
	elif not bounds.has_point(here):
		sheet = VALLEY
		bounds = game.city.overview
	for key in game.city.neighborhoods:
		var area = game.city.neighborhoods[key]
		# Stay on the continuous city map until the entire circle fits on the detailed sheet.
		if area.has_point(here) and (sheet == VALLEY or area.grow(-157.).has_point(here)):
			tile = game.city.neighborhoods.keys().find(key)
			bounds = area
			sheet = SITES
			break
	var radius = 1100. if sheet == VALLEY else (650. if sheet == LALITPUR else 157.)
	var circle = PackedVector2Array()
	for i in 80:
		circle.append(here + Vector2.from_angle(i * TAU / 80.) * radius)
	if (tile >= 0 or sheet == BHAKTAPUR or sheet == LALITPUR) and not bounds.grow(-radius).has_point(here):
		circle = clip_minimap(circle, bounds)
	var pts = PackedVector2Array()
	var tex = PackedVector2Array()
	for point in circle:
		pts.append(center + (point - here) * (73. / radius))
		var uv = (point - bounds.position) / bounds.size
		if tile >= 0:
			uv = (uv.clampf(.002, .998) + Vector2(tile % 2, tile / 2)) * .5
		tex.append(uv)
	draw_colored_polygon(pts, Color.WHITE, tex, sheet)
	draw_arc(center, 74, 0, TAU, 100, GOLD, 1.5, true)
	draw_circle(center + Vector2(0, -72), 12, INK)
	draw_string(TYPE, center + Vector2(-5, -67), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, PAPER)
	var bearing = -game.camera.rotation.y
	var arrow = PackedVector2Array()
	for v in [Vector2(0, -14), Vector2(10, 11), Vector2(0, 6), Vector2(-10, 11), Vector2(0, -14)]:
		arrow.append(center + v.rotated(bearing))
	draw_colored_polygon(arrow.slice(0, 4), Color("e65325"))
	draw_polyline(arrow, INK, 2., true)
