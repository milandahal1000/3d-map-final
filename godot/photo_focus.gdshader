shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_test_disabled, depth_draw_never;

uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float focus_m = 25.0;
uniform float strength : hint_range(0.0, 1.0) = 0.0;

void vertex() {
    POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float focus_ratio(vec2 uv, mat4 inverse_projection) {
    // Reverse Z ends at -1 in OpenGL clip space and 0 in Forward+ and Mobile.
    float z = mix(CLIP_SPACE_FAR, 1.0, textureLod(depth, uv, 0.0).r);
    vec4 view = inverse_projection * vec4(uv * 2.0 - 1.0, z, 1.0);
    return focus_m * view.w / -view.z;
}

void fragment() {
    float ratio = focus_ratio(SCREEN_UV, INV_PROJECTION_MATRIX);
    float blur = strength * smoothstep(.06, .95, abs(1.0 - ratio));
    if (blur <= .001) {
        discard;
    }
    vec3 color = textureLod(scene, SCREEN_UV, 0.0).rgb;
    float total = 1.0;
    // A spiral of taps works without screen mipmaps in the compatibility renderer.
    vec2 ray = vec2(blur * .009 * VIEWPORT_SIZE.y, 0.0);
    mat2 turn = mat2(vec2(-.73737, .67549), vec2(-.67549, -.73737));
    for (int i = 1; i <= 16; i++) {
        ray = turn * ray;
        vec2 uv = SCREEN_UV + ray * sqrt(float(i) / 16.0) / VIEWPORT_SIZE;
        // Keep nearer silhouettes out of a blurred background.
        float w = 1.0 - smoothstep(.06, .2, focus_ratio(uv, INV_PROJECTION_MATRIX) - ratio);
        color += textureLod(scene, uv, 0.0).rgb * w;
        total += w;
    }
    ALBEDO = color / total;
}
