shader_type spatial;
render_mode cull_disabled;
global uniform float rainfall_strength;
varying vec3 world;
#include "res://tiles.gdshaderinc"

void vertex(){
    world=VERTEX;
}
void fragment(){
    vec2 p=world.xz*vec2(2.,3.);
    p.x+=.5*mod(floor(p.y),2.);
    float side=abs(UV.x-.5)*2.;
    float edge=smoothstep(.79,.825,side);
    float seam=smoothstep(.446,.491,max(abs(fract(p.x)-.5),abs(fract(p.y)-.5)));
    float grain=hash(floor(world.xz*78.))-.5;
    vec3 tile=mix(vec3(.68,.566,.456),vec3(.625,.602,.547),edge);
    tile*=.90+.20*hash(floor(p))-.18*seam*tile_detail(p)+.075*grain;
    // Short slotted drain grates near the kerb.
    float drain=step(.83,side)*step(.945,fract((world.x+world.z)*.079));
    tile=mix(tile,vec3(.135,.123,.116)*(.58+.4*step(.32,fract(UV.y*14.))),drain);
    ALBEDO=tile*(1.-.22*rainfall_strength);
    ROUGHNESS=.91-.46*rainfall_strength;
}
