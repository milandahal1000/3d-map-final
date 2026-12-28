extends Control

const FONT = preload("res://fonts/NotoSans-Medium.ttf")
const PLAN = preload("res://map/streets.png")
const INK = Color("10252df5")
const WHITE = Color("f5f6ef")
const MINT = Color("68e5c5")
const GOLD = Color("ffd283")
const QUIET = Color("a8bdbe")
const VIEWS = ["Daylight","Dusk","Night"]
const QUALITY = ["Low","Auto","High"]
var game
var page := 0
var zoom := .25
var center := Vector2.ZERO
var search := LineEdit.new()
var matches := []
var dragging := false
var pointer := Vector2.ZERO
var travel := 0.
var corner = StyleBoxFlat.new()
var idle = StyleBoxFlat.new()
var accent = StyleBoxFlat.new()
var nearest := ""
var refresh := 0.
var buttons := []
var focus := Vector2.ZERO


func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for box in [corner,idle,accent]:
		box.set_corner_radius_all(9)
	corner.bg_color = INK
	idle.bg_color = Color("24414b")
	accent.bg_color = MINT
	add_child(search)
	search.position = Vector2(32,107)
	search.size = Vector2(265,42)
	search.placeholder_text = "Search Kathmandu"
	search.add_theme_font_override("font",FONT)
	search.add_theme_font_size_override("font_size",16)
	search.text_changed.connect(filter_places)
	search.text_submitted.connect(func(_q):
		if matches:
			select(matches[0]))
	search.hide()


func _process(dt):
	refresh -= dt
	if refresh<=0.:
		refresh = .52
		var best = INF
		for name_id in game.tiles.doc.places:
			var d = coord(name_id).distance_to(game.here)
			if d<best:
				best = d
				nearest = name_id
	queue_redraw()


func coord(id):
	var point = game.tiles.doc.places[id]
	return Vector2(point[0],point[1])


func panel(id):
	page = id
	search.visible = page==2
	if page==2:
		center = game.here
		zoom = .38
		search.clear()
		filter_places("")
	dragging = false
	queue_redraw()


func filter_places(term):
	matches.clear()
	for n in game.tiles.doc.places:
		if term.is_empty() or n.to_lower().contains(term.to_lower()):
			matches.append(n)
			if matches.size()>=maxi(4,int((size.y-295.)/37.)):
				break


func select(id):
	center = coord(id)
	zoom = .47
	game.goal = center
	search.release_focus()


func screen():
	return size*.5+Vector2(160,0)


func project(p):
	return screen()+(p-center)*zoom


func _input(event):
	if page==0:
		return
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		game.menu(0)
		accept_event()
		return
	if event is InputEventMouseButton:
		var p = event.position
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				for entry in buttons:
					if entry[0].has_point(p):
						entry[1].call()
						accept_event()
						return
				dragging = page==2 and p.x>318.
				travel = 0.
			else:
				if dragging and travel<5. and p.x>318.:
					var target = center+(p-screen())/zoom
					if Geometry2D.is_point_in_polygon(target,game.tiles.boundary):
						game.goal = target
				dragging = false
		if page==2 and p.x>318. and event.pressed:
			var old = center+(p-screen())/zoom
			if event.button_index==MOUSE_BUTTON_WHEEL_UP:
				zoom = minf(4.,zoom*1.28)
			if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
				zoom = maxf(.032,zoom/1.28)
			center = old-(p-screen())/zoom
			if event.button_index==MOUSE_BUTTON_RIGHT:
				game.goal = Vector2.INF
	if event is InputEventMouseMotion and dragging:
		center -= event.relative/zoom
		travel += event.relative.length()


func label(p,text,sz=16,tone=WHITE,width=-1.):
	draw_string(FONT,p,text,HORIZONTAL_ALIGNMENT_LEFT,width,sz,tone)


func centered(x,y,text,sz=16,tone=WHITE):
	label(Vector2(x-FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x*.5,y),text,sz,tone)


func box(x,y,w,h,style=0):
	draw_style_box([corner,idle,accent][style],Rect2(x,y,w,h))


func button(x,y,w,h,text,action,selected=false):
	var rect = Rect2(x,y,w,h)
	buttons.append([rect,action])
	var hover = rect.has_point(get_local_mouse_position())
	box(x,y,w,h,2 if selected or hover else 1)
	centered(x+w*.5,y+h*.5+5,text,15,INK if selected or hover else WHITE)


func draw_map():
	draw_rect(Rect2(Vector2.ZERO,size),Color("293f43"))
	var w = 16384.*zoom
	draw_texture_rect(PLAN,Rect2(project(Vector2(-8192,-8192)),Vector2(w,w)),false)
	var line = PackedVector2Array()
	for p in game.tiles.boundary:
		line.append(project(p))
	draw_polyline(line,Color("95c6ba"),1.5,true)
	for station in game.tiles.homes:
		var point = project(Vector2(station.x,station.y))
		if point.x<312. or point.y<0. or point.x>size.x or point.y>size.y:
			continue
		draw_circle(point,5.,MINT)
		if zoom>.18:
			draw_circle(point,10.,INK)
			centered(point.x,point.y+5,"P",14,MINT)
	for car in game.fleet.vehicles:
		if car.moved and car!=game.fleet.active:
			var spot = project(car.at)
			draw_circle(spot,6.,GOLD)
			label(spot+Vector2(9,4),car.label(),14,GOLD)
	var count = 0
	var taken = []
	for name_id in game.tiles.doc.places:
		count += 1
		if zoom<.31 and count>16:
			break
		var pos = project(coord(name_id))
		if pos.x<310 or pos.x>size.x or pos.y<0 or pos.y>size.y:
			continue
		var rect = Rect2(pos-Vector2(57,13),Vector2(115,26))
		if taken.any(func(r):return r.intersects(rect)):
			continue
		taken.append(rect)
		draw_string_outline(FONT,pos-Vector2(41,-4),name_id,HORIZONTAL_ALIGNMENT_LEFT,-1,14,4,INK)
		label(pos-Vector2(41,-4),name_id,14)
	draw_circle(project(game.here),10.,WHITE)
	draw_circle(project(game.here),7.,Color("089baa"))
	if game.goal.is_finite():
		draw_line(project(game.here),project(game.goal),GOLD,2.)
		draw_circle(project(game.goal),9.,GOLD)
	draw_rect(Rect2(0,0,320,size.y),INK)
	label(Vector2(32,42),"KATHMANDU  /  CITY",14,MINT)
	label(Vector2(32,82),"Explore",30)
	for i in matches.size():
		button(32,162+i*37,265,32,matches[i],select.bind(matches[i]))
	button(32,size.y-119,125,39,"Fit map",fit_map)
	button(168,size.y-119,128,39,"Resume",game.menu.bind(0),true)
	label(Vector2(32,size.y-53),"P  Parking    •    Click to mark",14,QUIET)
	label(Vector2(32,size.y-25),"© OpenStreetMap contributors",13,QUIET)
	box(size.x-164,20,144,38)
	centered(size.x-92,45,"N ↑    Scroll to zoom",13)


func fit_map():
	zoom = minf((size.x-360.)/9700.,(size.y-52.)/9300.)
	center = Vector2(1820,-510)


func setting(which):
	match which:
		0: game.sky.period = (game.sky.period+1)%3
		1: game.rain = 1.-game.rain
		2: game.sky.quality = (game.sky.quality+1)%3
		3: game.sound.muted = not game.sound.muted
	game.sky.apply()


func draw_settings():
	draw_rect(Rect2(Vector2.ZERO,size),Color("05172288"))
	var x = size.x*.5-321
	var y = size.y*.5-227
	box(x,y,642,454)
	label(Vector2(x+32,y+43),"KATHMANDU  /  CITY",14,MINT)
	label(Vector2(x+32,y+89),"Paused",32)
	var states = [VIEWS[game.sky.period],"Rain" if game.rain else "Clear",QUALITY[game.sky.quality],"Muted" if game.sound.muted else "On"]
	for i in 4:
		label(Vector2(x+32,y+141+i*51),["Time","Weather","Graphics","Sound"][i],16,QUIET)
		button(x+130,y+115+i*51,155,37,states[i],setting.bind(i))
	for i in 9:
		label(Vector2(x+330,y+132+i*25),["W A S D     Move or drive","Shift          Run","Space       Brake or jump","E                Enter, exit or talk","F                Steal a slow vehicle","C                Switch camera","H / L          Horn or lights","M / X         Map or clear marker","Wheel       Camera distance"][i],15)
	button(x+32,y+353,255,43,"Continue",game.menu.bind(0),true)
	button(x+299,y+353,151,43,"City map",game.menu.bind(2))
	button(x+462,y+353,148,43,"Quit",get_tree().quit)
	label(Vector2(x+32,y+431),"© OpenStreetMap contributors    •    ODbL 1.0    /    Terrain from Copernicus DEM",13,QUIET)


func _draw():
	buttons.clear()
	if page==2:
		draw_map()
		return
	if page==1:
		draw_settings()
		return
	var w = size.x
	var h = size.y
	if game.intro>0.:
		draw_rect(Rect2(0,h-179,w,179),Color("071a2690"))
		label(Vector2(52,h-129),"N E P A L     /     2 7 °  N",15,MINT)
		label(Vector2(48,h-60),"Kathmandu City",53)
		label(Vector2(w-202,h-62),"Enter to explore   →",16)
		return
	box(23,22,248,71)
	label(Vector2(40,47),"KATHMANDU    /    "+VIEWS[game.sky.period].to_upper(),12,MINT)
	label(Vector2(40,76),nearest,19,WHITE,217)
	box(w-202,22,179,41)
	label(Vector2(w-184,48),"M   Map      Esc   Menu",14)
	var car = game.fleet.active
	var nearby = game.fleet.closest(game.here) if not car else null
	var prompt = ""
	if nearby:
		prompt = "E    "+("Recover " if nearby.fallen else "Use ")+nearby.label()
	elif not car and game.crowd.apology>0. and game.crowd.offended:
		prompt = "E    Apologise"
	elif not car:
		for person in game.crowd.walkers:
			if person.active and person.at.distance_to(game.here)<5.:
				prompt = "E    Say hello"
	var target = game.theft_target()
	if target:
		prompt = "F    Steal "+game.traffic.NAMES[target.kind]+("      /      "+prompt if prompt else "")
	elif game.crowd.remaining>0.:
		prompt = game.crowd.saying
	elif game.note_time>0.:
		prompt = game.note
	if prompt:
		var width = FONT.get_string_size(prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+44.
		box((w-width)*.5,h-83,width,45)
		centered(w*.5,h-54,prompt,16)
	if car:
		box(w-198,h-120,176,96)
		label(Vector2(w-178,h-91),car.label().to_upper(),13,MINT)
		label(Vector2(w-178,h-46),"%02d"%roundi(absf(car.speed)*3.6),35)
		label(Vector2(w-93,h-48),"km/h",15,QUIET)
	if game.goal.is_finite():
		var diff = game.goal-game.here
		var angle = atan2(diff.x,-diff.y)+game.heading+game.swivel
		var r = Vector2(w*.5,54)
		box(r.x-82,25,164,51)
		draw_colored_polygon(PackedVector2Array([r+Vector2(-54,0)+Vector2(0,-13).rotated(angle),r+Vector2(-54,0)+Vector2(8,8).rotated(angle),r+Vector2(-54,0)+Vector2(-8,8).rotated(angle)]),GOLD)
		label(r+Vector2(-31,4),"%d m"%roundi(diff.length()),16,GOLD)
		if diff.length()<6.:
			game.goal = Vector2.INF
