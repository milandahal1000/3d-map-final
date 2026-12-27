shader_type spatial;
global uniform float rainfall_strength;
global uniform float nature_time;
instance uniform vec4 cabin = vec4(0.);
uniform float night;
varying vec3 light;
varying float gloss;
varying vec3 pane;
varying vec3 sight;
varying flat float windscreen;
varying flat vec2 sweep;

#include "res://street_probe.gdshaderinc"

void vertex() {
	// The generated glTFs use these linear vertex colours for paint, glass and lamps.
	vec3 code = round(COLOR.rgb * 255.);
	bool paint = code == vec3(5., 34., 104.) || code == vec3(124., 6., 6.);
	bool glass = code == vec3(10., 17., 25.);
	pane = VERTEX;
	sight = vec3(0.);
	windscreen = 0.;
	sweep = vec2(0.);
	if (glass && cabin.x > 0.) {
		sight = pane - (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz) * mat3(MODEL_MATRIX);
		if (NORMAL.z < -.45) {
			windscreen = 1.;
			float phase = INSTANCE_CUSTOM.r * 17. + INSTANCE_CUSTOM.b * 2.;
			float stroke = .5 - .5 * cos(nature_time * 5.6 + phase);
			float angle = .07 + smoothstep(.02, .28, rainfall_strength) * stroke * 1.61;
			sweep = vec2(-cos(angle), sin(angle));
		}
	}
	light = vec3(0.);
	if (code == vec3(255., 231., 141.)) light = vec3(3.8, 3.2, 2.) * max(night, .45 * rainfall_strength);
	if (code == vec3(229., 9., 3.)) light = vec3(1., .04, .01) * (night + 2. * INSTANCE_CUSTOM.a);
	gloss = glass ? .16 : paint ? .29 : .54;
	if (OUTPUT_IS_SRGB) COLOR.rgb = 1.055 * pow(COLOR.rgb, vec3(1. / 2.4)) - .055;
	if (paint) COLOR.rgb = INSTANCE_CUSTOM.rgb;
}

// Intersect the view through any pane with a head and shoulders inside the cab.
float profile(vec3 origin, vec3 ray, vec3 radii) {
	vec3 to_center = -origin / radii;
	vec3 axis = normalize(ray / radii);
	float nearest = max(dot(to_center, axis), 0.);
	return 1. - smoothstep(.93, 1.05, length(to_center - nearest * axis));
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
	// Dark sills and wheel wells catch less sky than the bonnet.
	ALBEDO *= .64 + .36 * smoothstep(.03, .83, pane.y);
	bool glass = gloss < .2;
	float grazing = 1. - clamp(dot(NORMAL, VIEW), 0., 1.);
	float occupant = 0.;
	float blade = 0.;
	if (glass && cabin.x > 0. && length(VERTEX) < 34.) {
		float detail = 1. - smoothstep(18., 34., length(VERTEX));
		vec3 seat = vec3(cabin.x * .51, cabin.y + cabin.z * .55, cabin.w);
		vec3 p = pane - seat;
		vec3 dir = normalize(sight);
		float skull = profile(p, dir, vec3(.094, .119, .114));
		float neck = profile(p + vec3(0., .133, -.043), dir, vec3(.065, .126, .069));
		float face = profile(p + vec3(0., .037, .055), dir, vec3(.082, .096, .079));
		float hair = profile(p - vec3(.004, .071, .009), dir, vec3(.105, .066, .12));
		vec3 torso = p + vec3(0., .339, -.063);
		float coat = profile(torso, dir, vec3(.193, .189, .14));
		float shoulders = profile(torso - vec3(0., .095, 0.), dir, vec3(.234, .074, .126));
		float body = max(max(coat, shoulders), max(neck, max(skull, max(hair, face))));
		occupant = body * detail;
		float skin = (1. - hair) * max(face, neck) * (1. - coat);
		EMISSION += vec3(.094, .057, .038) * skin * detail * (1. - .84 * night);
		// The wheel tilts toward the seat. Trace its rim in front of the coat.
		vec3 wheel = p + vec3(0., .322, .30);
		vec3 tilt = vec3(0., .7, 1.);
		float t = -dot(wheel, tilt) / max(.01, dot(dir, tilt));
		vec3 hit = wheel + dir * t;
		float rim = 1. - smoothstep(.012, .02, abs(length(hit) - .175));
		occupant = max(occupant, rim * step(0., t) * detail);
		if (windscreen > .5) {
			float dash = 1. - smoothstep(.04, .11, (pane.y - cabin.y) / cabin.z);
			occupant = max(occupant, .78 * dash * detail);
			// Two blades pivot just above the lower seal. Scale with the opening.
			vec2 arm = vec2(pane.x / cabin.x, (pane.y - cabin.y) / cabin.z);
			arm -= vec2(pane.x > 0. ? .81 : -.09, .035);
			vec2 delta = arm - sweep * clamp(dot(arm, sweep), 0., .756);
			blade = (1. - smoothstep(.006, .021, length(delta))) * detail;
		}
		ALBEDO *= 1. - .81 * occupant;
	}
	if (probe_enabled && (gloss < .4 || (pane.y < 1.2 && COLOR.r > .65))) {
		vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
		float blur = (glass ? .65 : 2.7) + smoothstep(12., 80., length(VERTEX)) * 2.;
		vec3 image = street_radiance(ray, blur, CAMERA_POSITION_WORLD);
		float film = glass ? .46 + .31 * grazing : .04 + .13 * grazing + .08 * rainfall_strength;
		ALBEDO *= glass ? .37 : 1. - film;
		EMISSION += image * film * vec3(.89, .965, 1.) * (1. - .57 * occupant);
	}
	EMISSION *= 1. - .91 * blade;
	ALBEDO = mix(ALBEDO, vec3(.048), blade);
	ROUGHNESS = gloss - .1 * rainfall_strength;
	METALLIC = .12;
}
