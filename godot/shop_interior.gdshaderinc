// The shop opening is centred at (0,0). Rays travel into a shallow room in
// opening-height units. Each hit stays inside the walls of this particular bay.
vec3 merchandise(vec2 uv, float stock, float seed, float detail) {
    vec3 wood = vec3(.32,.175,.091);
    vec2 cell = uv * (stock == 3. ? vec2(9.,3.) : vec2(12.,4.));
    vec2 item = floor(cell);
    vec2 f = fract(cell);
    float dye = fract(dot(item,vec2(.371,.754)) + seed);
    vec3 pigment = mix(vec3(.82,.24,.096),vec3(.97,.74,.32),dye);
    if (dye < .46) pigment = mix(vec3(.12,.26,.42),vec3(.16,.63,.55),dye*2.);
    if (stock == 3.) pigment = mix(pigment,vec3(.69,.14,.32),step(.67,dye)*.8);
    float x = abs(f.x-.5);
    float h = .62 + .29*fract(dye*13.);
    vec3 paper = vec3(.96,.84,.61);
    vec3 color = wood * .31;
    if (stock == 3.) {
        // Hanging cloth with woven borders, pleats and a folded edge.
        if (x < .46 && f.y > .13) {
            color = pigment * (.83+.16*cos(15.*f.x));
            if (abs(f.y-.23) < .031 || abs(f.y-.85) < .017) color = paper;
        }
    } else if (stock == 1. || dye < .37) {
        // Glass jars with shoulders, brass lids and paper labels.
        float neck = .365-.125*smoothstep(h-.16,h-.06,f.y);
        if (x < neck && f.y < h) {
            color = pigment*(.92-2.2*x*x);
            if (abs(f.y-.43) < .124) color = mix(color,paper,.8);
            if (f.y > h-.081) color = vec3(.79,.56,.28);
            color += detail*.32*(1.-smoothstep(.0,.062,abs(f.x-.32)));
        }
    } else if (x < .44 && f.y < h) {
        color = pigment*(.7+.3*step(.21,f.x));
        if (abs(f.y-.48)<.094 && x<.32) color = paper;
        if (abs(f.y-h+.11)<.022) color *= .5;
    }
    if (f.y < .12) color = wood * (.61+.92*step(.069,f.y));
    return mix(wood*1.13, color, detail);
}

vec3 shop_interior(vec2 opening, vec2 slope, float stock, float seed, float detail) {
    vec2 jamb = abs(opening+.049*slope);
    if (max(jamb.x,jamb.y) > .5) return vec3(.17,.096,.064);
    float depth = .79+.33*seed;
    vec2 bounds = vec2(.69,.55);
    vec2 hit = (bounds-sign(slope)*opening)/max(abs(slope),vec2(.0001));
    float t = min(depth,min(hit.x,hit.y));
    vec2 p = opening + t*slope;
    vec3 paint = mix(vec3(.66,.52,.36),vec3(.38,.54,.54),seed);
    vec3 color = paint;
    if (hit.y == t) {
        if (p.y < 0.) {
            vec2 tile = abs(fract(vec2(p.x,t)*4.5)-.5);
            color *= .68-.24*step(.46,max(tile.x,tile.y));
        } else {
            color = vec3(.77,.69,.55);
            if (abs(p.x)<.35 && abs(t-.37)<.032) color = vec3(1.7,1.54,1.18);
        }
    } else {
        vec2 wall = vec2(t == hit.x ? t/depth : p.x/1.38+.5, p.y+.55);
        if (wall.y < .19) color = vec3(.24,.123,.067);
        if (wall.x > .06 && wall.x < .94 && wall.y > .19 && wall.y < .92) {
            color = merchandise((wall-vec2(.06,.19))/vec2(.88,.73),stock,seed,detail);
        }
        color *= (t == hit.x ? .63 : 1.)*(.63+.37*smoothstep(.18,.74,wall.y));
    }
    // A nearer timber counter partly occludes the distant stock. Leave the
    // left aisle clear so the shelving and tiled floor move at different rates.
    vec2 counter = opening + .24*slope;
    if (t>.24 && counter.x>-.22 && counter.x<.64 && counter.y<-.098) {
        float edge = abs(fract((counter.x+.22)*3.5)-.5);
        color = vec3(.39,.185,.082) * (1.-.44*step(.41,edge));
        if (counter.y>-.137) color = vec3(.72,.49,.27);
    }
    return color * (1.-.24*t);
}
