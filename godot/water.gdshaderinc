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
// Regional green stores the downstream angle, blue distinguishes channel, bank and pond.
// Blend velocity vectors, since adjacent angles near -PI and PI both point west.
vec2 flow_texel(int layer, ivec2 cell) {
    vec2 data=texelFetch(atlas,ivec3(cell,layer),0).gb;
    if(data.y<.3 || data.y>.9) return vec2(0.);
    float angle=(data.x*2.-1.)*PI;
    float speed=data.y>.7 ? 1. : (data.x>0. ? .4 : 0.);
    return speed*vec2(cos(angle),sin(angle));
}
vec2 flow_at(int source, vec2 uv) {
    vec2 scale;
    vec3 point=map_page(source,uv,scale);
    int layer=int(point.z);
    vec2 size=vec2(textureSize(atlas,0).xy);
    vec2 p=clamp(point.xy*size-.5,vec2(0.),size-1.5);
    ivec2 c=ivec2(p);
    vec2 f=fract(p);
    return mix(mix(flow_texel(layer,c),flow_texel(layer,c+ivec2(1,0)),f.x),
               mix(flow_texel(layer,c+ivec2(0,1)),flow_texel(layer,c+ivec2(1)),f.x),f.y);
}
// Short streaks follow the local current without rotating the entire texture at bends.
vec3 stream(vec2 p, vec2 flow) {
    vec2 fine=vec2(noise(p*4.7),noise(p*8.3))-.5;
    vec2 uv=p*2.7+fine*.44;
    float streak=.5*(noise(uv-flow*.38)+noise(uv+flow*.38));
    float bubbles=noise(p*21.+fine);
    return vec3(fine,mix(streak,bubbles,.38)+.15*(fine.x+fine.y));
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
