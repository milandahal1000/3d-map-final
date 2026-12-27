extends MultiMeshInstance3D

# Lens centres just outside each mesh, in metres. Vehicles face -Z.
# The bike has one lens at each end. All the others mirror the X offset.
const Fleet = preload("res://traffic.gd")
const LENSES = {
	Fleet.HATCHBACK: Vector3(.475, .62, 1.78),
	Fleet.TAXI: Vector3(.475, .62, 1.78),
	Fleet.MICROBUS: Vector3(.58, .79, 2.43),
	Fleet.SUV: Vector3(.61, .8, 2.245),
	Fleet.PICKUP: Vector3(.61, .8, 2.245),
	Fleet.BUS: Vector3(.807, .83, 4.23),
	Fleet.TEMPO: Vector3(.45, .84, 1.47),
	Fleet.SCOOTER: Vector3(0., .97, .635),
	Fleet.BIKE: Vector3(0., .881, .69),
}
const TAILS = {
	Fleet.TEMPO: Vector3(.548, .69, 1.53),
	Fleet.SCOOTER: Vector3(0., .635, .85),
	Fleet.BIKE: Vector3(0., .713, .915),
}
var count := 0
var power := 0.


func _ready():
	layers = get_parent().layers
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = ShaderMaterial.new()
	material_override.shader = preload("res://vehicle_lights.gdshader")
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = 4 * Fleet.LIMIT + 2
	multimesh.visible_instance_count = 0
	extra_cull_margin = 1.


func vehicle(pose: Transform3D, kind: int, brakes: float, weight: float):
	var lamp: Vector3 = LENSES[kind]
	if power > 0.:
		lamp.z = -lamp.z
		lenses(pose, lamp, power * weight, false)
	if power > 0. or brakes > 0.:
		var tail: Vector3 = TAILS.get(kind, LENSES[kind])
		lenses(pose, tail, (.38 * power + .84 * brakes) * weight, true)


func lenses(pose: Transform3D, offset: Vector3, strength: float, tail: bool):
	var data = Color(strength, float(tail), 0., 0.)
	var lens = Transform3D(pose.basis, pose * offset)
	multimesh.set_instance_transform(count, lens)
	multimesh.set_instance_custom_data(count, data)
	count += 1
	if offset.x != 0.:
		offset.x = -offset.x
		lens.origin = pose * offset
		multimesh.set_instance_transform(count, lens)
		multimesh.set_instance_custom_data(count, data)
		count += 1


func submit():
	multimesh.visible_instance_count = count
	count = 0
