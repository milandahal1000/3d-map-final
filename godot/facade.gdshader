shader_type spatial;
render_mode cull_disabled;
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
    if(kind==5.) {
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
                        if(joint>.454 || abs(f-.609)<.018)c=dark*.6;
                        if(wood)c*=1.-.46*fine*step(.66,fract(v.x*21.))*step(.65,fract(f*24.));
                    }
                }
                if(p.x<half_w+.115 && abs(f-top-.054)<.024)c=wood?dark:COLOR.rgb*1.05;
            }
        }
        c*=.78+.22*smoothstep(0.,.77,UV.y);
    }
    ALBEDO=c+grit*.052*fine;
    ROUGHNESS=.90;
    SPECULAR=.14;
}
