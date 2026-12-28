extends Node3D

# Keep one spotlight slot free for the rider on the Compatibility renderer.
# Lamp glass stays lit out to the model's normal visibility range.
const LIMITS = [0, 4, 6, 7]
const BULB = Vector3(1.52, 4.99, 0.)
const TUBE = Vector3(.52, 2.08, .83)
var fixtures := ShaderMaterial.new()
var halos := ShaderMaterial.new()
var blocks := {}
var spots: Array[SpotLight3D] = []
var reflections := PackedVector4Array()
@onready var ground = get_parent().get_parent().ground
var limit := 0
var last := Vector3.INF
var power := 0.


func _ready():
	fixtures.shader = preload("res://fixture.gdshader")
	halos.shader = preload("res://lamp_halo.gdshader")
	reflections.resize(LIMITS.back())
	for i in LIMITS.back():
		var spot = SpotLight3D.new()
		spot.rotation.x = -PI * .5
		spot.shadow_enabled = false
		spot.hide()
		add_child(spot)
		spots.append(spot)
	set_process(false)


func electricity(amount: float):
	if power == amount:
		return
	power = amount
	fixtures.set_shader_parameter("electricity", power)
	halos.set_shader_parameter("electricity", power)
	last = Vector3.INF
	ground.set_shader_parameter("lamp_count", 0)
	set_process(power > 0. and limit > 0)
	for spot in spots:
		spot.hide()
	for block in blocks.values():
		if block.halo:
			block.halo.visible = power > 0.


func register_block(key, parent, items, detail):
	if limit != LIMITS[detail]:
		limit = LIMITS[detail]
		ground.set_shader_parameter("lamp_count", 0)
		set_process(power > 0. and limit > 0)
		for i in range(limit, spots.size()):
			spots[i].hide()
	var sources := PackedVector4Array()
	for id in get_parent().STORES:
		for pose in items.get(id, []):
			var p = pose * TUBE
			sources.append(Vector4(p.x, p.y, p.z, 1.))
	var halo: MultiMeshInstance3D
	var arms = items.get("RoadLamp", [])
	if arms.size() > 0:
		halo = MultiMeshInstance3D.new()
		halo.material_override = halos
		halo.layers = get_parent().get_parent().HIDE_FROM_MIRROR
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.visibility_range_end = get_parent().POLE_RANGE[detail]
		halo.visible = power > 0.
		var mm = MultiMesh.new()
		mm.mesh = QuadMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = arms.size()
		for i in arms.size():
			var p = arms[i] * BULB
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
			sources.append(Vector4(p.x, p.y, p.z, 0.))
		halo.multimesh = mm
		parent.add_child(halo)
	blocks[key] = {"sources": sources, "halo": halo}
	last = Vector3.INF


func retire(key):
	blocks.erase(key)
	last = Vector3.INF


func _process(_delta):
	var camera = get_viewport().get_camera_3d()
	if not camera:
		return
	var here = camera.global_position
	if here.distance_squared_to(last) < .04:
		return
	last = here
	var nearest: Array[Vector4] = []
	var distances: Array[float] = []
	# Keep the first excluded light's distance for fading. A tube has a
	# shorter throw than a road lamp, so it gives up its slot sooner.
	for block in blocks.values():
		for source in block.sources:
			var p = Vector3(source.x, source.y, source.z)
			var distance = here.distance_squared_to(p) / (576. if source.w > .5 else 2304.)
			if distance >= 1.:
				continue
			var index = distances.bsearch(distance)
			if index <= limit:
				distances.insert(index, distance)
				nearest.insert(index, source)
				if nearest.size() > limit + 1:
					distances.pop_back()
					nearest.pop_back()
	var edge = distances[limit] if distances.size() > limit else 1.
	var count = mini(nearest.size(), limit)
	for i in range(count, limit):
		spots[i].hide()
	for i in count:
		var spot = spots[i]
		var source = nearest[i]
		var shop = source.w > .5
		spot.position = Vector3(source.x, source.y, source.z)
		spot.spot_range = 3.8 if shop else 11.
		spot.spot_angle = 69. if shop else 63.
		spot.spot_angle_attenuation = 1.3
		spot.light_color = Color("ffe5b9") if shop else Color("ffbb70")
		var fade = 1. - smoothstep(edge * .54, edge, distances[i])
		spot.light_energy = power * fade * (1.35 if shop else 7.6)
		spot.visible = spot.light_energy > .001
		reflections[i] = Vector4(source.x, source.y, source.z, fade * (.34 if shop else 1.))
	if count:
		ground.set_shader_parameter("lamp_positions", reflections)
	ground.set_shader_parameter("lamp_count", count)
