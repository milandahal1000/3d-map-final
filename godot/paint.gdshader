shader_type spatial;
render_mode cull_disabled;
global uniform float rainfall_strength;
varying vec2 road;

void vertex() {
	road = VERTEX.xz;
	NORMAL = vec3(0., 1., 0.);
}

void fragment() {
	// Let a few grains of asphalt show through the paint near the camera.
	vec2 cell = floor(road * 43.);
	float wear = fract(52.982 * fract(dot(cell, vec2(.06711056, .00583715))));
	float fade = 1. - smoothstep(8., 40., length(VERTEX));
	if (wear < .055 * fade) discard;
	NORMAL = mat3(VIEW_MATRIX)[1];
	ALBEDO = vec3(.84, .82, .73) * (1. - .32 * wear * fade - .13 * rainfall_strength);
	ROUGHNESS = .83 - .34 * rainfall_strength;
}
