shader_type spatial;
uniform vec3 timing;
uniform float clock;
instance uniform float offset;
varying float on;

void vertex() {
	float phase = mod(clock + offset, 2. * timing.z);
	float lamp = phase < timing.x ? 3. : (phase < timing.y ? 2. : 1.);
	on = float(UV.x == lamp);
}
void fragment() {
	vec3 tint = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) tint = pow(tint, vec3(2.2));
	ALBEDO = tint * (UV.x > 0. ? .14 : 1.);
	ROUGHNESS = .54;
	EMISSION = tint * tint * on * 1.85;
}
