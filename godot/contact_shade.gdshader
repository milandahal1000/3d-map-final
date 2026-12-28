shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_test_disabled, depth_draw_never;

// Nearby occlusion for Compatibility, which has no normal/roughness buffer.
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform int samples = 8;

void vertex() {
    POSITION = vec4(VERTEX.xy, 1., 1.);
}

vec3 surface(vec2 uv, mat4 inv) {
    float z = mix(CLIP_SPACE_FAR, 1., textureLod(depth, uv, 0.).r);
    vec4 p = inv * vec4(uv * 2. - 1., z, 1.);
    return p.xyz / max(p.w, .00001);
}

// At a silhouette take the derivative towards the closer neighbour. This
// avoids using a wall in the distance to shade the edge of a passing rider.
vec3 tangent_at(vec3 p, vec2 uv, vec2 delta, mat4 inv) {
    vec3 a = p - surface(uv - delta, inv);
    vec3 b = surface(uv + delta, inv) - p;
    return abs(a.z) < abs(b.z) ? a : b;
}

void fragment() {
    vec2 px = 1. / VIEWPORT_SIZE;
    vec3 p = surface(SCREEN_UV, INV_PROJECTION_MATRIX);
    if (p.z < -36. || p.z > -.15) discard;
    vec3 dx = tangent_at(p, SCREEN_UV, vec2(px.x, 0.), INV_PROJECTION_MATRIX);
    vec3 dy = tangent_at(p, SCREEN_UV, vec2(0., px.y), INV_PROJECTION_MATRIX);
    vec3 n = cross(dx, dy);
    // A flipped render target reverses the reconstructed winding.
    n *= -sign(dot(n, p)) * inversesqrt(max(dot(n, n), 1e-16));
    float radius = .68;
    float pixels = min(42., radius * .5 * PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y / -p.z);
    // A short spiral covers both the contact point and its penumbra. Round
    // taps to texel centres so a flat road doesn't occlude itself at grazing angles.
    // Fixed orientations keep detail stable on moving vehicles without a history buffer.
    vec2 spoke = vec2(.966, .259);
    mat2 turn = mat2(vec2(-.73737, .67549), vec2(-.67549, -.73737));
    float shade = 0.;
    for (int i = 0; i < samples; i++) {
        float t = (float(i) + .5) / float(samples);
        vec2 uv = SCREEN_UV + round(spoke * (1.5 + pixels * t * t)) * px;
        spoke = turn * spoke;
        if (any(lessThan(uv, vec2(0.))) || any(greaterThan(uv, vec2(1.)))) continue;
        vec3 delta = surface(uv, INV_PROJECTION_MATRIX) - p;
        float r2 = max(.00001, dot(delta, delta));
        float horizon = clamp((dot(n, delta) - .003) * inversesqrt(r2) - .10, 0., .68);
        shade += horizon * max(0., 1. - r2 / (radius * radius));
    }
    float fade = 1. - smoothstep(15., 36., -p.z);
    ALBEDO = vec3(.021, .024, .031);
    ALPHA = fade * min(.42, 1.18 * shade / float(samples));
}
