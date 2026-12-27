shader_type spatial;
render_mode cull_disabled, depth_draw_never, unshaded;
varying float opacity;

void vertex() {
    // The two edge vertices coincide on the centreline. Expand across the
    // view ray so a cable seen end-on still covers a pixel at long range.
    vec3 ray = CAMERA_POSITION_WORLD - VERTEX;
    float metres = 2. * length(ray) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
    float diameter = max(UV.y, 1.75 * metres);
    vec3 side = cross(ray, NORMAL);
    VERTEX += side * (UV.x * diameter / max(length(side), .0001));
    opacity = min(1., UV.y / diameter) * (1. - smoothstep(70., 123., length(ray)));
}

void fragment() {
    ALBEDO = vec3(.081,.076,.083);
    ALPHA = opacity * (1. - smoothstep(.22, .51, abs(UV.x)));
}
