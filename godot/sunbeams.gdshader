shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;

uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 sunlight : source_color;
uniform vec3 sun_direction;
uniform float strength;
uniform int samples = 16;

void vertex() {
    POSITION = vec4(VERTEX.xy, 1., 1.);
}

float view_depth(vec2 uv, mat4 inv) {
    float z = mix(CLIP_SPACE_FAR, 1., textureLod(depth, uv, 0.).r);
    vec4 p = inv * vec4(uv * 2. - 1., z, 1.);
    return -p.z / p.w;
}

void fragment() {
    vec3 sun = mat3(VIEW_MATRIX) * sun_direction;
    vec3 ray = normalize((INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2. - 1., 1., 1.)).xyz);
    float mu = max(0., dot(ray, sun));
    if (mu < .48) discard;
    vec4 projected = PROJECTION_MATRIX * vec4(sun, 0.);
    vec2 toward = .5 + .5 * projected.xy / projected.w - SCREEN_UV;
    // Clip the march at the image boundary. Off-screen casters have no depth samples.
    vec2 edge = abs(step(vec2(0.), toward) - SCREEN_UV) / max(abs(toward), vec2(1e-6));
    float span = min(.99, min(edge.x, edge.y));
    float jitter = fract(52.982 * fract(dot(FRAGCOORD.xy, vec2(.06711056, .00583715))));
    float surface = min(180., view_depth(SCREEN_UV, INV_PROJECTION_MATRIX));
    float extinction = .016 / -ray.z;
    float transmittance = 0.;
    // A blocker at fraction t towards the sun shadows the view ray beyond z * (1 - t).
    for (int i = 0; i < samples; i++) {
        float t = span * (float(i) + jitter) / float(samples);
        float z = view_depth(SCREEN_UV + toward * t, INV_PROJECTION_MATRIX);
        float lit = min(surface, z * (1. - t));
        transmittance += exp(-4. * extinction * lit);
    }
    // A fourth-power mean softens thin occluders while favouring the closest shadow.
    float air = 1. - sqrt(sqrt(transmittance / float(samples)));
    float phase = .42 * pow(mu, 8.) + .58 * pow(mu, 48.);
    ALBEDO = sunlight;
    float density = exp(-max(CAMERA_POSITION_WORLD.y, 0.) / 190.);
    ALPHA = density * strength * phase * air * smoothstep(.0, .3, span) * smoothstep(.36, .68, -sun.z);
}
