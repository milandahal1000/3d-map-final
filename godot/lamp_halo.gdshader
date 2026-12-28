shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
global uniform float rainfall_strength;
uniform float electricity;
varying float intensity;

void vertex() {
    vec3 center = MODELVIEW_MATRIX[3].xyz;
    float distance_m = length(center);
    float below = dot(MODELVIEW_MATRIX[1].xyz, center);
    intensity = electricity * smoothstep(-.1, .5, below) * (1. - smoothstep(63., 132., distance_m));
    MODELVIEW_MATRIX = mat4(1.);
    MODELVIEW_MATRIX[3] = vec4(center - normalize(center) * .19, 1.);
    VERTEX.xy *= (2.46 + 1.1 * rainfall_strength);
}

void fragment() {
    vec2 p = UV * 2. - 1.;
    float r2 = dot(p, p);
    float edge = max(0., 1. - r2);
    float spread = mix(24., 10., rainfall_strength);
    float haze = edge * edge / (1. + spread * r2);
    ALBEDO = vec3(.89, .52, .19) * intensity * haze;
    ALPHA = 1.;
}
