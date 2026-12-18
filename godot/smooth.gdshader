shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;

float luma(vec2 p) {
    return dot(textureLod(scene, p, 0.0).rgb, vec3(.299, .587, .114));
}

void fragment() {
    vec2 uv = SCREEN_UV;
    vec2 h = SCREEN_PIXEL_SIZE * .5;
    vec3 pixel = textureLod(scene, uv, 0.0).rgb;
    float a = luma(uv - h);
    float b = luma(uv + vec2(h.x, -h.y));
    float c = luma(uv - vec2(h.x, -h.y));
    float d = luma(uv + h);
    // Sample along contrasting edges. Keep flat surfaces and isolated details sharp.
    vec2 tangent = vec2(a + b - c - d, b + d - a - c);
    float contrast = max(abs(tangent.x), abs(tangent.y));
    if (contrast > .045) {
        vec2 offset = SCREEN_PIXEL_SIZE * tangent * (.85 / contrast);
        vec3 along = (textureLod(scene, uv + offset, 0.0).rgb + textureLod(scene, uv - offset, 0.0).rgb) * .5;
        pixel = mix(pixel, along, .62 * smoothstep(.045, .18, contrast));
    }
    COLOR = vec4(pixel, 1.0);
}
