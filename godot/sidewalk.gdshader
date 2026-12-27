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
    float near=1.-smoothstep(14.,43.,length(VERTEX));
    vec3 tile=vec3(.68,.566,.456)*(.90+.20*hash(floor(p))-.18*seam*tile_detail(p));
    // Separate, metre-long kerbstones. Stagger the drain covers on opposite sides.
    float course=UV.y+step(.5,UV.x)*7.5;
    float joint=1.-smoothstep(.006,.026,abs(fract(course)-.5));
    vec3 kerb=vec3(.625,.602,.547)*(.82+.23*hash(vec2(floor(course+.5),1.))-.28*joint*near);
    tile=mix(tile,kerb,edge);
    tile*=1.-near*(.29*(1.-smoothstep(.0,.035,abs(side-.8)))+.14*smoothstep(.95,1.,side));
    float along=abs(mod(course,15.)-7.);
    float drain=step(.78,side)*step(along,.31)*near;
    float slot=step(.816,side)*step(side,.97)*step(along,.267)*step(.39,fract(course*16.));
    vec3 iron=mix(vec3(.274,.238,.191),vec3(.052,.048,.043),slot);
    tile=mix(tile,iron,drain)+.075*grain*near;
    ALBEDO=tile*(1.-.22*rainfall_strength);
    ROUGHNESS=.91-.46*rainfall_strength-.16*drain;
}
