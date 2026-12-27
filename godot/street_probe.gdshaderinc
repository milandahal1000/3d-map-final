// Kalimati's skyline, captured once without actors or a sky background.
// Keep the sky live and soften the captured buildings in the rural hills.
uniform samplerCube street_probe : source_color, filter_linear_mipmap;
uniform bool probe_enabled = false;
uniform vec3 probe_horizon : source_color;
uniform vec3 probe_zenith : source_color;
uniform float probe_day = 1.;

vec3 street_radiance(vec3 ray, float blur, vec3 eye) {
    vec3 sky = mix(probe_horizon, probe_zenith, sqrt(max(ray.y, 0.)));
    float urban = 1. - smoothstep(45., 230., eye.y);
    vec3 natural = mix(sky * vec3(.29,.36,.34), sky, smoothstep(-.12, .25, ray.y));
    vec4 hit = textureLod(street_probe, ray, blur);
    vec3 city = hit.rgb * probe_horizon * mix(.25, 1.12, probe_day);
    return mix(natural, mix(sky, city, hit.a), urban);
}
