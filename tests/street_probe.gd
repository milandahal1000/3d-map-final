extends SceneTree

# Exercise actual samplerCube reads. A correctly sized texture can still contain
# empty or unrelated layers after a renderer readback or an incorrect import.
const AXES = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]


func _initialize():
	run.call_deferred()


func run():
	if DisplayServer.get_name() == "headless":
		push_error("Street reflection sampling needs a graphical display")
		quit(1)
		return
	var file = "res://map/street_probe.png"
	var probe = load(file)
	if not probe is CompressedCubemap or probe.get_width() != 256 or not probe.has_mipmaps():
		push_error("Expected six mipmapped 256 px faces")
		quit(1)
		return
	var sheet = Image.load_from_file(ProjectSettings.globalize_path(file))
	var target = ColorRect.new()
	var mat = ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
		shader_type canvas_item;
		uniform samplerCube probe : source_color, filter_linear_mipmap;
		uniform vec3 direction;
		void fragment() {
			vec4 hit = textureLod(probe, direction, 0.);
			COLOR = vec4(mix(vec3(1., 0., 1.), hit.rgb, hit.a), 1.);
		}"""
	mat.set_shader_parameter("probe", probe)
	target.material = mat
	root.add_child(target)
	target.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var failures = 0
	for i in AXES.size():
		var axis = AXES[i]
		var up = Vector3.UP if axis.y == 0. else Vector3.FORWARD * axis.y
		for pixel in [Vector2i(69, 53), Vector2i(148, 162), Vector2i(207, 115)]:
			var uv = (Vector2(pixel) + Vector2(.5, .5)) / 128. - Vector2.ONE
			mat.set_shader_parameter("direction", axis + up.cross(axis) * uv.x - up * uv.y)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var frame = root.get_texture().get_image()
			var actual = frame.get_pixelv(frame.get_size() / 2)
			var src = sheet.get_pixel(pixel.x + 256*i, pixel.y)
			var expected = Color.MAGENTA.lerp(src, src.a)
			if absf(actual.r-expected.r) + absf(actual.g-expected.g) + absf(actual.b-expected.b) > .1:
				push_error("Face %d at %s expected %s but sampled %s" % [i, pixel, expected, actual])
				failures += 1
	print("Street reflection sampling failures = ", failures)
	quit(failures)
