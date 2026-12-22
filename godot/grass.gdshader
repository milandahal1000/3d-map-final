shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
#include "res://wind.gdshaderinc"

void vertex() {
	vec2 turn = INSTANCE_CUSTOM.xy;
	mat2 rotation = mat2(turn, vec2(-turn.y, turn.x));
	vec2 root = rotation * (UV2 - .5) + .5;
	vec2 p = MODEL_MATRIX[3].xz + root;
	float flutter = sin(dot(p, vec2(-2.3,3.7)) - nature_time * 3.8 + COLOR.y * 1.4);
	float patch = sin(p.x * 1.73 + sin(p.y * 1.94)) * sin(.71 * p.x + p.y * .83);
	float d = distance(vec3(p.x, MODEL_MATRIX[3].y, p.y), CAMERA_POSITION_WORLD);
	float reach = COLOR.b * 24.;
	float density = 1. - smoothstep(.65 * reach, reach, d);
	float height = (.81 + .36 * INSTANCE_CUSTOM.a + .29 * patch) * density;
	VERTEX.xz = root + rotation * (VERTEX.xz - UV2);
	vec2 lean = WIND * (.18 * gust(p) + .05 * flutter) * UV.x;
	VERTEX.xz += lean * VERTEX.y * height;
	// The basis follows the first terrain triangle. Apply the fourth corner past the diagonal.
	VERTEX.y = VERTEX.y * height - .025 * (1. - density) + INSTANCE_CUSTOM.z * max(0., root.x + root.y - 1.);
	NORMAL.xz = rotation * NORMAL.xz + lean;
	float straw = smoothstep(.46, 1.1, COLOR.r + patch * .32) * (1. - rainfall_strength * .68);
	vec3 green = mix(vec3(.34,.453,.17), vec3(.28,.427,.16), rainfall_strength);
	vec3 blade = mix(green, vec3(.649,.555,.272), straw);
	COLOR.rgb = blade * (.82 + .33 * COLOR.g) * (.46 + .83 * UV.x) + vec3(.069,.058,.016) * UV.x * UV.x;
}

void fragment() {
	NORMAL *= FRONT_FACING ? 1. : -1.;
	ALBEDO = COLOR.rgb;
	ROUGHNESS = .84;
}
