shader_type spatial;
global uniform float rainfall_strength;
uniform float night;
varying vec3 light;
varying float gloss;
varying vec3 pane;

void vertex() {
	// The generated glTFs use these linear vertex colours for paint, glass and lamps.
	vec3 code = round(COLOR.rgb * 255.);
	bool paint = code == vec3(5., 34., 104.) || code == vec3(124., 6., 6.);
	bool glass = code == vec3(10., 17., 25.);
	pane = glass ? VERTEX : vec3(0.);
	light = vec3(0.);
	if (code == vec3(255., 231., 141.)) light = vec3(3.8, 3.2, 2.) * max(night, .45 * rainfall_strength);
	if (code == vec3(229., 9., 3.)) light = vec3(1., .04, .01) * (night + 2. * INSTANCE_CUSTOM.a);
	gloss = glass ? .16 : paint ? .29 : .54;
	if (OUTPUT_IS_SRGB) COLOR.rgb = 1.055 * pow(COLOR.rgb, vec3(1. / 2.4)) - .055;
	if (paint) COLOR.rgb = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	// Tall side panes of the city bus. Keep the profiles in vehicle space
	// so seats track each window without a draw call for every passenger.
	EMISSION = light;
	if (gloss < .2 && abs(pane.x) > 1.08 && abs(pane.x) < 1.12 && pane.y > 1.45 && abs(pane.z) < 3.) {
		float row = floor(pane.z) + sign(pane.x) * 5.;
		float seed = fract(sin(row * 19.1) * 241.9);
		vec2 uv = vec2(fract(pane.z) - .46, pane.y - 1.81 - .19 * seed);
		float head = length(uv * vec2(7.4, 5.7));
		float coat = length((uv - vec2(.05, -.37)) * vec2(3.7, 3.2));
		float silhouette = (1. - smoothstep(.88, 1.05, min(head, coat))) * step(.14, seed);
		ALBEDO *= mix(1.34, .45, silhouette);
		EMISSION = light + vec3(.42, .28, .15) * (1. - silhouette) * night;
	}
	ROUGHNESS = gloss - .1 * rainfall_strength;
	METALLIC = .12;
}
