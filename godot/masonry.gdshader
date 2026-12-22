shader_type spatial;
#include "res://stone_relief.gdshaderinc"
#include "res://tiles.gdshaderinc"

uniform int finish : hint_enum("Stone", "Tile", "Brick", "Lime");
uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform float tile_seed;

void vertex() {
    // Match the existing stone relief and the imported GLB finishes.
    if (finish == 0 && OUTPUT_IS_SRGB) COLOR.rgb = 1.055 * pow(COLOR.rgb, vec3(1. / 2.4)) - .055;
    // Four metres per repeat in landmark space, including the curved plinths.
    stone_position = VERTEX * .25;
    axis_weight = plane_weights(NORMAL);
}

void fragment() {
    vec3 tint = COLOR.rgb;
    if (finish == 0) {
        vec4 stone = triplanar(stone_position);
        float wet = rainfall_strength * (.78 + .22 * stone.a);
        // Use the baked stone shades so the color follows the irregular joints.
        tint *= tile_tint(vec2(0.), tile_seed, 0., .3);
        tint *= 1. + (stone.b - .82) * vec3(.16, .02, -.17);
        ALBEDO = tint * (.15 + .84 * stone.b) * (1. - .24 * wet);
        NORMAL = relief_normal(VERTEX, NORMAL, stone.b * .008);
        ROUGHNESS = mix(.89, .35, wet);
        SPECULAR = .2 + .22 * wet;
    } else {
        // Match the joints in landmark_models.material, including the half-brick offset.
        if (finish == 1) {
            tint *= tile_tint(UV * vec2(16., 8.), tile_seed, 1., 1.);
        } else if (finish == 2) {
            vec2 brick = UV * vec2(8., 20.);
            brick.x += .5 * mod(floor(brick.y), 2.);
            tint *= tile_tint(brick, tile_seed, 1., .6);
        } else {
            tint *= tile_tint(UV * 2., tile_seed, 0., .24);
        }
        ALBEDO = tint * texture(grain, UV).rgb;
        ROUGHNESS = .92;
        SPECULAR = .5;
    }
}
