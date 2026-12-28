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
	// UV2.y tags only the patterned panels. Fade to the base dye when a
	// stitch becomes smaller than a pixel, including at grazing angles.
	vec2 thread = vec2(u, p.y);
	float footprint = length(fwidth(thread));
	float detail = near * (1. - smoothstep(.45, 2.2, footprint));
	if (UV2.y > .5 && detail > 0.) {
		vec3 dye = ALBEDO;
		vec3 yarn = vec3(.94, .79, .56);
		if (UV2.y < 1.5) {
			vec2 check = abs(fract(thread / 8.) - .5) * 8.;
			vec2 warp = 1. - smoothstep(vec2(.8), vec2(1.35), check);
			dye *= (1. - .30 * warp.x) * (1. - .30 * warp.y);
			dye = mix(dye, yarn, .41 * (1. - smoothstep(.08, .47, min(check.x, check.y))));
		} else if (UV2.y < 2.5) {
			thread.x += floor(p.y / 9.) * 3.5;
			vec2 cell = abs(fract(thread / vec2(7., 9.)) - .5);
			float diamond = cell.x + cell.y;
			dye = mix(dye, yarn, .57 * (1. - smoothstep(.024, .097, abs(diamond - .26))));
			dye *= .71 + .29 * smoothstep(.05, .14, diamond);
		} else {
			float rib = abs(fract(p.y / 5.) - .5);
			dye = mix(dye, yarn, .36 * (1. - smoothstep(.04, .16, rib)));
		}
		ALBEDO = mix(ALBEDO, dye, detail);
	}
	float damp = rainfall_strength * (.6 + .4 * max(0., dot(NORMAL, mat3(VIEW_MATRIX)[1])));
	ALBEDO *= 1. - .17 * damp;
	ROUGHNESS = .85 - .27 * damp;
	SPECULAR = .22;
	RIM = .045;
	RIM_TINT = .62;
}
