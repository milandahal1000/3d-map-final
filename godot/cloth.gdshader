shader_type spatial;
render_mode cull_disabled;
global uniform float rainfall_strength;


void fragment() {
	// The garment pattern follows the unposed body in centimetres, so
	// elbow and knee creases remain in place when the rider turns.
	vec3 p = vec3(UV, UV2.x);
	float u = p.x + p.z * .41;
	float d = length(VERTEX);
	float seam = smoothstep(.0, .5, abs(abs(p.x) - (p.y < 90. ? 15. : 17.)));
	float elbow = abs(p.x) > 18. ? 1. : 0.;
	float bunch = min(min(abs(p.y - 49.), abs(p.y - 14.)),
		abs(p.y - mix(96., 105., elbow)));
	float arc = p.y + .8 * sin(u * .38) + .22 * p.z;
	float fold = sin(arc * 2.1) * .5 + sin(arc * .85) * .5;
	float wear = 1. - smoothstep(0., 11., bunch);
	float shading = 1. + fold * (.018 + .135 * wear) - .12 * (1. - seam);
	shading *= 1. - .24 * smoothstep(7., 14., p.z) * (1. - smoothstep(0., 9., abs(p.y - 121.)));
	float weave = sin(4.1 * u + 3. * p.y) * sin(4.1 * u - 3. * p.y);
	shading += .042 * weave * (1. - smoothstep(1., 4., d));
	float near = 1. - smoothstep(5., 16., d);
	ALBEDO = COLOR.rgb * mix(1., shading, near);
	float damp = rainfall_strength * (.6 + .4 * max(0., dot(NORMAL, mat3(VIEW_MATRIX)[1])));
	ALBEDO *= 1. - .17 * damp;
	ROUGHNESS = .85 - .27 * damp;
	SPECULAR = .22;
	RIM = .045;
	RIM_TINT = .62;
}
