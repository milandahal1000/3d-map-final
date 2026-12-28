shader_type sky;

// Linear opacity and premultiplied direct light from the east, zenith and west.
uniform sampler2D cloud_layer : filter_linear, repeat_enable;
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec3 ground_haze : source_color;
uniform vec3 ground : source_color;
uniform vec3 sun_direction;
uniform float day;
uniform float dusk;
uniform float rain;

float ridge(float x) {
	float i=floor(x);
	float v=fract(x);
	return mix(fract(sin(i*417.14)*114.12),fract(sin((i+1.)*417.14)*114.12),v*v*(3.-2.*v));
}
void sky() {
    float elevation = clamp(EYEDIR.y, -1., 1.);
    if (elevation < 0.) {
        COLOR = mix(ground_haze, ground, pow(-elevation, .39));
    } else {
        float polar = acos(elevation) * (2. / PI);
        vec3 air = mix(horizon, zenith, 1. - pow(polar, mix(2.44, 4.76, day)));
        float azimuth = atan(EYEDIR.x, -EYEDIR.z + 1e-7) / TAU;
        vec4 cloud = textureLod(cloud_layer, vec2(azimuth, clamp(polar, .001, .999)), 0.);
        float direct = mix(cloud.a, cloud.g, smoothstep(-.24, .24, sun_direction.x));
        direct = mix(direct, cloud.b, smoothstep(.1, .84, sun_direction.y));
        float toward_sun = max(0., dot(EYEDIR, sun_direction));
        float halo = pow(toward_sun, 22.);
        if (LIGHT0_ENABLED) {
            float disc = smoothstep(.999976, .999993, toward_sun);
            float glow = pow(toward_sun, 610.) * .24 + .055 * halo;
            air += LIGHT0_COLOR * LIGHT0_ENERGY * (disc + glow);
        }
        vec3 shade = mix(vec3(.035, .051, .107), vec3(.585, .644, .732), day);
        shade = mix(shade, vec3(.46, .345, .40), dusk * .62);
        vec3 silver = mix(vec3(.47, .42, .33), vec3(.84, .363, .135), dusk);
        vec3 lit = shade * cloud.r + silver * direct * day * (1. + 1.42 * halo);
        float edge = smoothstep(.065, .28, elevation);
        vec3 fair = air * (1. - cloud.r) + lit;
        vec3 overcast = mix(air, shade * .78, .44 + .56 * cloud.r) + .11 * direct * day;
        COLOR = mix(air, mix(fair, overcast, rain), edge * .93);
		if(elevation<.19){
			float h = .035+.06*ridge(azimuth*17.)+.042*ridge(azimuth*63.)+.014*ridge(azimuth*277.)+.006*ridge(azimuth*709.);
			float snow = smoothstep(.09,.12,elevation+.018*ridge(azimuth*147.)-.02*ridge(azimuth*423.));
			vec3 rock = mix(ground_haze,vec3(.12,.19,.34),.49);
			vec3 mountain = mix(rock,mix(vec3(.95,.965,1.),vec3(.99,.62,.48),dusk),snow*(.38+.46*day));
			float near_h = .013+.018*ridge(azimuth*49.)+.029*ridge(azimuth*15.);
			if(elevation<near_h)mountain = mix(rock,vec3(.026,.084,.126),.49);
			COLOR=mix(COLOR,mountain,(1.-smoothstep(h,h+.002,elevation))*(1.-rain*.61));
		}
    }
}
