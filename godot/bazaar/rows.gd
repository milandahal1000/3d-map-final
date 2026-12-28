extends Node3D

# Ground-floor sockets use +Z towards the pavement. Upper floors and roofs
# share the same five-metre frontage, scaled once at the building root.
const KIT = preload("res://bazaar/kit.glb")
const SHOPS = ["chai","cloth","fruit","sweets","metal","spice"]
const UPPER = ["bahal","ochre","jade","rose","timber","lime"]
const ROOFS = ["terrace","gable","hip","tank"]
const TINTS = ["e89c72","e9b96b","75a58a","d57e63","c38361","d0c2a7"]
const BOARDS = [[0,9,13],[1,11],[2,2],[3,15],[4,10],[5,5]]
const LENGTH = 100.
const BAY_COUNT = 20
const RECESS = [0.,.41,-.22,.22,-.34,.09,.44,.05,-.35,.91,.74,-.12,.45,.34,-.18,.23,-.18,.41,1.3,1.62]
const HEIGHTS = [3,4,3,2,4,3,5,3,2,3,3,4,3,4,2,3,4,3,2,3]
const WIDTHS = [5.35,4.48,5.72,4.76,4.62,5.4,4.37,5.57,5.1,4.63]
var meshes := {}
var batches := {}
var trim := ShaderMaterial.new()
var brick := BoxMesh.new()
var plaster := BoxMesh.new()
var bays := []
var lamps := []
var rng := RandomNumberGenerator.new()


static func center(s):
	return 1.32*sin(s*.089)-.61*sin(s*.173)


func stone_material(paving):
	var material = StandardMaterial3D.new()
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_triplanar_sharpness = 4.
	material.uv1_scale = Vector3(.382,.4,.58) if paving else Vector3(.46,.52,.46)
	material.albedo_texture = preload("res://bazaar/materials/stone_pavers_diff_1k.jpg") if paving else preload("res://bazaar/materials/red_brick_03_diff_1k.jpg")
	# The Compatibility normal pass on the flat road produced horizontal
	# white streaks on Iris Xe. Retain wall normals and the ground roughness.
	material.normal_enabled = not paving or RenderingServer.get_current_rendering_method()!="gl_compatibility"
	material.normal_texture = preload("res://bazaar/materials/stone_pavers_nor_gl_1k.jpg") if paving else preload("res://bazaar/materials/red_brick_03_nor_gl_1k.jpg")
	material.normal_scale = .62
	material.roughness_texture = preload("res://bazaar/materials/stone_pavers_rough_1k.jpg") if paving else preload("res://bazaar/materials/red_brick_03_rough_1k.jpg")
	material.roughness = .97
	material.metallic_specular = .17
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	return material


func register_parts():
	var library = KIT.instantiate()
	trim.shader = preload("res://bazaar/trim.gdshader")
	trim.set_shader_parameter("trim",preload("res://bazaar/materials/trim.png"))
	for part in library.get_children():
		meshes[String(part.name)] = part.mesh
	library.free()
	brick.material = stone_material(false)
	plaster.material = StandardMaterial3D.new()
	plaster.material.vertex_color_use_as_albedo = true
	plaster.material.vertex_color_is_srgb = true
	plaster.material.roughness = .93
	meshes.brick = brick
	meshes.plaster = plaster


func put(key,frame,at:=Vector3.ZERO,scale_by:=Vector3.ONE,color:=Color.WHITE):
	var xf = frame.translated_local(at).scaled_local(scale_by)
	if not batches.has(key):
		batches[key] = []
	batches[key].append([xf,color])


func finish():
	for key in batches:
		var rows = batches[key]
		var draw = MultiMeshInstance3D.new()
		draw.name = key
		var group = MultiMesh.new()
		group.transform_format = MultiMesh.TRANSFORM_3D
		group.use_colors = true
		group.mesh = meshes[key]
		group.instance_count = rows.size()
		for i in rows.size():
			group.set_instance_transform(i,rows[i][0])
			group.set_instance_color(i,rows[i][1])
		draw.multimesh = group
		if key not in ["brick","plaster"]:
			draw.material_override = trim
			draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(draw)


func shopfront(frame,k,i):
	put("shop_"+SHOPS[k],frame)
	var sign_id = BOARDS[k][i%BOARDS[k].size()]
	put("sign_"+str(sign_id),frame,Vector3(0,3.136,.292))
	if i%3==1 or i%7==0:
		put("sign_"+str(16+k),frame,Vector3(2.105,3.157,.244))
	if i%5 in [0,3] and i%7!=0:
		put("awning_green" if i%2==0 else "awning_red",frame,Vector3(0,2.398,.161))
	if k in [0,3,5] and i%5 not in [0,3]:
		put("toran",frame,Vector3(0,2.75,.273))
	if i%3==0:
		put("notices",frame,Vector3(2.26,1.04,.273),Vector3(.74,1.,1.))
	if i%3!=2:
		put("planter",frame,Vector3(-1.977,.18,.621),Vector3.ONE*.88)
	lamps.append(frame*Vector3(0,1.79,.681))


func storey(frame,k,i):
	var masonry = k in [0,4] or i%7==0
	var tint = Color("ffc9a4") if masonry else Color(TINTS[k])
	put("brick" if masonry else "plaster",frame,Vector3(0,1.5,-2.51),Vector3(5.,3.,5.),tint)
	put("upper_"+UPPER[k],frame)
	var spacing = [-1.491,0.,1.491] if k in [0,3,4] else [-1.222,1.222]
	for x in spacing:
		var win = 2 if k in [0,4] else (3 if k==1 else 0)
		if rng.randf()<.29:
			win = 1
		put("window_"+str(win),frame,Vector3(x,1.454,.118 if k==4 else .013),Vector3(.89 if k==0 else 1.,1.,1.))
	if i%3==0 or k in [2,4]:
		put("balcony_wood" if k in [0,4] else "balcony_iron",frame,Vector3(0,.176,.09))
		if i%2==0:
			put("planter",frame,Vector3(-1.635,.265,.726),Vector3.ONE*1.167)


func stack(frame,k,n,i):
	shopfront(frame,k,i)
	var style = (3*k+i/2+1)%6
	for floor_index in range(n-1):
		var step = frame.translated_local(Vector3(0,3.5+floor_index*3.,0))
		var variant = (style+1)%6 if floor_index==n-2 and n>3 else style
		storey(step,variant,i+floor_index)
	var roof = (i+k*2)%4
	put("roof_"+ROOFS[roof],frame,Vector3(0,3.5+(n-1)*3.,0))
	# Occlude the solid core, leaving the recessed shop display fully visible.
	var occluder = OccluderInstance3D.new()
	occluder.occluder = BoxOccluder3D.new()
	occluder.occluder.size = Vector3(4.92,3.*n,3.04)
	occluder.transform = frame.translated_local(Vector3(0,n*1.5,-3.388))
	add_child(occluder)


func span(key,a,b):
	var axis = b-a
	var forward = axis.cross(Vector3.UP).normalized()
	var basis = Basis(axis,Vector3.UP,forward)
	put(key,Transform3D(basis,a))


func build_row(side):
	var last = 0.
	var previous_pole
	var width_sum = 0.
	for w in WIDTHS:
		width_sum += w
	for i in BAY_COUNT:
		var index = i if side<0 else (i+7)%BAY_COUNT
		var width = WIDTHS[index%10]*50./width_sum
		var d = last+width*.5
		var inset = 4.04+RECESS[index]+maxf(0.,d-86.)*.138
		var x = center(d)+side*inset
		var yaw = -side*PI*.5
		var f = Transform3D(Basis(Vector3.UP,yaw),Vector3(x,0,-d)).scaled_local(Vector3(width/5.,1.,1.))
		var k = [1,0,5,4,3,2,0,4,1,2,3,5][index%12]
		stack(f,k,HEIGHTS[index],index)
		if index%2==0:
			span("bundle", f*Vector3(-2.48,4.08,.36), f*Vector3(2.48,4.02,.36))
		var bay = [last,last+width,x,side]
		bays.append(bay)
		if i%3==0 or i==19:
			var pole = Vector3(x-side*1.026,0,-last-.33)
			put("pole",Transform3D(Basis(Vector3.UP,yaw),pole))
			if previous_pole:
				for height in [5.815,7.184]:
					span("bundle",previous_pole+Vector3.UP*height,pole+Vector3.UP*height)
			previous_pole = pole
		last += width
	assert(absf(last-LENGTH)<.001)


func wall_at(side,s):
	for bay in bays:
		if bay[3]==side and s>=bay[0] and s<=bay[1]:
			return bay[2]
	return center(s)+side*4.4


func rigging():
	for d in [6.,16.,24.,34.,49.,68.,83.,93.]:
		var y = 5.14+sin(d*1.26)*.57
		var a = Vector3(wall_at(-1,d),y,-d)
		var b = Vector3(wall_at(1,d+1.),y+.35,-d-1.)
		span("flags",a,b)
		span("festoon",a-Vector3.UP*.54,b-Vector3.UP*.54)
		if d<90.:
			span("bundle",a+Vector3.UP*1.19,b+Vector3.UP*1.27)
	for d in [22.,40.,62.,78.]:
		span("bundle",Vector3(wall_at(1,d),5.367,-d),Vector3(wall_at(-1,d-3.),5.12,-d+3.))


func build():
	rng.seed = 2071
	register_parts()
	build_row(-1)
	build_row(1)
	rigging()
	var terminus = Vector3(center(99.),0,-106.)
	put("chaitya",Transform3D(Basis.IDENTITY,terminus))
	for side in [-1,1]:
		for d in [88.,94.,98.]:
			span("flags",Vector3(wall_at(side,d),5.48,-d),terminus+Vector3.UP*8.265)
	# Background returns close the long views beyond the two camera stops.
	for i in range(-3,4):
		for end in [-1,1]:
			var f = Transform3D(Basis(Vector3.UP,0 if end<0 else PI),Vector3(i*5.,0,-114. if end<0 else 10.))
			stack(f,(i+4)%6,2+(i+3)%3,i+4)
	finish()
