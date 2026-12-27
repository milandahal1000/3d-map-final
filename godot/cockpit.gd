extends Node3D

const Kit = preload("res://valley_kit.gd")
var needle: MeshInstance3D


func _ready():
	var clocks = Kit.place(self, "Cockpit")
	needle = Kit.place(self, "Needle", Vector3(0,0,.014))
	for mesh in [clocks, needle]:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.layers = 2
	for i in 7:
		var number = Label3D.new()
		var angle = lerpf(-2.28, 2.28, i / 6.)
		number.text = str(i * 10)
		number.position = Vector3(sin(angle)*.034, cos(angle)*.034, .011)
		number.pixel_size = .00032
		number.font_size = 27
		number.outline_size = 0
		number.layers = 2
		add_child(number)


func ride(camera, bike, lean):
	# Place the instruments inside the lower edge of the vertical field of view.
	var drop = .615 * tan(deg_to_rad(camera.fov * .5))
	position = Vector3(.027 * bike.steer, -drop + .051 + .037 * bike.lift + bike.spring, -.615)
	rotation = Vector3(-.13, bike.steer * .1, lean * .48)
	needle.rotation.z = lerpf(2.28, -2.28, clampf(absf(bike.speed) * 3.6 / 60., 0., 1.))
