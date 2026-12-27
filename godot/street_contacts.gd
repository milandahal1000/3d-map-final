extends MultiMeshInstance3D

# One local batch for ambient contact and light spilling onto the road.
var count := 0
var lights = preload("res://vehicle_lights.gd").new()


func _ready():
	var city = get_parent()
	layers = city.HIDE_FROM_MIRROR
	add_child(lights)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = ShaderMaterial.new()
	material_override.shader = preload("res://street_contacts.gdshader")
	material_override.set_shader_parameter("asphalt", preload("res://map/asphalt.png"))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = PlaneMesh.new()
	multimesh.instance_count = city.traffic.LIMIT + city.crowd.LIMIT
	multimesh.visible_instance_count = 0


func vehicle(pose: Transform3D, kind: int, brakes: float, distance_sq: float):
	if distance_sq >= 3600.:
		return
	var weight = 1. - smoothstep(1600., 3600., distance_sq)
	var traffic = get_parent().traffic
	var width = traffic.HALF_WIDTH[kind]
	var half_length = traffic.HALF_LENGTH[kind]
	lights.vehicle(pose, kind, brakes, weight)
	# Fit the plane to the suspension so overpasses receive light on their own deck.
	pose.origin += pose.basis.y * .045
	pose.basis = pose.basis.scaled_local(Vector3(width + .95, 1., half_length + 4.))
	multimesh.set_instance_transform(count, pose)
	multimesh.set_instance_custom_data(count, Color(width, half_length, brakes, weight))
	count += 1


func pedestrian(feet: Vector3, distance_sq: float):
	if distance_sq >= 900.:
		return
	var weight = 1. - smoothstep(400., 900., distance_sq)
	var basis = Basis.from_scale(Vector3(.54, 1., .54))
	multimesh.set_instance_transform(count, Transform3D(basis, feet + Vector3.UP * .062))
	multimesh.set_instance_custom_data(count, Color(0., 0., 0., weight))
	count += 1


func submit():
	lights.submit()
	multimesh.visible_instance_count = count
	count = 0
