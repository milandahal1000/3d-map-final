shader_type spatial;
render_mode cull_disabled;
uniform float electricity = 0.;
uniform sampler2D streetlights : filter_linear_mipmap, repeat_disable;
uniform sampler2D cover : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D shade : filter_linear_mipmap, repeat_disable;
uniform sampler2D regional_cover : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 region;
uniform sampler2D site_cover : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 sites[4];
uniform float monsoon = 0.0;
uniform float rain_time = 0.;
uniform vec4 wet_sky : source_color;
varying vec3 world;

float hash(vec2 p) {
    vec3 f = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
    f += dot(f, f.yzx+33.33);
    return fract((f.x+f.y)*f.z);
}
float noise(vec2 p) {
    vec2 i=floor(p), t=smoothstep(vec2(0.),vec2(1.),fract(p));
    return mix(mix(hash(i),hash(i+vec2(1,0)),t.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),t.x),t.y);
}
// Keep each expanding ripple within its cell. Move the impact on each cycle.
float ripple(vec2 p) {
    vec2 cell=floor(p);
    float clock=rain_time*1.95+hash(cell);
    float age=fract(clock);
    vec2 seed=cell+floor(clock);
    vec2 center=.26+.48*vec2(hash(seed),hash(seed+17.));
    float ring=abs(length(fract(p)-center)-age*.23);
    return (1.-smoothstep(.002,.022,ring))*(1.-age);
}
void vertex(){world=VERTEX;}
void fragment() {
    vec2 p=world.xz;
    vec3 roads=texture(cover,UV).rgb;
    float occlusion=texture(shade,UV).r;
    vec2 city_uv = (p-region.xy)/region.zw;
    vec4 outer=texture(regional_cover,city_uv);
    float edge = max(abs(UV.x-.5),abs(UV.y-.5));
    float blend = smoothstep(.46,.48,edge);
    roads=mix(roads,outer.rgb,blend);
    occlusion=mix(occlusion,1.-outer.a,blend);
    float border=smoothstep(.479,.51,max(abs(city_uv.x-.5),abs(city_uv.y-.5)));
    for(int i=0;i<4;i++) {
        vec2 uv=(p-sites[i].xy)/sites[i].zw;
        float edge_distance=max(abs(uv.x-.5),abs(uv.y-.5));
        if(edge_distance<.5) {
            vec2 offset=vec2(i%2,i/2);
            vec4 site=texture(site_cover,(uv+offset)*.5);
            float weight=1.-smoothstep(.462,.5,edge_distance);
            roads=mix(roads,site.rgb,weight);
            occlusion=mix(occlusion,1.-site.a,weight);
            border*=1.-weight;
        }
    }
    float river = smoothstep(.16,.32,outer.b)*(1.-smoothstep(.8,.98,outer.b));
    float paved=smoothstep(.13,.20,roads.r)*(1.-smoothstep(.31,.53,roads.r));
    float d=length(VERTEX);
    float stain=noise(p*.24)*.103+noise(p*.036)*.109+noise(p*.72)*.044-.14;
    vec3 dust=vec3(.637,.543,.452)+stain;
    vec3 grass=vec3(.438,.506,.264)+stain*1.45+monsoon*vec3(-.08,.03,.01);
    float square=1.-smoothstep(.86,1.04,length((p-vec2(28,-36))/vec2(158,123)));
    vec3 stone=mix(dust,vec3(.591,.416,.342)+stain,max(square,paved));
    vec2 block=p*mat2(vec2(.979,.203),vec2(-.203,.979))*vec2(2.6,5.2);
    block.x+=mod(floor(block.y),2.)*.5;
    float joint=min(abs(fract(block.x)-.5)*-2.+1.,abs(fract(block.y)-.5)*-2.+1.);
    float fade=1.-smoothstep(23.,79.,d);
    stone+=max(square,paved)*((hash(floor(block))-.5)*.107-.12*(1.-smoothstep(.012,.092,joint)))*fade;
    stone+=max(square,paved)*.05*(hash(floor(block*.29))-.5)*(1.-smoothstep(50.,136.,d));
    vec3 base=mix(stone,mix(vec3(.362,.347,.336),vec3(.5,.434,.38),square)+stain*.6,smoothstep(.24,.96,roads.r));
    base=mix(base,grass,roads.g);
    float rip=noise(p*vec2(1.,4.)+vec2(TIME*.44,TIME*.18));
    if (UV2.x > .5) {
        roads.b=1.;
        occlusion=0.;
        float wave=noise(p*vec2(.63,3.7)-vec2(TIME*.32,TIME*.41));
        NORMAL=normalize(NORMAL+vec3(rip-.5,wave-.5,0.)*.066);
    }
    vec3 water=mix(vec3(.17,.33,.29),vec3(.48,.61,.61),pow(1.-max(dot(NORMAL,VIEW),0.),3.));
    if (river>0. && UV2.x<.5) {
        float angle=(outer.g*2.-1.)*PI;
        vec2 flow=vec2(cos(angle),sin(angle));
        float current = noise(vec2(dot(p,flow)-TIME*(.7+monsoon),dot(p,vec2(-flow.y,flow.x)))*vec2(.7,3.));
        base=mix(base,vec3(.53,.465,.385)+stain,river);
        water=mix(water,vec3(.286,.308,.25)+.06*current,river);
        roads.b=smoothstep(.60-monsoon*.26,.73-monsoon*.26,outer.b);
    }
    base=mix(base,water+.10*rip+monsoon*vec3(.04,0.,-.025),roads.b);
    float coursing=min(1.,2.2*abs(fract(block.x*.34)-.5));
    base-=square*step(.88,roads.r)*fade*(.125*(1.-smoothstep(.01,.052,coursing)));
    base*=1.-.63*occlusion;
    vec3 hills=mix(vec3(.51,.53,.36),vec3(.27,.396,.347),smoothstep(18.,240.,world.y));
    hills+=.10*(noise(p*.006)-.5);
    base=mix(base,hills,border);
    base+=(hash(floor(p*148.))-.5)*.054*(1.-smoothstep(5.,50.,d));
    if(electricity>0. && edge<.5){
        EMISSION=base*vec3(1.25,.75,.32)*texture(streetlights,UV).r*electricity;
    }
    ALBEDO=base*(1.-monsoon*.12);
    ROUGHNESS=mix(.98,.29,roads.b)-monsoon*.13;
    SPECULAR=.12+roads.b*.29;
    if(monsoon>0. && fade>0.){
        float paving=max(square,smoothstep(.06,.17,roads.r))*(1.-roads.g)*(1.-roads.b)*(1.-river);
        float rough=noise(p*vec2(8.,14.))-.5;
        float low=noise(p*.64)-2.*stain+.16*rough+monsoon*.14;
        float puddle=paving*monsoon*fade*(.12+.88*smoothstep(.64,.78,low));
        float grazing=1.-max(dot(NORMAL,VIEW),0.);
        float sheen=puddle*(.09+.35*grazing*grazing+rough*.09);
        ALBEDO*=1.-.31*puddle;
        ROUGHNESS=mix(ROUGHNESS,.32+.13*rough,puddle);
        EMISSION+=wet_sky.rgb*sheen;
        if(electricity>0. && edge<.5 && puddle>0.){
            // Project the reflected view ray to the 4.6 m lamp plane on the 1 m light map.
            vec2 ray=(p-CAMERA_POSITION_WORLD.xz)*4.6/max(1.,CAMERA_POSITION_WORLD.y-world.y);
            vec2 lamp_uv=UV+(ray+1.6*vec2(rough,low-.6))/vec2(textureSize(streetlights,0));
            float glow=smoothstep(.59,.97,textureLod(streetlights,lamp_uv,0.).r);
            EMISSION+=vec3(.57,.29,.12)*glow*electricity*puddle;
        }
        if(d<25. && roads.b+puddle>0.){
            float rings=ripple(p*1.7)*(1.-smoothstep(8.,25.,d));
            EMISSION+=wet_sky.rgb*rings*(.53*roads.b*monsoon+.23*puddle);
        }
    }
}
