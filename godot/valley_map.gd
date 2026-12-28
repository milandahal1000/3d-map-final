extends Control

var plan = load("res://map/valley_plan.png")
const WATER = Color("417f89")
const INK = Color("183936")
const PAPER = Color("fff5de")
const PIN = Color("954626")
const PLAYER = Color("007069")

var hud
var bounds: Rect2
var center: Vector2
var zoom := 1.
var outlines := []
var pins := {}
var press := Vector2.INF
var dragging := false
var highlight := Vector2.INF
var hovered := ""
var tiles := []
var lines: FileAccess
var cached := {}


func setup(owner_hud, data):
	hud = owner_hud
	clip_contents = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var r = data.frame
	bounds = Rect2(r[0], r[1], r[2], r[3])
	center = bounds.get_center()
	for ring in data.outlines:
		var polygon := PackedVector2Array()
		for point in ring:
			polygon.append(Vector2(point[0], point[1]))
		outlines.append(polygon)
	for id in hud.game.stops:
		var p = hud.game.city.location(id)
		pins[id] = Vector2(p.x, p.z)
	lines = FileAccess.open("res://map/valley_lines.bin", FileAccess.READ)
	for tile in data.tiles:
		var area = Rect2(Vector2(tile[0], tile[1]), Vector2(tile[2] - tile[0], tile[3] - tile[1]))
		tiles.append([area.grow(1.), int(tile[4]), int(tile[5]), int(tile[6])])
	mouse_exited.connect(func():
		hovered = ""
		queue_redraw())


func ratio() -> float:
	return zoom * minf((size.x - 40.) / bounds.size.x, (size.y - 32.) / bounds.size.y)


func screen(p: Vector2) -> Vector2:
	return size * .5 + (p - center) * ratio()


func world(p: Vector2) -> Vector2:
	return center + (p - size * .5) / ratio()


func zoom_at(factor: float, pivot: Vector2):
	var before = world(pivot)
	zoom = clampf(zoom * factor, 1., 384.)
	center = (center + before - world(pivot)).clamp(bounds.position, bounds.end)
	if zoom == 1.:
		center = bounds.get_center()
	queue_redraw()


func fit():
	zoom_at(0., size * .5)


func focus_pin(id):
	center = pins[id]
	zoom = 120.
	queue_redraw()


func nearest(at: Vector2) -> String:
	var distance = 8.
	var key = ""
	for id in pins:
		var gap = screen(pins[id]).distance_to(at)
		if gap < distance:
			distance = gap
			key = id
	return key


func _gui_input(event):
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom_at(1.5 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1. / 1.5, event.position)
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			var id = nearest(event.position)
			var p = pins[id] if id else world(event.position)
			if hud.waypoint.is_finite() and screen(hud.waypoint).distance_to(event.position) <= 12.:
				hud.waypoint = Vector2.INF
			elif id or outlines.any(func(ring): return Geometry2D.is_point_in_polygon(p, ring)):
				hud.waypoint = p
			queue_redraw()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				press = event.position
				dragging = false
			elif press.is_finite():
				press = Vector2.INF
				if dragging:
					dragging = false
					return
				var id = nearest(event.position)
				if id:
					hud.game.visit(id)
					return
				var p = world(event.position)
				for ring in outlines:
					if Geometry2D.is_point_in_polygon(p, ring):
						hud.game.fly_to(p, true)
						return
	elif event is InputEventMouseMotion:
		if press.is_finite() and (dragging or press.distance_to(event.position) > 4.):
			dragging = true
			center = (center - event.relative / ratio()).clamp(bounds.position, bounds.end)
			queue_redraw()
		var id = "" if dragging else nearest(event.position)
		if hovered != id:
			hovered = id
			queue_redraw()
	elif event is InputEventMagnifyGesture:
		zoom_at(event.factor, event.position)
	elif event is InputEventPanGesture:
		center = (center + event.delta * 30. / ratio()).clamp(bounds.position, bounds.end)
		queue_redraw()


func draw_streets():
	var visible_area = Rect2(world(Vector2.ZERO), size / ratio())
	var batches = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
	for tile in tiles:
		if tile[0].intersects(visible_area):
			if not cached.has(tile[2]):
				lines.seek(tile[2] * 8)
				cached[tile[2]] = lines.get_buffer(tile[3] * 8).to_vector2_array()
			batches[tile[1]].append_array(cached[tile[2]])
		else:
			cached.erase(tile[2])
	draw_set_transform(screen(Vector2.ZERO), 0., Vector2.ONE * ratio())
	for i in batches.size():
		if batches[i].is_empty():
			continue
		var width = maxf(1.2 / ratio(), [9., 3., 6., 10.][i])
		if i > 0:
			draw_multiline(batches[i], Color("aa8865"), width + 1.5 / ratio(), true)
		draw_multiline(batches[i], [WATER, PAPER, Color.WHITE, Color("ffdf9f")][i], width, true)
	draw_set_transform(Vector2.ZERO)


func caption(p: Vector2, title: String, font, px: int):
	var w = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var baseline = (p + Vector2(-w * .5, px * .35)).round()
	draw_string_outline(font, baseline, title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, PAPER)
	draw_string(font, baseline, title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, INK)


func _draw():
	draw_rect(Rect2(Vector2.ZERO, size), Color("c5c6af"))
	draw_texture_rect(plan, Rect2(screen(bounds.position), bounds.size * ratio()), false)
	if ratio() > .19:
		draw_streets()
	var occupied = []
	if zoom <= 3.:
		var titles = [hud.lang("Kathmandu", "काठमाडौं"), hud.lang("Bhaktapur", "भक्तपुर"), hud.lang("Lalitpur", "ललितपुर")]
		var anchors = [Vector2(-3800, -7000), Vector2(19300, 3600), Vector2(3200, 14700)]
		var offsets = [Vector2(-134, 0), Vector2(123, 0), Vector2(-140, 0)]
		for i in titles.size():
			var p = screen(anchors[i])
			var width = hud.DISPLAY.get_string_size(titles[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			var leader = offsets[i] - offsets[i].normalized() * (width * .5 + 8.)
			draw_line(p, p + leader, INK, 1.25, true)
			draw_circle(p, 3., INK, true, -1., true)
			caption(p + offsets[i], titles[i], hud.DISPLAY, 20)
	else:
		occupied.append(Rect2(0., size.y - 60., 170., 60.))
		occupied.append(Rect2(0., 0., 60., 70.))
		for pin in pins.values():
			occupied.append(Rect2(screen(pin) - Vector2(8, 8), Vector2(16, 16)))
		for id in hud.district_places.places:
			var row = hud.district_places.places[id]
			var p = screen(Vector2(row[2], row[3]))
			if not Rect2(Vector2.ZERO, size).grow(-18).has_point(p):
				continue
			var title = hud.lang(row[0], hud.HILL_STOPS.get(id, row[1]))
			var w = hud.TYPE.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 13.
			var box = Rect2(p - Vector2(w * .5, 14), Vector2(w, 28))
			for shift in [Vector2.UP * 21., Vector2.DOWN * 42.]:
				if not occupied.any(func(other): return box.intersects(other)):
					break
				p += shift
				box.position += shift
			if not Rect2(Vector2.ZERO, size).encloses(box) or occupied.any(func(other): return box.intersects(other)):
				continue
			occupied.append(box)
			caption(p, title, hud.TYPE, 14)
	for id in pins:
		var p = screen(pins[id])
		var radius = 3. if zoom < 4. else 5.
		draw_circle(p, radius + 1.3, PAPER, true, -1., true)
		draw_circle(p, radius, PIN, true, -1., true)
	var pos = hud.game.map_position()
	var here = screen(Vector2(pos.x, pos.z))
	if hud.waypoint.is_finite():
		var target = screen(hud.waypoint)
		# Clip the line before dashing it, even at street-level zoom.
		var line = Geometry2D.intersect_polyline_with_polygon(
			PackedVector2Array([here, target]), PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]))
		for segment in line:
			draw_dashed_line(segment[0], segment[-1], PIN, 2., 6.)
		draw_circle(target, 10., INK, true, -1., true)
		draw_circle(target, 7., hud.GOLD, true, -1., true)
		draw_circle(target, 3., INK)
	if hud.game.walker.fallen_bike:
		var bike = hud.game.walker.fallen_bike.global_position
		var point = screen(Vector2(bike.x, bike.z))
		draw_circle(point, 11., INK, true, -1., true)
		draw_circle(point, 8., hud.GOLD, true, -1., true)
		caption(point + Vector2.DOWN * 24., hud.lang("Motorbike", "मोटरसाइकल"), hud.TYPE, 15)
	draw_circle(here, 7., PAPER, true, -1., true)
	draw_circle(here, 5., PLAYER, true, -1., true)
	if highlight.is_finite():
		draw_circle(screen(highlight), 10., INK, false, 3., true)
	if hovered:
		caption(screen(pins[hovered]) - Vector2(0, 20), hud.site_name(hovered), hud.TYPE, 16)
	var metres = 10000.
	for step in [5000., 2000., 1000., 500., 200., 100., 50., 20., 10.]:
		if step * ratio() < 48.:
			break
		metres = step
	var a = Vector2(21., size.y - 19.)
	var b = a + Vector2(metres * ratio(), 0.)
	draw_polyline(PackedVector2Array([a + Vector2.UP * 6, a, b, b + Vector2.UP * 6]), INK, 2.)
	caption((a + b) * .5 + Vector2.UP * 15, ("%d km" % (metres / 1000.)) if metres >= 1000 else ("%d m" % metres), hud.TYPE, 13)
	caption(Vector2(27, 26), "N", hud.TYPE, 15)
	draw_colored_polygon(PackedVector2Array([Vector2(27, 40), Vector2(21, 60), Vector2(27, 56), Vector2(33, 60)]), INK)
