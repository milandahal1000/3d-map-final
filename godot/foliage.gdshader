shader_type spatial;
render_mode cull_disabled;
#include "res://wind.gdshaderinc"
uniform sampler2D foliage : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 light_factor;
varying float bloom;

void vertex() {
    float h = max(0., VERTEX.y);
    // Convert a world-space bend into the randomly rotated, non-uniform instance.
    mat2 footprint = mat2(MODEL_MATRIX[0].xz, MODEL_MATRIX[2].xz);
    vec2 lean = inverse(footprint) * WIND * MODEL_MATRIX[1].y;
    float sway = gust(MODEL_MATRIX[3].xz);
    bool card = UV2.x > 2.5;
    if (card) {
        float width = length(footprint[0]);
        float height = MODEL_MATRIX[1].y;
        vec3 lateral = INV_VIEW_MATRIX[0].xyz * (VERTEX.x * width);
        if (UV2.x < 3.5) {
            vec3 vertical = INV_VIEW_MATRIX[1].xyz * ((VERTEX.y - .655) * height);
            VERTEX = vec3(0.,.655,0.) + inverse(mat3(MODEL_MATRIX)) * (lateral + vertical);
        } else {
            VERTEX.xz = inverse(footprint) * lateral.xz;
        }
        NORMAL = vec3(0., 1., 0.);
    }
    float flutter = UV2.x == 1. ? sin(nature_time * 5.8 + VERTEX.x * 7. + INSTANCE_CUSTOM.r * TAU) * (1. - UV.y) : 0.;
    VERTEX.xz *= 1. + (INSTANCE_CUSTOM.b - .5) * (h - .65);
    VERTEX.x += h * h * ((INSTANCE_CUSTOM.a - .5) * .19 + .014 * flutter * (.52 + sway));
    VERTEX.xz += lean * (.016 * h * h * sway);
    VERTEX.y += h * .045 * sin(10. * VERTEX.x + 7. * VERTEX.z + 9. * INSTANCE_CUSTOM.r);
    bool spring = INSTANCE_CUSTOM.g < .09;
    vec2 tile = vec2(1.);
    light_factor = vec3(UV2.y);
    bloom = 0.;
    if(UV2.x > .5 && UV2.x < 3.5) {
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
        if (!FRONT_FACING && UV2.x < 2.5) NORMAL = -NORMAL;
        BACKLIGHT = ALBEDO * .23;
    }
    ROUGHNESS = .89 - .29 * rainfall_strength;
    SPECULAR = .16;
}
