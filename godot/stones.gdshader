shader_type spatial;
#include "res://stone_relief.gdshaderinc"

varying vec3 offset;
varying float seed;

void vertex() {
    vec3 center = MODEL_MATRIX[3].xyz;
    vec3 tile = fract(center.xzx * .1031);
    stone_position = VERTEX * .18 + tile;
    tile += dot(tile, tile.yzx + 33.33);
    seed = fract((tile.x + tile.y) * tile.z);
    axis_weight = plane_weights(NORMAL);
    // The coarse mip matches the sphere's vertex spacing. Sample the joint-free channel.
    float height = textureLod(relief, stone_position.zy, 6.).a * axis_weight.x
                 + textureLod(relief, stone_position.xz, 6.).a * axis_weight.y
                 + textureLod(relief, stone_position.xy, 6.).a * axis_weight.z;
    VERTEX *= .93 + .91 * (height - .5);
    VERTEX.y = min(VERTEX.y, .66 + .23 * seed + .16 * VERTEX.x);
    VERTEX.x += VERTEX.y * (seed - .5) * .44;
    VERTEX.y -= 1.05 * smoothstep(77., 116., distance(center, CAMERA_POSITION_WORLD));
    offset = VERTEX;
}

void fragment() {
    float mottling = triplanar(stone_position).a;
    float grit = triplanar(stone_position * 7.2).a - .5;
    vec3 stone = mix(vec3(.33, .335, .34), vec3(.64, .563, .46), seed);
    stone += .4 * (mottling - .5) + .45 * grit;
    // Faint mineral seams slant through the rock.
    float band = abs(offset.y + offset.x * .51 + .32 * mottling - .41 + grit * .068);
    stone += .145 * (1. - smoothstep(.002, .04, band)) * step(.65, seed);
    float wet = mix(1. - smoothstep(.04, .37, offset.y), 1., rainfall_strength);
    ALBEDO = max(stone, vec3(.04)) * (.55 + .45 * smoothstep(.02, .61, offset.y)) * (1. - .26 * wet);
    vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
    vec3 normal = normalize(mix(NORMAL, face * sign(dot(NORMAL, face)), .28));
    float depth = length(MODEL_MATRIX[0].xyz) * (.0035 * mottling + .002 * grit);
    NORMAL = relief_normal(VERTEX, normal, depth);
    ROUGHNESS = mix(.91, .29, wet) - grit * .15;
    SPECULAR = .22 + .26 * wet;
}
