shader_type spatial;
render_mode unshaded, cull_disabled;

// Vertex colours in the kit are authored directly in display RGB. The top
// eight atlas tiles are patterns. The bottom two rows are sign lettering.
uniform sampler2D trim : filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 world;
varying vec3 facing;
varying vec3 local;
varying flat float tile;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	local = VERTEX;
	tile = floor(UV.x * 4.) + 4. * floor(UV.y * 4.);
}

void fragment() {
	vec3 paint = texture(trim, UV).rgb * COLOR.rgb;
	vec3 n = facing;
	float sun = max(0., dot(n, vec3(-.43, .42, -.8)));
	float roof = smoothstep(4.2, 10., world.y);
	vec3 ambient = mix(vec3(.56,.56,.67), vec3(.78,.75,.83), roof);
	vec3 shade = ambient + sun * vec3(.53,.34,.16) * (.24 + .76 * roof);
	shade *= .84 + .28 * n.y;
	// Across the curved brassware, bring out the narrow highlights.
	float rim = pow(max(0.,dot(reflect(-VIEW,NORMAL),vec3(-.44,.73,.50))),12.);
	float edge = smoothstep(.75,1.2,abs(local.x));
	float depth = smoothstep(-1.91,-.46,local.z);
	// Soft pools beneath both pendant lamps. Light falls off into the stall.
	float x = abs(local.x) - 1.35;
	float bulb = 1. / (1. + 1.75*x*x + 1.1*pow(abs(world.y-2.32), 2.) + local.z*local.z);
	float shop = smoothstep(.0, .62, world.y) * (1. - smoothstep(2.74, 3.5, world.y));
	shade += shop * (vec3(.33,.175,.062)*(.67+.33*depth) + vec3(.88,.52,.19)*bulb);
	shade *= 1. - shop*(.13*edge+.10*(1.-depth));
	shade *= mix(.55, 1., smoothstep(.0,.28,world.y));
	vec3 light = paint * shade;
	light += rim * shop * paint.r * vec3(.29,.175,.075);
	if (shop>.0 && tile==0. && COLOR.g>.55) {
		light *= .88+.29*dot(n,vec3(.4,.7,.4));
	}
	if (tile == 5.) {
		float warm = step(paint.b,paint.r*.75);
		light = mix(paint * vec3(.87,.92,1.06), paint * vec3(1.12,1.,.89),warm);
		light += vec3(.10,.09,.081)*pow(max(0.,1.-abs(dot(NORMAL,VIEW))),3.);
	} else if (tile == 6.) {
		light = paint * 1.46;
	} else if (tile >= 8.) {
		light = paint * 1.04 + vec3(.023,.014,.004);
	} else if (tile == 7.) {
		light = paint;
	}
	ALBEDO = OUTPUT_IS_SRGB ? light : pow(light,vec3(2.2));
}
