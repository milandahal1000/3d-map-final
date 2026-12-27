shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
global uniform float rainfall_strength;
varying flat vec3 radiance;

void vertex() {
	// Face the camera but attenuate by the actual lens axis. Retain depth
	// testing so a wall or the bodywork can hide the light.
	bool rear = INSTANCE_CUSTOM.g > .5;
	vec3 axis = MODELVIEW_MATRIX[2].xyz * (rear ? 1. : -1.);
	vec3 center = MODELVIEW_MATRIX[3].xyz;
	float facing = smoothstep(.17, .94, dot(axis, normalize(-center)));
	float distance_fade = smoothstep(.3, 1.35, length(center));
	float power = INSTANCE_CUSTOM.r * facing * distance_fade;
	float diameter = (rear ? .69 : 1.24) * (1. + .42 * rainfall_strength);
	radiance = (rear ? vec3(1.,.059,.012) : vec3(1.,.81,.49)) * power;
	// Pull the halo along the eye ray to keep its centre clear of a sloping
	// bonnet. Its projected location stays on the lens even at oblique angles.
	center -= normalize(center) * min(.2 * length(center), .1 + .16 * (1. - facing));
	MODELVIEW_MATRIX = mat4(1.);
	MODELVIEW_MATRIX[3] = vec4(center, 1.);
	VERTEX.xy *= diameter * step(.001, power);
}

void fragment() {
	vec2 p = UV * 2. - 1.;
	float r2 = dot(p,p);
	float glow = max(0., 1. - r2);
	float corona = glow * glow / (1. + 18. * r2);
	float streak = max(0.,1.-abs(p.y)*16.) * glow;
	ALBEDO = radiance * (.54 * corona + .085 * streak);
	ALPHA = 1.;
}
