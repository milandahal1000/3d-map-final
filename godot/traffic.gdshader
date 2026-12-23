shader_type spatial;
global uniform float rainfall_strength;
uniform float night;
varying vec3 light;
varying float gloss;

void vertex() {
	// The generated glTFs use these linear vertex colours for paint, glass and lamps.
	vec3 code = round(COLOR.rgb * 255.);
	bool paint = code == vec3(5., 34., 104.) || code == vec3(124., 6., 6.);
	bool glass = code == vec3(10., 17., 25.);
	light = vec3(0.);
	if (code == vec3(255., 231., 141.)) light = vec3(3.8, 3.2, 2.) * max(night, .45 * rainfall_strength);
	if (code == vec3(229., 9., 3.)) light = vec3(1., .04, .01) * (night + 2. * INSTANCE_CUSTOM.a);
	gloss = glass ? .16 : paint ? .29 : .54;
	if (OUTPUT_IS_SRGB) COLOR.rgb = 1.055 * pow(COLOR.rgb, vec3(1. / 2.4)) - .055;
	if (paint) COLOR.rgb = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = light;
	ROUGHNESS = gloss - .1 * rainfall_strength;
	METALLIC = .12;
}
