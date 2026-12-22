shader_type spatial;
render_mode cull_disabled;
#include "res://tiles.gdshaderinc"
uniform float electricity = 0.;
uniform float monsoon = 0.;
uniform sampler2D streetlights : filter_linear_mipmap, repeat_disable;
uniform sampler2D shop_signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 core;
varying vec3 world;
varying vec2 roof_uv;
void vertex(){
    world=VERTEX;
    roof_uv=UV;
    if (UV2.x==5. || UV2.x==-3.) {
        // Project onto the slope so courses stay parallel on tapered tiers.
        vec3 across=normalize(cross(NORMAL,vec3(0.,1.,0.)));
        roof_uv=vec2(dot(VERTEX,across),dot(VERTEX,cross(across,NORMAL)));
    }
}
void fragment(){
    float kind=round(UV2.x);
    bool clay_roof=kind==5. || kind==-5. || kind==-3.;
    float d=length(VERTEX);
    vec3 c=COLOR.rgb;
    float fine=1.-smoothstep(23.,82.,d);
    float grit=hash(floor(vec2(world.x+world.z,world.y-world.z)*50.))-.5;
    // Opaque building vertices store a stable palette seed in the spare alpha channel.
    if(kind==-6.) {
        c*=tile_tint(vec2(world.x+world.z,world.y)*1.6,COLOR.a,0.,.31);
    } else if(kind==-4.) {
        vec2 slab=UV*1.6;
        vec2 edge=abs(fract(slab)-.5);
        c*=tile_tint(slab,COLOR.a,0.,.83);
        c*=1.-.13*tile_detail(slab)*smoothstep(.45,.5,max(edge.x,edge.y));
    } else if(clay_roof) {
        vec2 tile=roof_uv*vec2(6.,3.6);
        float detail=tile_detail(tile);
        if(kind==-3.) c=mix(c,vec3(.29,.131,.072),.20)*(.76+.18*UV.y);
        c*=tile_tint(tile,COLOR.a,1.,1.);
        c*=1.+detail*(.10*sin(tile.x*6.283)-.24*pow(fract(tile.y),6.));
        if(kind==-3.) c=mix(c,vec3(.81,.50,.17),1.-smoothstep(.018,.045,UV.y));
    } else if(kind==-2.) {
        vec2 block=UV*vec2(1.7,4.);
        block.x+=.5*mod(floor(block.y),2.);
        c=mix(c,vec3(.40,.21,.13),.48);
        c*=tile_tint(block,COLOR.a,1.,.68);
        c*=.85-.19*tile_detail(block)*step(.90,max(fract(block.x),fract(block.y)));
    } else if(kind==-1.) {
        // Estimated timber bays and lattice screens. No historical inscriptions.
        vec2 p=abs(fract(UV)-.5);
        vec3 wood=vec3(.139,.072,.042);
        c=mix(c,vec3(.47,.21,.11),.38)*(.72+.22*fract(UV.y));
        if(p.x>.407 || p.y>.366) c=wood;
        if(abs(p.y-.40)<.016 || abs(p.x-.437)<.013) c=vec3(.57,.31,.115);
        if(p.x<.32 && p.y<.29){
            vec2 crossbar=abs(fract(UV*vec2(16.,20.))-.5);
            float screen=step(.34,max(crossbar.x,crossbar.y));
            c=mix(wood*.48,vec3(.34,.174,.084),mix(.36,screen,fine));
            if(p.x>.275 || p.y>.25 || p.x<.018)c=wood;
        }
    } else if(kind==7.) {
        EMISSION=c*vec3(.56,.34,.18)*electricity;
    } else if(kind>=8.) {
        // Four columns, six rows. Inset the lettering to keep adjacent boards out of the mipmaps.
        float index=kind-8.;
        vec2 tile=vec2(mod(index,4.),floor(index/4.));
        vec2 uv=mix(vec2(.006,.016),vec2(.994,.984),vec2(UV.x,1.-UV.y));
        c=texture(shop_signs,(tile+uv)/vec2(4.,6.)).rgb;
        EMISSION=c*vec3(1.,.81,.56)*electricity*.48;
    } else if(kind==6.) {
        EMISSION=vec3(2.7,1.52,.68)*electricity;
    } else if(kind>=1. && kind<=4.) {
        bool wood=kind==1.;
        bool palace=kind==3.;
        bool blank=kind==4.;
        vec2 v=fract(UV);
        vec2 p=abs(v-.5);
        float bay=hash(floor(UV)+COLOR.rg*100.);
        float f=fract(UV.y);
        vec3 dark=wood?vec3(.184,.095,.061):vec3(.19,.195,.19);
        vec3 glass=mix(vec3(.105,.14,.154),vec3(.35,.392,.40),bay);
        if(wood){
            vec2 brick=UV*vec2(10.,28.);
            brick.x+=mod(floor(brick.y),2.)*.5;
            c*=tile_tint(brick,COLOR.a,1.,.72);
            c*=1.-.18*tile_detail(brick)*step(.89,fract(brick.y));
            if(f>.92 || f<.046) c=dark;
        }else{
            c*=tile_tint(UV,COLOR.a,0.,palace?.23:.44);
            if(f>.94 || p.x>.47) c*=.81;
            if(palace && (p.x>.397 || f<.11 || f>.91)) c=vec3(.99,.935,.794);
        }
        if(!blank && UV.y>=0.){
            bool shop=UV.y<1. && UV2.y>.5;
            if(shop && p.x<.448 && f<.875){
                c=dark;
                if(f>.72) c=mix(vec3(.174,.294,.285),vec3(.606,.189,.109),step(.56,bay));
                else if(p.x<.39 && f<.682) c=mix(dark,vec3(.51,.46,.39),bay)*(.95+.05*cos(230.*f));
            } else if(!shop){
                float half_w=wood?.309:.258;
                bool door=UV.y<1. && floor(UV.x)==0.;
                float bottom=door?0.:.265;
                float top=palace?.62+sqrt(max(0.,.0625-p.x*p.x)):.79;
                if(p.x<half_w+.058 && f>bottom-.042 && f<top+.06){
                    c=dark;
                    if(p.x<half_w && f>bottom && f<top) {
                        c=wood||door?mix(dark,vec3(.33,.19,.12),bay):glass;
                        float joint=abs(fract((v.x-.5)*(wood?6.5:4.))-.5);
                        bool frame=joint>.454 || abs(f-.609)<.018;
                        if(frame)c=dark*.6;
                        float lattice=wood?fine*step(.66,fract(v.x*21.))*step(.65,fract(f*24.)):0.;
                        c*=1.-.46*lattice;
                        if(electricity>0. && !frame && !door && bay>.68){
                            vec3 lamp=mix(vec3(.93,.52,.21),vec3(.88,.77,.55),step(.94,bay));
                            EMISSION=lamp*electricity*(.42+.72*f)*(1.-.88*lattice);
                        }
                    }
                }
                if(p.x<half_w+.115 && abs(f-top-.054)<.024)c=wood?dark:COLOR.rgb*1.05;
            }
        }
        c*=.78+.22*smoothstep(0.,.77,UV.y);
        if(electricity>0.){
            vec2 uv=(world.xz-core.xy)/core.zw;
            float pool=texture(streetlights,uv).r*(1.-smoothstep(1.2,2.7,UV.y));
            EMISSION+=c*vec3(.87,.47,.21)*electricity*pool;
        }
    }
    float wet = monsoon * (kind == 6. ? 0. : (clay_roof ? 1. : .55));
    ALBEDO=(c+grit*.052*fine)*(1.-.21*wet);
    ROUGHNESS=.90-.48*wet;
    SPECULAR=.14+.21*wet;
}
