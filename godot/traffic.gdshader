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
varying flat float cabin_seed;

#include "res://street_probe.gdshaderinc"

void vertex() {
	// The axle is parallel to local X. Only rolling parts carry a pivot.
	// The front of every vehicle points down -Z, so the angle is negative.
	if (UV.x > .1) {
		float angle = -TAU * COLOR.a;
		vec2 cs = vec2(cos(angle), sin(angle));
		mat2 spin = mat2(cs, vec2(-cs.y, cs.x));
		VERTEX.yz = UV + spin * (VERTEX.yz - UV);
		NORMAL.yz = spin * NORMAL.yz;
	}
	COLOR.a = 1.;
	// The generated glTFs use these linear vertex colours for paint, glass and lamps.
	vec3 code = round(COLOR.rgb * 255.);
	bool paint = code == vec3(5., 34., 104.) || code == vec3(124., 6., 6.);
	bool glass = code == vec3(10., 17., 25.);
	pane = VERTEX;
	sight = vec3(0.);
	windscreen = 0.;
	sweep = vec2(0.);
	cabin_seed = 0.;
	if (glass && cabin.x > 0.) {
		sight = pane - (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz) * mat3(MODEL_MATRIX);
		cabin_seed = fract(INSTANCE_CUSTOM.r * 17. + INSTANCE_CUSTOM.b * 2. + INSTANCE_CUSTOM.g * .618);
		if (NORMAL.z < -.45) {
			windscreen = 1.;
			float phase = INSTANCE_CUSTOM.r * 17. + INSTANCE_CUSTOM.b * 2.;
			float stroke = .5 - .5 * cos(nature_time * 5.6 + phase);
			float angle = .07 + smoothstep(.02, .28, rainfall_strength) * stroke * 1.61;
			sweep = vec2(-cos(angle), sin(angle));
		} else if (NORMAL.z > .45) {
			windscreen = -1.;
		}
	}
	light = vec3(0.);
	if (code == vec3(255., 231., 141.)) light = vec3(3.8, 3.2, 2.) * max(night, .45 * rainfall_strength);
	if (code == vec3(229., 9., 3.)) light = vec3(1., .04, .01) * (night + 2. * INSTANCE_CUSTOM.a);
	gloss = glass ? .16 : paint ? .29 : .54;
	if (OUTPUT_IS_SRGB) COLOR.rgb = 1.055 * pow(COLOR.rgb, vec3(1. / 2.4)) - .055;
	if (paint) COLOR.rgb = INSTANCE_CUSTOM.rgb;
	// Reuse each rider's stable paint choice for jacket dye and helmet trim.
	if (code == vec3(10., 38., 41.) || code == vec3(104., 22., 6.)) {
		COLOR.rgb = mix(COLOR.rgb, INSTANCE_CUSTOM.gbr, .72);
	} else if (code == vec3(6., 13., 28.)) {
		COLOR.rgb = INSTANCE_CUSTOM.brg * .76;
		gloss = .22;
	}
}

// Intersect the view through any pane with a head and shoulders inside the cab.
float profile(vec3 origin, vec3 ray, vec3 radii) {
	vec3 to_center = -origin / radii;
	vec3 axis = normalize(ray / radii);
	float nearest = max(dot(to_center, axis), 0.);
	return 1. - smoothstep(.93, 1.05, length(to_center - nearest * axis));
}

// A padded seat behind each front passenger, viewed from either end of
// the vehicle. Mirror the hit position so both share one intersection.
float seats(vec3 local, vec3 dir, float spacing) {
	float t = (.18 - local.z) / (abs(dir.z) < .001 ? .001 : dir.z);
	vec2 hit = local.xy + dir.xy * t;
	hit.x = abs(abs(hit.x) - spacing);
	vec2 pad = max(vec2(0.), vec2(hit.x, abs(hit.y + .054)) - vec2(.085,.047));
	float headrest = 1. - smoothstep(.031,.04,length(pad));
	float rods = step(abs(hit.x - .054), .006) * step(hit.y, -.11);
	float back = smoothstep(.163,.175,-hit.y) * (1. - smoothstep(.18,.207,hit.x + .12 * hit.y));
	return max(max(headrest, rods), back) * step(0.,t);
}

// Tiny highlights outside the sweep arcs. Droplets stay attached to the
// windscreen as the car moves and run downward at different rates.
float droplets(vec2 uv, vec2 pivot) {
	vec2 cell = uv * vec2(87.,54.);
	float speed = fract(floor(cell.x)*.617);
	cell.y += nature_time * speed * speed * 2.7;
	float seed = fract(dot(floor(cell), vec2(.37,.79)) * 17.23);
	vec2 drop = fract(cell) - vec2(.28 + .44 * seed, .5);
	float bead = 1. - smoothstep(.06,.18,length(drop));
	float clear = (1. - smoothstep(.71,.79,length(pivot))) * step(pivot.x,.045);
	return bead * step(.68,seed) * (1. - .91 * clear);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	float occupant = 0.;
	// Trace the near row of passengers through bus, microbus and tempo side
	// windows. Seat pitch and the aisle behind the driver vary by vehicle.
	EMISSION = light;
	if (gloss < .2 && cabin.z > .7 && windscreen == 0. && abs(pane.x) < 1.12) {
		bool bus = cabin.z > 1.;
		float pitch = bus ? 1. : .71;
		vec2 offset = sight.zy * (.24 / max(.01,abs(sight.x)));
		vec2 seat = pane.zy + offset;
		float row = (seat.x - (bus ? -3. : cabin.w + .36)) / pitch;
		float rows = bus ? 6. : (cabin.x > .7 ? 4. : 2.);
		if (row >= 0. && row < rows) {
			float seed = fract(sin((floor(row) + sign(pane.x) * 5. + cabin_seed) * 19.1) * 241.9);
			vec2 uv = vec2((fract(row) - .46) * pitch, seat.y - cabin.y - .32 * cabin.z - .15 * seed);
			uv.x += .06 * (seed-.5);
			float head = length(uv * vec2(9.2, 7.4));
			float nose = length((uv + vec2(.103,.024)) * vec2(34.,29.));
			float hair = length((uv - vec2(.012,.057)) * vec2(8.5,10.));
			if (seed > .66) hair = min(hair,length((uv - vec2(.113,.039))*13.));
			float neck = length((uv - vec2(.026,-.133)) * vec2(15.,9.));
			float coat = length((uv - vec2(.05, -.354)) * vec2(6.3, 4.9));
			float profile_edge = min(min(head,nose),min(hair,min(neck,coat)));
			float silhouette = (1. - smoothstep(.91, 1.05, profile_edge)) * step(.14, seed);
			occupant = silhouette;
			ALBEDO *= mix(1.34, .45, silhouette);
			EMISSION += vec3(.42, .28, .15) * (1. - silhouette) * night;
			vec3 dye = mix(vec3(.033,.083,.097),vec3(.124,.055,.034),seed);
			vec3 skin = vec3(.106,.062,.035) * smoothstep(.9,1.09,hair);
			EMISSION += mix(skin,dye,step(coat,1.)) * silhouette * (1. - .58 * night);
		}
	}
	// Dark sills and wheel wells catch less sky than the bonnet.
	ALBEDO *= .64 + .36 * smoothstep(.03, .83, pane.y);
	bool glass = gloss < .2;
	float grazing = 1. - clamp(dot(NORMAL, VIEW), 0., 1.);
	float blade = 0.;
	float bead = 0.;
	if (glass && cabin.x > 0. && length(VERTEX) < 34.) {
		float detail = 1. - smoothstep(18., 34., length(VERTEX));
		vec3 seat = vec3(cabin.x * .51, cabin.y + cabin.z * .55, cabin.w);
		vec3 p = pane - seat;
		vec3 dir = normalize(sight);
		float seatback = seats(pane - vec3(0.,seat.yz), dir, seat.x);
		float skull = profile(p, dir, vec3(.094, .119, .114));
		float neck = profile(p + vec3(0., .133, -.043), dir, vec3(.065, .126, .069));
		float face = profile(p + vec3(0., .037, .055), dir, vec3(.082, .096, .079));
		float hair = profile(p - vec3(.004, .071, .009), dir, vec3(.105, .066, .12));
		vec3 torso = p + vec3(0., .339, -.063);
		float coat = profile(torso, dir, vec3(.193, .189, .14));
		float shoulders = profile(torso - vec3(0., .095, 0.), dir, vec3(.234, .074, .126));
		float body = max(max(coat, shoulders), max(neck, max(skull, max(hair, face))));
		occupant = max(occupant, max(.82 * seatback, body) * detail);
		float skin = (1. - hair) * max(face, neck) * (1. - coat);
		float front = smoothstep(-.3,.3,dir.z);
		// Two sleeves reach from the shoulders to the steering wheel.
		vec3 sleeve_origin = p + vec3(0.,.229,.118);
		sleeve_origin.y -= .19 * sleeve_origin.z;
		float sleeve = max(profile(sleeve_origin - vec3(.173,0.,0.),dir,vec3(.06,.065,.21)),
			profile(sleeve_origin + vec3(.173,0.,0.),dir,vec3(.06,.065,.21)));
		occupant = max(occupant, sleeve * detail);
		vec3 jacket = mix(vec3(.045,.084,.123),vec3(.13,.071,.047),cabin_seed);
		vec3 inside = jacket * max(sleeve,coat);
		inside += vec3(.145,.084,.051) * skin * (.51 + .49 * front);
		inside *= 1. - seatback * (1. - front);
		// The wheel tilts toward the seat. Trace its rim in front of the coat.
		vec3 wheel = p + vec3(0., .322, .30);
		vec3 tilt = vec3(0., .7, 1.);
		float t = -dot(wheel, tilt) / max(.01, dot(dir, tilt));
		vec3 hit = wheel + dir * t;
		float radius = length(hit);
		float rim = 1. - smoothstep(.012, .02, abs(radius - .175));
		float spokes = step(abs(hit.y),.018) + step(abs(hit.x),.017) * step(hit.y,0.);
		float wheel_mask = max(rim,step(radius,.057) + spokes * step(radius,.17));
		wheel_mask = clamp(wheel_mask,0.,1.) * step(0.,t);
		float hands = profile(p + vec3(.157,.257,.327),dir,vec3(.045,.048,.055));
		hands = max(hands,profile(p + vec3(-.157,.257,.327),dir,vec3(.045,.048,.055))) * front;
		inside *= 1. - .88 * wheel_mask;
		inside = mix(inside,vec3(.143,.083,.051),hands);
		occupant = max(occupant,max(wheel_mask,hands)*detail);
		if (windscreen > .5) {
			vec2 arm = vec2(pane.x / cabin.x, (pane.y - cabin.y) / cabin.z);
			float hood = 1. - smoothstep(.19,.26,length(vec2(pane.x-seat.x,pane.y-cabin.y+.049)));
			float dash = max(hood, 1. - smoothstep(.081,.105,arm.y));
			float mirror = step(abs(pane.x),.125)*step(abs(arm.y-.83)*cabin.z,.039);
			float stem = step(abs(pane.x),.011)*step(.83,arm.y);
			float shade = .52 * smoothstep(.84,.98,arm.y);
			occupant = max(occupant,max(max(dash,shade),max(mirror,stem))*detail);
			inside *= 1. - max(dash,mirror);
			inside += vec3(.083,.112,.128) * step(abs(pane.x),.111)*step(abs(arm.y-.83)*cabin.z,.028);
			// Two blades pivot just above the lower seal. Scale with the opening.
			arm -= vec2(pane.x > 0. ? .81 : -.09, .035);
			vec2 delta = arm - sweep * clamp(dot(arm, sweep), 0., .756);
			blade = (1. - smoothstep(.006, .021, length(delta))) * detail;
			if (rainfall_strength > .05 && length(VERTEX)<10.) {
				bead = droplets(pane.xy,arm) * rainfall_strength * (1. - smoothstep(4.,10.,length(VERTEX)));
			}
		} else if (windscreen < -.5 && cabin.z < .7) {
			// Fine heating strips on the rear glass.
			float track = abs(fract(pane.y*15.) - .5);
			blade = .28 * (1. - smoothstep(.012,.065,track)) * (1. - smoothstep(4.,10.,length(VERTEX)));
		}
		EMISSION += inside * detail * (1. - .64 * night);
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
	EMISSION = (EMISSION + vec3(.24,.28,.33) * bead) * (1. - .91 * blade);
	ALBEDO = mix(ALBEDO, vec3(.048), blade);
	ROUGHNESS = gloss - .1 * rainfall_strength;
	METALLIC = .12;
}
