global uniform float nature_time;
global uniform float rainfall_strength;

// The same gusts cross grass and treetops in the direction of falling rain.
const vec2 WIND = vec2(.94, .34);
float gust(vec2 p) {
    float front = sin(dot(p, WIND) * .57 - nature_time * 1.68);
    float swell = sin(dot(p, vec2(.27, .18)) - nature_time * .76);
    return (.64 + .48 * front + .23 * swell) * (1. + 1.24 * rainfall_strength);
}
