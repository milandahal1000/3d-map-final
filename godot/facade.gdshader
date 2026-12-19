shader_type spatial;
render_mode cull_disabled;
uniform float electricity = 0.;
uniform float monsoon = 0.;
uniform sampler2D streetlights : filter_linear_mipmap, repeat_disable;
uniform sampler2D shop_signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 core;
varying vec3 world;
void vertex(){world=VERTEX;}
float hash(vec2 p){
    vec3 f=fract(vec3(p.xyx)*.1031);
    f+=dot(f,f.yzx+33.33);
    return fract((f.x+f.y)*f.z);
}
void fragment(){
    float kind=round(UV2.x);
    float d=length(VERTEX);
    vec3 c=COLOR.rgb;
    float fine=1.-smoothstep(23.,82.,d);
    float grit=hash(floor(vec2(world.x+world.z,world.y-world.z)*50.))-.5;
    if(kind==-3.) {
        // Folded roof seams and narrow metal edging on the mapped tiers.
        float rib=abs(fract(UV.x*3.)-.5);
        float edge=1.-smoothstep(.018,.045,UV.y);
        c=mix(c,vec3(.29,.131,.072),.20)*(.76+.18*UV.y);
        c*=1.+fine*(.16*step(.44,rib)-.10*step(.87,fract(UV.y*14.)));
        c=mix(c,vec3(.81,.50,.17),edge);
    } else if(kind==-2.) {
        vec2 block=UV*vec2(1.7,4.);
        block.x+=.5*mod(floor(block.y),2.);
        c=mix(c,vec3(.40,.21,.13),.48);
        c*=.85+fine*(.11*(hash(floor(block))-.5)-.19*step(.90,max(fract(block.x),fract(block.y))));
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
        EMISSION=vec3(1.6,1.08,.55)*electricity;
    } else if(kind==5.) {
        vec2 t=UV*vec2(6.,5.);
        c+=fine*(.05*sin(t.x*6.283)-.14*pow(fract(t.y),6.));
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
            c+=fine*(.082*(hash(floor(brick))-.5)-.085*step(.89,fract(brick.y)));
            if(f>.92 || f<.046) c=dark;
        }else{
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
                            EMISSION=lamp*electricity*(.36+.53*f)*(1.-.88*lattice);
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
    float wet = monsoon * (kind == 6. ? 0. : (kind == 5. ? 1. : .55));
    ALBEDO=(c+grit*.052*fine)*(1.-.21*wet);
    ROUGHNESS=.90-.48*wet;
    SPECULAR=.14+.21*wet;
}
