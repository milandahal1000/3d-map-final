shader_type spatial;
render_mode cull_disabled;
#include "res://wind.gdshaderinc"

uniform float soil_height = .08;
varying float leaf;

void vertex() {
    float h = max(0., VERTEX.y - soil_height);
    leaf = smoothstep(0., .18, h);
    vec2 origin = MODEL_MATRIX[3].xz;
    // Project wind onto the local axes so both sides of a street bend together.
    vec2 lean = vec2(dot(MODEL_MATRIX[0].xz, WIND), dot(MODEL_MATRIX[2].xz, WIND));
    VERTEX.xz += lean * h * h * .16 * gust(origin);
    if (OUTPUT_IS_SRGB) COLOR.rgb = 1.055 * pow(COLOR.rgb, vec3(1. / 2.4)) - .055;
    float tint = sin(dot(origin, vec2(.48, .82)));
    COLOR.rgb *= vec3(1.) + vec3(.14, .04, -.1) * tint * leaf;
}

void fragment() {
    if (!FRONT_FACING) NORMAL = -NORMAL;
    ALBEDO = COLOR.rgb * (1. - .16 * rainfall_strength);
    BACKLIGHT = ALBEDO * .24 * leaf;
    ROUGHNESS = .9 - .32 * rainfall_strength;
    SPECULAR = .16;
}
