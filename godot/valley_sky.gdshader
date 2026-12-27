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
    }
}
