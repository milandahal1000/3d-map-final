shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform, fog_disabled;

uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float rain_time = 0.;
uniform float daylight = 1.;
varying float opacity;

void vertex() {
    // Each instance follows a fixed path in world space. Wrap only beyond the fade radius.
    vec3 seed = fract((float(INSTANCE_ID) + .5) * vec3(.1031, .1030, .0973));
    seed += dot(seed, seed.yzx + 33.33);
    seed = fract((seed.xxy + seed.yzz) * seed.zyx);
    vec3 velocity = vec3(1.2 + seed.z * .6, -7. - seed.x * 3., .55);
    vec3 delta = seed * 28. + velocity * rain_time - INV_VIEW_MATRIX[3].xyz;
    delta = mod(delta + 14., 28.) - 14.;
    vec3 center = mat3(VIEW_MATRIX) * delta;
    vec3 fall = mat3(VIEW_MATRIX) * velocity;
    vec3 side = normalize(cross(fall, center) + vec3(.00001));
    float pixel = 2. * abs(center.z) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
    VERTEX = center + side * VERTEX.x * max(.005, 2.2 * pixel) + fall * VERTEX.y * .021;
    float d = length(delta);
    opacity = smoothstep(1., 2.5, d) * (1. - smoothstep(7., 14., d)) * (.24 + .24 * seed.y);
}

void fragment() {
    // Fade over the last 14 cm before a drop meets an opaque surface.
    float z = mix(CLIP_SPACE_FAR, 1., textureLod(depth, SCREEN_UV, 0.).r);
    vec4 surface = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2. - 1., z, 1.);
    float fade = smoothstep(0., .14, VERTEX.z - surface.z / max(surface.w, .00001));
    vec2 edge = abs(2. * UV - 1.);
    ALBEDO = mix(vec3(.58, .69, .86), vec3(.84, .91, .97), daylight);
    ALPHA = opacity * fade * (1. - edge.x * edge.x) * (1. - edge.y * edge.y) * mix(.59, 1., daylight);
}
