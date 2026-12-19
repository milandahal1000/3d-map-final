shader_type spatial;
render_mode cull_disabled;
global uniform float nature_time;
global uniform float rainfall_strength;
uniform sampler2D foliage : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 light_factor;
varying float bloom;

void vertex() {
    float h = max(0., VERTEX.y);
    float phase = dot(MODEL_MATRIX[3].xz, vec2(.18, .12)) + nature_time * 1.8;
    float gust = sin(phase) + .47 * sin(phase * 1.83 + INSTANCE_CUSTOM.r * 2.);
    float flutter = UV2.x == 1. ? sin(phase * 3.2 + VERTEX.x * 7.) * (1. - UV.y) : 0.;
    VERTEX.xz *= 1. + (INSTANCE_CUSTOM.b - .5) * (h - .65);
    VERTEX.x += h * h * ((INSTANCE_CUSTOM.a - .5) * .19 + (.009 * gust + .018 * flutter) * (1. + 1.87 * rainfall_strength));
    VERTEX.y += h * .045 * sin(10. * VERTEX.x + 7. * VERTEX.z + 9. * INSTANCE_CUSTOM.r);
    bool spring = INSTANCE_CUSTOM.g < .09;
    vec2 tile = vec2(1.);
    light_factor = vec3(UV2.y);
    bloom = 0.;
    if(UV2.x > .5) {
        if(UV2.x < 1.5) {
            tile = vec2(spring ? 1. : 0., 0.);
        } else {
            tile = vec2(0., 1.);
            bloom = spring ? 1. : 0.;
        }
        light_factor *= mix(vec3(.64,.78,.89), vec3(1.19,1.08,.79), INSTANCE_CUSTOM.r);
    }
    UV = (tile + mix(vec2(.005), vec2(.995), UV)) * .5;
}

void fragment() {
    vec4 texel = texture(foliage, UV, -.8);
    if (texel.a < .53) discard;
    vec3 c = mix(texel.rgb, texel.g * vec3(1.21, .94, 1.54), bloom);
    ALBEDO = c * light_factor * (1. - .17 * rainfall_strength);
    if (UV2.x > .5) {
        if (!FRONT_FACING) NORMAL = -NORMAL;
        BACKLIGHT = ALBEDO * .23;
    }
    ROUGHNESS = .89 - .29 * rainfall_strength;
    SPECULAR = .16;
}
