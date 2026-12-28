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
	float longitude = atan(EYEDIR.x, -EYEDIR.z + 1e-7) / TAU;
	vec3 valley = mix(horizon*.94,vec3(.35,.34,.56),dusk);
	vec3 mist = mix(horizon,vec3(.53,.59,.88),dusk*.81);
    if (elevation < 0.) {
        float distance_below = -elevation;
		vec2 blocks = vec2(longitude*360.,distance_below*126.);
		float streets = fract(sin(dot(floor(blocks),vec2(31.751,51.987)))*217.479);
		float roofs = fract(sin(dot(floor(blocks*3.),vec2(918.11,197.3)))*3514.);
		float filigree = .15*streets + .18*roofs;
		vec3 town = mix(valley*.72,ground_haze,filigree+.04);
		town += vec3(.89,.56,.31)*smoothstep(.947,.99,roofs)*streets*(.65-.59*day);
		COLOR = mix(valley,town,smoothstep(.0,.092,distance_below));
		COLOR = mix(COLOR,horizon*mix(.79,.63,dusk),smoothstep(.04,.178,distance_below));
    } else {
        float polar = acos(elevation) * (2. / PI);
        vec3 air = mix(horizon, zenith, 1. - pow(polar, mix(2.44, 4.76, day)));
        float azimuth = longitude;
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
			float detail = abs(ridge(azimuth*831.)-.5)*.006;
			float h = .069+.046*ridge(azimuth*17.)+.026*ridge(azimuth*66.)+.025*ridge(azimuth*201.)+.011*ridge(azimuth*425.)+detail;
			float slopes = ridge(azimuth*448.+elevation*104.)*.38+ridge(azimuth*205.-elevation*67.)*.62;
			float snow = smoothstep(.103,.123,elevation+slopes*.035-.019) * (.35+slopes*.75);
			vec3 rock = mix(mist,valley,.42+slopes*.25);
			vec3 mountain = mix(rock,mix(vec3(.95,.965,1.),vec3(1.,.8,.71),dusk),snow*(.21+.73*day+.31*dusk));
			float near_h = .021+.016*ridge(azimuth*49.)+.026*ridge(azimuth*15.)+.006*ridge(azimuth*200.);
			float mid_h = .048+.027*ridge(azimuth*36.)+.025*ridge(azimuth*17.);
			if (elevation<mid_h) mountain = mix(mist,valley,.59+elevation*1.8);
			if(elevation<near_h)mountain = mix(valley,mist,clamp(elevation*4.,0.,.3));
			COLOR=mix(COLOR,mountain,(1.-smoothstep(h,h+.002,elevation))*(1.-rain*.61));
		}
    }
}
