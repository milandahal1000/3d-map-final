global uniform float rainfall_strength;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 stone_position;
varying vec3 axis_weight;

vec3 plane_weights(vec3 n) {
    vec3 w = n * n;
    w *= w;
    return w / (w.x + w.y + w.z);
}

// Both vertical projections share their course heights at corners.
vec4 triplanar(vec3 p) {
    return texture(relief, p.zy) * axis_weight.x
         + texture(relief, p.xz) * axis_weight.y
         + texture(relief, p.xy) * axis_weight.z;
}

// Differentiate the blended height once, in view space, without UV tangents.
vec3 relief_normal(vec3 position, vec3 normal, float height) {
    vec3 dx = dFdx(position), dy = dFdy(position);
    vec3 u = cross(dy, normal), v = cross(normal, dx);
    float det = dot(dx, u);
    return normalize(max(abs(det), 1e-9) * normal - sign(det) * (u * dFdx(height) + v * dFdy(height)));
}
