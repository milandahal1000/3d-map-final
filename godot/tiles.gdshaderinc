float hash(vec2 p){
    vec3 f=fract(vec3(p.xyx)*.1031);
    f+=dot(f,f.yzx+33.33);
    return fract((f.x+f.y)*f.z);
}

float tile_detail(vec2 cells) {
    vec2 span = fwidth(cells);
    return 1. - smoothstep(.32, .94, max(span.x, span.y));
}

// Keep the building's shade when individual tiles become smaller than a pixel.
vec3 tile_tint(vec2 cells, float seed, float clay, float strength) {
    float id = floor(seed * 255. + .5);
    float value = hash(vec2(id, 31.)) - .5;
    float heat = hash(vec2(id, 57.)) - .5;
    float detail = tile_detail(cells);
    if (detail > 0.) {
        vec2 tile = floor(cells) + vec2(id, -id);
        value += detail * (hash(tile) - .5) * 1.2;
        heat += detail * (hash(tile + 13.7) - .5);
    }
    vec3 warmth = mix(vec3(.04, .005, -.07), vec3(.09, -.07, -.19), clay);
    return 1. + strength * (value * mix(.16, .32, clay) + heat * warmth);
}
