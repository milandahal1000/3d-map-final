shader_type spatial;
render_mode cull_disabled;
#include "res://street_probe.gdshaderinc"

void fragment() {
	// The visor uses the same opaque pass as the shell. Alpha marks the shield.
	bool shield = COLOR.a < .75;
	float edge = 1. - clamp(dot(NORMAL, VIEW), 0., 1.);
	float gloss = (shield ? .52 : .12) + .36 * edge * edge;
	ALBEDO = COLOR.rgb;
	if (probe_enabled) {
		vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
		EMISSION = street_radiance(ray, shield ? .4 : 1.5, CAMERA_POSITION_WORLD) * gloss;
		ALBEDO *= 1. - gloss;
	}
	ROUGHNESS = shield ? .12 : .24;
	METALLIC = .18;
}
