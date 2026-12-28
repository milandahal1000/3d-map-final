extends Node3D

const CELL = 128
const Kit = preload("res://valley_kit.gd")
const Bridge = preload("res://overpass.gd")
var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://map/city.json"))
var details = JSON.parse_string(FileAccess.get_file_as_string("res://map/features.json"))
var height = FileAccess.get_file_as_bytes("res://map/height.bin").to_float32_array()
var pages := {}
var jobs := {}
var wanted := {}
var centers := Vector2i.MAX
var radius := 2
var material := ShaderMaterial.new()
var boundary := PackedVector2Array()
var landmarks := {}
var homes := []
var street := {}
var revisions := 0
var last_focus := Vector2.ZERO
var pending := []
var assets := {}
var bridge_list := []
var no_stream := false
var quality := 1


func _ready():
	material.shader = preload("res://district.gdshader")
	material.set_shader_parameter("asphalt",preload("res://map/asphalt.png"))
	material.set_shader_parameter("shade",preload("res://map/shade.png"))
	material.set_shader_parameter("brick",preload("res://map/masonry.png"))
	material.set_shader_parameter("boards",preload("res://map/shop_signs.png"))
	for p in doc.boundary:
		boundary.append(Vector2(p[0],p[1]))
	for p in doc.stations:
		homes.append(Vector3(p[0],p[1],p[2]))


func ground(at: Vector2) -> float:
	var px = clampf(at.x/16. + 512.,0.,1022.999)
	var pz = clampf(at.y/16. + 512.,0.,1022.999)
	var n = int(pz)*1024+int(px)
	return lerpf(lerpf(height[n],height[n+1],px-int(px)),
		lerpf(height[n+1024],height[n+1025],px-int(px)),pz-int(pz))+.09


func point(p: Vector2) -> Vector3:
	return Vector3(p.x,ground(p),p.y)


func stand(p: Vector2, last: float) -> float:
	for bridge in bridge_list:
		var h = bridge.level(p,last)
		if is_finite(h):
			return h
	return ground(p)


static func read_page(record, result):
	var file = FileAccess.open("res://map/kmc%d.bin"%int(record[0]), FileAccess.READ)
	file.seek(int(record[1]))
	var bytes = file.get_buffer(int(record[2])).decompress(int(record[3]), FileAccess.COMPRESSION_DEFLATE)
	var n = bytes.decode_u32(0)
	var m = bytes.decode_u32(4)
	var pos = 12
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	if n:
		arrays[Mesh.ARRAY_VERTEX] = bytes.slice(pos,pos+12*n).to_vector3_array()
		pos += 12*n
		arrays[Mesh.ARRAY_TEX_UV] = bytes.slice(pos,pos+8*n).to_vector2_array()
		pos += 8*n
		arrays[Mesh.ARRAY_TEX_UV2] = bytes.slice(pos,pos+8*n).to_vector2_array()
		pos += 8*n
	var walls = bytes.slice(pos,pos+12*m).to_vector3_array()
	pos += 12*m
	var info = JSON.parse_string(bytes.slice(pos).get_string_from_utf8())
	if record.size()>4:
		var extras = FileAccess.open("res://map/features.bin",FileAccess.READ)
		extras.seek(int(record[4]))
		var text = extras.get_buffer(int(record[5])).get_string_from_utf8()
		info.merge(JSON.parse_string(text))
	result.append([arrays,walls,info])


func load_near(p: Vector2,velocity := Vector2.ZERO,instant := false):
	last_focus = p
	var ahead = velocity.limit_length(25.)*2.1
	var center = Vector2i(((p+ahead)/CELL).floor())
	if center == centers and not instant:
		return
	centers = center
	wanted.clear()
	pending.clear()
	for z in range(-radius,radius+1):
		for x in range(-radius,radius+1):
			var tile = center+Vector2i(x,z)
			var key = "%d,%d"%[tile.x,tile.y]
			if not doc.cells.has(key):
				continue
			wanted[tile] = doc.cells[key]+details.get(key,[])
			if not pages.has(tile) and not jobs.has(tile):
				pending.append(tile)
	for tile in pages.keys():
		if not wanted.has(tile):
			for deck in pages[tile].get_children():
				if deck is Bridge:
					bridge_list.erase(deck)
			pages[tile].queue_free()
			pages.erase(tile)
			street.erase(tile)
			revisions += 1
	pending.sort_custom(func(a,b): return a.distance_squared_to(center)<b.distance_squared_to(center))
	if instant:
		for tile in wanted:
			if pages.has(tile) or (tile-center).length_squared()>2:
				continue
			var result = []
			if jobs.has(tile):
				WorkerThreadPool.wait_for_task_completion(jobs[tile][0])
				result = jobs[tile][1]
				jobs.erase(tile)
			else:
				read_page(wanted[tile],result)
			pending.erase(tile)
			install(tile,result[0])
	for name_id in doc.landmarks:
		var row = doc.landmarks[name_id]
		var at = Vector2(row[0],row[1])
		if at.distance_to(p)<(radius+1)*CELL:
			if not landmarks.has(name_id):
				var model = load("res://models/"+name_id+".glb").instantiate()
				model.position = point(at)
				add_child(model)
				landmarks[name_id] = model
				var base = StaticBody3D.new()
				var collision = CollisionShape3D.new()
				collision.shape = CylinderShape3D.new()
				collision.shape.radius = row[2]*.74
				collision.shape.height = 12
				collision.position.y = 5
				base.add_child(collision)
				model.add_child(base)
		elif landmarks.has(name_id):
			landmarks[name_id].queue_free()
			landmarks.erase(name_id)


func _process(_delta):
	if no_stream:
		return
	for tile in jobs.keys():
		var job = jobs[tile]
		if WorkerThreadPool.is_task_completed(job[0]):
			WorkerThreadPool.wait_for_task_completion(job[0])
			jobs.erase(tile)
			if wanted.has(tile):
				install(tile,job[1][0])
				break
	while jobs.size()<3 and not pending.is_empty():
		var tile = pending.pop_front()
		var result = []
		jobs[tile] = [WorkerThreadPool.add_task(read_page.bind(wanted[tile],result)),result]


func _exit_tree():
	for job in jobs.values():
		WorkerThreadPool.wait_for_task_completion(job[0])


func install(tile: Vector2i, contents):
	var holder = Node3D.new()
	pages[tile] = holder
	add_child(holder)
	var arrays = contents[0]
	if arrays[Mesh.ARRAY_VERTEX] != null:
		var geometry = MeshInstance3D.new()
		geometry.mesh = ArrayMesh.new()
		geometry.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		geometry.material_override = material
		# Keep the layered asphalt and pavement out of the shadow map.
		geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(geometry)
	var faces: PackedVector3Array = contents[1]
	if not faces.is_empty():
		var shade = MeshInstance3D.new()
		var walls = []
		walls.resize(Mesh.ARRAY_MAX)
		walls[Mesh.ARRAY_VERTEX] = faces
		shade.mesh = ArrayMesh.new()
		shade.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,walls)
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		holder.add_child(shade)
		var body = StaticBody3D.new()
		var hit = CollisionShape3D.new()
		hit.shape = ConcavePolygonShape3D.new()
		hit.shape.backface_collision = true
		hit.shape.set_faces(faces)
		body.add_child(hit)
		holder.add_child(body)
		var occlusion = OccluderInstance3D.new()
		var flat = PackedInt32Array()
		flat.resize(faces.size())
		for i in flat.size():
			flat[i] = i
		occlusion.occluder = ArrayOccluder3D.new()
		occlusion.occluder.set_arrays(faces,flat)
		holder.add_child(occlusion)
	var records = contents[2]
	street[tile] = records
	for row in records.get("spans",[]):
		var deck = Bridge.new()
		holder.add_child(deck)
		deck.create(self,row)
		bridge_list.append(deck)
	fixtures(holder,records)
	revisions += 1


func batch(holder,source,poses,mat=null):
	if poses.is_empty():
		return
	var mesh = MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.mesh = source
	mesh.instance_count = poses.size()
	for i in poses.size():
		mesh.set_instance_transform(i,poses[i])
	var node = MultiMeshInstance3D.new()
	node.multimesh = mesh
	node.material_override = mat
	node.visibility_range_end = [100.,175.,280.][quality]
	holder.add_child(node)


func fixtures(holder,records):
	var rows = records.get("lamps",[])
	var poles = []
	var lights = []
	var cables = []
	var trees = []
	for row in rows:
		var at = point(Vector2(row[0],row[1]))
		var basis = Basis(Vector3.UP,row[2])
		var pose = Transform3D(basis,at)
		var hash_id = absi(int(at.x*17.+at.z*3.))
		if hash_id%3==0:
			poles.append(pose)
		else:
			lights.append(pose.rotated_local(Vector3.UP,PI if row[3]<0. else 0.))
		if hash_id%3==1:
			trees.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*(.78+hash_id%6*.08)),pose*Vector3(0,0,4.)))
	for line in records.get("wire",[]):
		var a = point(Vector2(line[0],line[1]))+Vector3.UP*6.06
		var b = point(Vector2(line[2],line[3]))+Vector3.UP*6.06
		var center = a.lerp(b,.5)-Vector3.UP*minf(1.02,a.distance_to(b)*.021)
		for end in [a,b]:
			var basis = Basis(Quaternion(Vector3.BACK,(end-center).normalized()))
			for y in [0.,-.23]:
				var shape = basis.scaled_local(Vector3(.029,.029,end.distance_to(center)))
				cables.append(Transform3D(shape,end.lerp(center,.5)+Vector3.UP*y))
	for row in records.get("trees",[]):
		var at = point(Vector2(row[0],row[1]))
		trees.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*row[2]),at))
	if not assets:
		var metal = StandardMaterial3D.new()
		metal.albedo_color = Color("292734")
		var wire = BoxMesh.new()
		wire.material = metal
		var crown = QuadMesh.new()
		crown.size = Vector2(6.4,8)
		crown.center_offset = Vector3(0,3.9,0)
		var leaves = ShaderMaterial.new()
		leaves.shader = preload("res://tree.gdshader")
		leaves.set_shader_parameter("atlas",preload("res://map/foliage.png"))
		crown.material = leaves
		assets = {"wire":wire,"tree":crown}
	batch(holder,Kit.mesh("PowerPole"),poles)
	batch(holder,Kit.mesh("RoadLamp"),lights)
	batch(holder,assets.wire,cables)
	batch(holder,assets.tree,trees)

	if quality>0 or not records.get("shops",[]).is_empty():
		var styles = ["Chiya","Kirana","Dhaka","Indigo","Masala","Jade"]
		var groups = [[],[],[],[],[],[]]
		for row in records.get("shops",[]):
			var at = point(Vector2(row[0],row[1]))
			var pose = Transform3D(Basis(Vector3.UP,row[2]),at)
			var k = int(row[3])
			if quality>0:
				groups[k].append(pose.scaled_local(Vector3(.99,.91,.77)))
			groups[k+3].append(pose.scaled_local(Vector3(1.21,.95,.67)))
		for i in groups.size():
			if not groups[i].is_empty():
				batch(holder,Kit.mesh(styles[i]),groups[i])
				var item = holder.get_child(-1)
				item.visibility_range_end = [32.,54.,83.][quality]
				item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
