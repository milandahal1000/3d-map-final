global uniform float nature_time;
uniform sampler2D reflection : filter_linear, repeat_disable;
uniform float mirror_level = -5000.;
uniform sampler2D splash : filter_linear, repeat_disable;
uniform bool splash_on = false;
uniform vec2 splash_origin;
uniform float splash_size = 17.28;
uniform vec3 sky_high : source_color;

// Gravity waves in metres. Return height and its two horizontal derivatives.
vec3 swell(vec2 p, vec2 k, float amplitude) {
    float phase = dot(p,k) - sqrt(9.81 * length(k)) * nature_time;
    return amplitude * vec3(sin(phase), cos(phase) * k);
}
vec3 waves(vec2 p) {
    return (swell(p,vec2(1.1,.73),.014) + swell(p,vec2(-.48,1.98),.008)
          + swell(p,vec2(2.57,-.62),.004)) * (1.+monsoon*.82);
}
float disturbance(vec2 p) {
    vec2 uv=(p-splash_origin)/splash_size;
    return textureLod(splash,uv,0.).r;
}
// A small circular capillary wave expands from each rain impact.
vec2 drop_slope(vec2 p) {
    vec2 cell=floor(p);
    float clock=rain_time*1.95+hash(cell);
    float age=fract(clock);
    vec2 seed=cell+floor(clock);
    vec2 offset=fract(p)-.26-.48*vec2(hash(seed),hash(seed+17.));
    float r=length(offset);
    float band=r-age*.23;
    return offset/max(r,.002)*sin(band*145.)*(1.-smoothstep(.0,.052,abs(band)))*(1.-age);
}
