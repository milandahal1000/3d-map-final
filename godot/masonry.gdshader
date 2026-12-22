shader_type spatial;
#include "res://stone_relief.gdshaderinc"

void vertex() {
    // Four metres per repeat in landmark space, including the curved plinths.
    stone_position = VERTEX * .25;
    axis_weight = plane_weights(NORMAL);
}

void fragment() {
    vec3 tint = 1.055 * pow(COLOR.rgb, vec3(1. / 2.4)) - .055;
    vec4 stone = triplanar(stone_position);
    float wet = rainfall_strength * (.78 + .22 * stone.a);
    ALBEDO = tint * (.15 + .84 * stone.b) * (1. - .24 * wet);
    NORMAL = relief_normal(VERTEX, NORMAL, stone.b * .008);
    ROUGHNESS = mix(.89, .35, wet);
    SPECULAR = .2 + .22 * wet;
}
