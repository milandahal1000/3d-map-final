shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
global uniform float rainfall_strength;
uniform float night;
uniform sampler2D asphalt : filter_linear_mipmap, repeat_enable;
varying flat vec4 footprint;
varying vec2 local;
varying vec2 road;

void vertex() {
	footprint = INSTANCE_CUSTOM;
	local = VERTEX.xz;
	road = (MODEL_MATRIX * vec4(VERTEX, 1.)).xz;
}

void fragment() {
	float w = footprint.x;
	float l = footprint.y;
	vec3 dark = vec3(.032, .027, .036);
	vec3 light = vec3(0.);
	float shadow;
	float spill = 0.;
	if (w == 0.) {
		shadow = .66 * (1. - smoothstep(.02, .96, length(local)));
	} else {
		vec2 p = local * (footprint.xy + vec2(.95, 4.));
		vec2 rim = abs(p) - vec2(.68 * w, .74 * l);
		float edge = length(max(rim, vec2(0.)));
		shadow = .67 * (1. - smoothstep(.0, .31 + .68*w, edge));
		float lamp_x = w < .5 ? 0. : .71*w;
		float across = abs(p.x) - lamp_x;
		float ahead = abs(p.y) - l;
		float rain = rainfall_strength;
		float lamps = max(night, .45 * rain);
		float power = p.y < 0. ? lamps : .36*lamps + .76*footprint.z;
		if (power > .0 && ahead > -.2) {
			// A broken reflection along the grain of wet asphalt, wider on dry roads.
			vec4 grain = textureLod(asphalt, road * .125, 1.);
			float jitter = (grain.b - .5) * rain;
			float reach = max(0., ahead) / (p.y < 0. ? 3.8 : 2.1);
			float spread = .48 + .37*reach - .19*rain;
			float band = 1. - smoothstep(.0, spread, abs(across + .42*jitter));
			float falloff = smoothstep(-.2, .36, ahead) * (1. - smoothstep(.0, 1., reach));
			spill = power * band * falloff * (.26 + rain * (.19 + .56*grain.a + jitter));
			light = p.y < 0. ? vec3(1., .84, .57) : vec3(1., .069, .016);
		}
	}
	float opacity = mix(shadow, 1., spill);
	ALBEDO = mix(dark, light, spill / max(.001, opacity));
	ALPHA = opacity * footprint.a;
}
