shader_type spatial;
render_mode cull_disabled;
global uniform float rainfall_strength;
varying vec3 world;

void vertex() {
	world = VERTEX;
	if (!OUTPUT_IS_SRGB) COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}

void fragment() {
	vec3 cell = floor(world * 43.);
	float grain = fract(52.982 * fract(dot(cell, vec3(.06711, .00584, .01403))));
	float near_weight = 1. - smoothstep(9., 52., length(VERTEX));
	float wet = rainfall_strength * abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.)).y);
	ALBEDO = COLOR.rgb * (1. + .23 * (grain - .5) * near_weight - .24 * wet);
	ROUGHNESS = .87 - .52 * wet;
}
