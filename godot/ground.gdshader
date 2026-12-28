shader_type spatial;
render_mode cull_disabled;
uniform vec4 core;
instance uniform float terrain_patch = 0.;
uniform float electricity = 0.;
uniform vec4 lamp_positions[7];
uniform int lamp_count = 0;
uniform sampler2D streetlights : filter_linear_mipmap, repeat_disable;
uniform sampler2DArray atlas : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 map_sizes[6];
uniform vec2 page_keys[60];
uniform vec4 region;
uniform vec4 bhaktapur;
uniform vec4 lalitpur;
uniform vec4 north;
uniform sampler2D street_detail : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 street_frame;
uniform sampler2D site_cover : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 sites[4];
uniform float monsoon = 0.0;
uniform float rain_time = 0.;
uniform vec4 wet_sky : source_color;
uniform sampler2D asphalt : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform float wave_scale = 0.;
varying vec3 world;

float hash(vec2 p) {
    vec3 f = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
    f += dot(f, f.yzx+33.33);
    return fract((f.x+f.y)*f.z);
}

// Mirror the nearby lamp across the local road height. The line to this
// virtual source meets the pavement closer to a low camera than to a high one.
float wet_lamps(vec3 eye, vec3 point, vec4 tar) {
    vec2 offset = point.xz - eye.xz;
    float travel = length(offset);
    float height = eye.y - point.y;
    if (travel < .2 || height <= .0) return 0.;
    vec2 forward = offset / travel;
    vec2 side = vec2(-forward.y, forward.x);
    float grain = hash(floor(point.xz * vec2(64., 47.))) - .5;
    vec2 slope = tar.rg - .5;
    float glint = 0.;
    for (int i = 0; i < lamp_count; i++) {
        vec4 lamp = lamp_positions[i];
        vec2 ray = lamp.xz - eye.xz;
        float along = dot(ray, forward);
        float above = lamp.y - point.y;
        if (along < travel || above <= .0 || above > 11.) continue;
        float ratio = height / (height + above);
        float center = along * ratio;
        float across = dot(ray, side) * ratio;
        float width = .09 + .027 * center;
        // Break up the reflected streak on the actual asphalt grain.
        float lateral = across / width + 3.6 * dot(slope, side) + 1.1 * grain;
        float vertical = (travel - center) / (.48 + .56 * center) + 2.8 * dot(slope, forward);
        float band = 1. / (1. + lateral * lateral + 1.65 * vertical * vertical);
        glint += lamp.w * band * band * smoothstep(0., 1.5, along - travel);
    }
    return glint;
}
float noise(vec2 p) {
    vec2 i=floor(p), t=smoothstep(vec2(0.),vec2(1.),fract(p));
    return mix(mix(hash(i),hash(i+vec2(1,0)),t.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),t.x),t.y);
}
// Saw cuts follow two local street grids. Anchor them in world metres so
// a change of terrain tile or detail level never moves a repair.
// Return the fill, seam, cover mask and cast iron brightness. The same
// coordinates drive the dry surface, normal attenuation and ponding.
vec4 resurfacing(vec2 p, vec4 tar, float grain, float weight, float footprint) {
    vec2 metres = mat2(vec2(.9487,.3162),vec2(-.3162,.9487)) * p;
    vec2 cell = floor(metres / 7.);
    float seed = hash(cell);
    if(seed > .56) return vec4(0.);
    vec2 offset = vec2(fract(19.*seed), fract(43.*seed)) - .5;
    vec2 q = metres - (cell+.5)*7. - offset*2.1;
    if (seed < .28) q = q.yx;
    vec2 size = vec2(.34 + .71 * fract(seed*23.), .88 + 1.34 * fract(seed*7.));
    vec2 cut = abs(q) - size;
    float edge = max(cut.x,cut.y) + .13*(tar.b-.5) + .077*grain;
    float seal = 1.-smoothstep(.012,.057,abs(edge));
    float fill = 1.-smoothstep(-.025,.015,edge);
    float metal = 0.;
    float iron = 0.;
    // Service covers only fit the broader trenches. Work in metres and
    // soften the rings and knurling at grazing angles.
    if (seed>.445 && size.x>.44 && max(abs(q.x),abs(q.y))<.48 && footprint<.14) {
        float r = length(q);
        float aa = clamp(.6*footprint,.002,.046);
        float rim = 1.-smoothstep(.363-aa,.363+aa,r);
        metal = rim*(1.-smoothstep(.065,.14,footprint));
        float small = 1.-smoothstep(.007,.031,footprint);
        float joint = 1.-smoothstep(.006,.01+aa,abs(r-.309));
        float bevel = 1.-smoothstep(.002,.012+aa,abs(r-.336));
        vec2 diamonds = abs(fract(vec2(q.x+q.y,q.x-q.y)*17.)-.5);
        float tread = smoothstep(.27,.42,max(diamonds.x,diamonds.y))*step(r,.269);
        float hole = length(vec2(abs(q.x)-.206,q.y));
        float eye = 1.-smoothstep(.016-aa,.016+aa,hole);
        float rust = .11*(tar.b-.5)+.09*grain;
        iron = .198 + rust + .085*bevel - .146*joint;
        iron += small*(.105*tread-.145*eye+.069*step(.277,r)*step(r,.288));
        seal = max(seal,(1.-smoothstep(.008,.025+aa,abs(r-.371)))*small);
    }
    return vec4(vec3(fill,seal,metal)*weight,iron);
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
// The extra eight pixels on each edge keep adjacent filtering continuous.
// Use the original gradients, since local texture coordinates wrap at seams.
vec3 map_page(int source, vec2 uv, out vec2 scale) {
    vec2 size = map_sizes[source];
    vec2 pixel = clamp(uv * size, vec2(.5), size - .5);
    vec2 cell = floor(pixel / 512.);
    vec2 ring = mod(cell, 3.);
    int i = source * 10 + 1 + int(ring.x + 3. * ring.y);
    if (page_keys[i] == cell) {
        scale = size / 528.;
        return vec3((pixel - cell * 512. + 8.) / 528., float(i));
    }
    scale = vec2(1.);
    return vec3(uv, float(source * 10));
}
vec4 land_data(int source, vec2 uv, vec4 gradient) {
    vec2 scale;
    vec3 sample_at = map_page(source, uv, scale);
    return textureGrad(atlas, sample_at, gradient.xy * scale, gradient.zw * scale);
}
#include "res://water.gdshaderinc"

#include "res://street_probe.gdshaderinc"
#include "res://valley_haze.gdshaderinc"

void vertex(){
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    if(terrain_patch>0.) UV=(world.xz-core.xy)/core.zw;
    if(terrain_patch>1.){
        float near_ring=1.-smoothstep(400.,870.,distance(world.xz,CAMERA_POSITION_WORLD.xz));
        VERTEX.y-=.75+150.*near_ring;
    }
    if(wave_scale>0.){
        VERTEX.y+=waves(world.xz).x*wave_scale;
        if(splash_on) VERTEX.y+=disturbance(world.xz);
    }
}
void fragment() {
    vec2 p=world.xz;
    // Keep derivatives valid across the atlas branches. In the inner city
    // only the two core layers contribute. Outside it we use the district map.
    vec4 dp=vec4(dFdx(p),dFdy(p));
    vec4 duv=vec4(dFdx(UV),dFdy(UV));
    float edge=max(abs(UV.x-.5),abs(UV.y-.5));
    float blend=smoothstep(.46,.48,edge);
    vec3 roads=vec3(0.);
    float occlusion=0.;
    if(blend<1.) {
        roads=land_data(4,UV,duv).rgb;
        occlusion=land_data(5,UV,duv).r;
    }
    bool east=false;
    bool south=false;
    bool northern=false;
    vec2 city_uv=vec2(0.);
    vec4 outer=vec4(0.);
    float border=0.;
    if(blend>0.) {
        east=p.x>=bhaktapur.x && p.x<bhaktapur.x+bhaktapur.z &&
             p.y>=bhaktapur.y && p.y<bhaktapur.y+bhaktapur.w;
        // District masks overlap at their edges. Preserve the original priority.
        if(!east) {
            city_uv=(p-lalitpur.xy)/lalitpur.zw;
            outer=land_data(2,city_uv,dp/lalitpur.zwzw);
            south=outer.a>.1;
            if(!south) {
                city_uv=(p-north.xy)/north.zw;
                outer=land_data(3,city_uv,dp/north.zwzw);
                northern=outer.a>.1;
            }
        }
        if(!south && !northern) {
            vec4 frame=east ? bhaktapur : region;
            city_uv=(p-frame.xy)/frame.zw;
            outer=land_data(east ? 1 : 0,city_uv,dp/frame.zwzw);
            border=smoothstep(.479,.51,max(abs(city_uv.x-.5),abs(city_uv.y-.5)));
        } else if(street_frame.z>0.) {
            vec2 uv=(p-street_frame.xy)/street_frame.z;
            float weight=1.-smoothstep(.41,.495,max(abs(uv.x-.5),abs(uv.y-.5)));
            float detail=textureGrad(street_detail,uv,dp.xy/street_frame.z,dp.zw/street_frame.z).r;
            outer.r=mix(outer.r,detail,weight);
        }
        roads=mix(roads,outer.rgb,blend);
        occlusion=mix(occlusion,1.-outer.a,blend);
    }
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
    float river = smoothstep(.16,.32,outer.b)*(1.-smoothstep(.8,.98,outer.b))*blend;
    float paved=smoothstep(.13,.20,roads.r)*(1.-smoothstep(.31,.53,roads.r));
    float d=length(VERTEX);
    float stain=noise(p*.24)*.103+noise(p*.036)*.109+noise(p*.72)*.044-.14;
    vec3 dust=vec3(.637,.543,.452)+stain;
    mat2 paving_axis=mat2(vec2(.979,.203),vec2(-.203,.979));
    vec4 surface=texture(relief,p*paving_axis*.25);
    float fade=1.-smoothstep(23.,79.,d);
    float grit=(surface.a-.5)*fade;
    vec3 grass=mix(vec3(.40,.46,.23),vec3(.31,.44,.20),monsoon)+stain*1.35+.29*grit;
    float square=1.-smoothstep(.86,1.04,length((p-vec2(28,-36))/vec2(158,123)));
    float paving=max(square,paved);
    vec3 stone=mix(dust+.21*grit,vec3(.591,.416,.342)+stain+.52*(surface.b-.78)*fade,paving);
    vec2 block=p*paving_axis*vec2(2.6,5.2);
    block.x+=mod(floor(block.y),2.)*.5;
    stone+=paving*.05*(hash(floor(block*.29))-.5)*(1.-smoothstep(50.,136.,d));
    float road=smoothstep(.24,.96,roads.r);
    vec3 base=mix(stone,mix(vec3(.362,.347,.336),vec3(.5,.434,.38),square)+stain*.6+.16*grit,road);
    if(fade>0. && roads.g<.95) {
        // Staggered stone courses on historic pedestrian approaches.
        vec2 slab=p*paving_axis*vec2(1.95,3.75);
        slab.x+=.5*mod(floor(slab.y),2.);
        vec2 bevel=abs(fract(slab)-.5);
        float joint=smoothstep(.448,.498,max(bevel.x,bevel.y));
        vec3 sandstone=mix(vec3(.68,.465,.328),vec3(.562,.483,.413),hash(floor(slab)));
        sandstone*=1.+.74*stain+.34*grit-.26*joint;
        base=mix(base,sandstone,paving*.74*fade);
    }
    // World-aligned data remains continuous across streamed patches. The second,
    // coarser sample breaks up the eight metre repeat and varies the tar colour.
    float tarmac=road*(1.-square)*(1.-roads.g)*fade;
    vec4 tar=texture(asphalt,p*.125);
    float repair=texture(asphalt,p.yx*vec2(-.041,.041)).a-.5;
    base+=tarmac*(.32*(tar.b-.51)-.16*repair-.037-.10*grit);
    vec4 patching=vec4(0.);
    if(tarmac>.01 && wave_scale==0. && roads.b<.1 && river==0.) {
        patching=resurfacing(p,tar,grit,tarmac,max(length(dp.xy),length(dp.zw)));
        vec3 fresh=vec3(.245,.241,.237)+.26*(tar.b-.5)+.48*stain-.12*repair;
        base=mix(base,fresh,.77*patching.x)*(1.-.37*patching.y);
        // Only use the iron on fully paved ground. Leave green edges,
        // footpaths, wet channels and the historic square untouched.
        patching.z*=smoothstep(.84,.98,roads.r)*(1.-smoothstep(.0,.06,roads.g));
        base=mix(base,vec3(1.04,.99,.935)*patching.w,patching.z);
        // Silt gathers in the worn shoulder, just inside the paved edge.
        float shoulder=(1.-smoothstep(.66,1.,roads.r))*tarmac;
        base+=vec3(.155,.114,.075)*shoulder*(1.+grit);
    }
    base=mix(base,grass,roads.g);
    vec2 bump=paving_axis*(surface.rg-.5)*fade*paving*(1.-road)*(1.-roads.g);
    bump+=(tar.rg-.5)*tarmac*(.76-.28*patching.x)*(1.-.89*patching.z);
    NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(bump.x,0.,bump.y));
    if(wave_scale>0.){
        roads=vec3(0.,0.,1.);
        occlusion=0.;
        river=0.;
    } else if(river>0.){
        float wet_edge=smoothstep(.39,.65,outer.b+monsoon*.23+grit*.09);
        base=mix(base,vec3(.53,.465,.385)+stain+.32*grit-.105*wet_edge,river);
        roads.b=smoothstep(.60-monsoon*.26,.73-monsoon*.26,outer.b+grit*.038);
    }
    float coursing=min(1.,2.2*abs(fract(block.x*.34)-.5));
    base-=square*step(.88,roads.r)*fade*(.125*(1.-smoothstep(.01,.052,coursing)));
    base*=1.-.63*occlusion;
    // Contours follow the same elevation cache on both terrain meshes.
    // Keep the old map masks in charge of roads, planted areas and water.
    float wild=(1.-smoothstep(.02,.14,roads.r))*(1.-step(.12,roads.b))*(1.-roads.g);
    float rural=0.;
    if(south || northern) {
        rural=northern ? smoothstep(7200.,13000.,length(p-vec2(2800.,0.))) : smoothstep(5100.,11500.,p.y);
    }
    float highland=smoothstep(48.,188.,world.y);
    float country=max(border,wild*max(rural,highland));
    if(country>.001 && wave_scale==0.){
        float grade=1.-abs(dot(NORMAL,mat3(VIEW_MATRIX)[1]));
        float grove=noise(p*.0041);
        float rows=noise(p*.021+vec2(2.,-9.));
        float patch=smoothstep(.24,.76,.68*grove+.32*rows);
        float forest=smoothstep(.007,.060,grade+.049*(grove-.51)+.052*smoothstep(290.,670.,world.y));
        vec3 trees=mix(vec3(.14,.263,.222),vec3(.306,.421,.243),rows);
        vec3 fields=mix(vec3(.36,.448,.209),vec3(.657,.546,.312),patch);
        // Suppress narrow terraces when their projected width falls below a pixel.
        float contour=fract(world.y*.104+.23*grove);
        float shelf=(1.-smoothstep(.05,.19,contour))*(1.-smoothstep(950.,3600.,d));
        fields*=1.-.27*shelf;
        vec3 hills=mix(fields,trees,forest);
        hills=mix(hills,vec3(.424,.409,.348),smoothstep(.165,.34,grade));
        hills*=.78+.24*grove+.10*rows;
        // Cool the high slopes gradually as the view crosses more of the valley.
        float far_slope=smoothstep(1800.,9700.,d)*highland;
        hills=mix(hills,hills*vec3(.56,.78,1.)+vec3(.0,.012,.084),far_slope);
        base=mix(base,hills+stain*.52+.15*grit,country);
    }
    base+=(hash(floor(p*148.))-.5)*.054*(1.-smoothstep(5.,50.,d));
    if(electricity>0. && edge<.5){
        EMISSION=base*vec3(1.25,.75,.32)*texture(streetlights,UV).r*electricity;
    }
    ALBEDO=base*(1.-monsoon*.12);
    ROUGHNESS=mix(.98-tarmac*(.12+.31*tar.a),.29,roads.b)-monsoon*.13-.11*patching.x-.087*patching.y;
    ROUGHNESS=mix(ROUGHNESS,.47-.25*monsoon,patching.z);
    SPECULAR=.12+roads.b*.29+.33*patching.z;
    METALLIC=.66*patching.z;
    if(roads.b>.01){
        vec2 slope=waves(p).yz*(wave_scale>0. ? wave_scale : 1.);
        float current=.5;
        if(d<85.){
            vec2 fine;
            if(river>0.){
                vec2 flow=flow_at(northern ? 3 : (south ? 2 : (east ? 1 : 0)), city_uv);
                // Crossfade two short trips downstream so the texture never stretches at bends.
                float phase=fract(nature_time*.5+.19*noise(p*.09));
                vec2 drift=flow*(.65+1.25*monsoon)*2.;
                vec3 a=stream(p-drift*(phase-.5),flow);
                vec3 b=stream(p-drift*(fract(phase+.5)-.5)+vec2(8.,-7.),flow);
                vec3 ripples=mix(a,b,smoothstep(0.,1.,abs(phase*2.-1.)));
                fine=ripples.xy;
                current=mix(.5,ripples.z,fade*smoothstep(0.,.5,length(flow)));
            } else {
                fine=vec2(noise(p*4.7-vec2(nature_time,0.)),noise(p*8.3+vec2(0.,nature_time*1.7)))-.5;
            }
            slope+=fine*(.033+.044*monsoon+.047*river)*(1.-smoothstep(9.,85.,d));
            if(monsoon>0.) slope+=drop_slope(p*1.7)*.16*monsoon*fade;
        }
        if(splash_on && distance(p,splash_origin+splash_size*.5)<splash_size*.72){
            vec2 h=vec2(.18,0.);
            slope+=vec2(disturbance(p+h)-disturbance(p-h),disturbance(p+h.yx)-disturbance(p-h.yx))/.36;
        }
        vec3 tilt=mat3(VIEW_MATRIX)*vec3(-slope.x,0.,-slope.y);
        vec3 normal=normalize(mix(mat3(VIEW_MATRIX)[1],NORMAL,.6*river)+tilt);
        NORMAL=normalize(mix(NORMAL,normal,roads.b));
        float grazing=1.-clamp(dot(normal,VIEW),0.,1.);
        float fresnel=(.20+.68*pow(grazing,4.))*(1.-river*.32);
        vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,normal);
        vec3 reflected=mix(wet_sky.rgb,sky_high,sqrt(max(0.,ray.y)));
        vec2 uv=vec2(SCREEN_UV.x,1.-SCREEN_UV.y)+vec2(tilt.x*.30,tilt.z*.64+tilt.y*.22);
        float fringe=max(abs(uv.x-.5),abs(uv.y-.5));
        float weight=(1.-smoothstep(.45,.50,fringe))*(1.-smoothstep(.8,4.,abs(world.y-mirror_level)));
        reflected=mix(reflected,texture(reflection,uv).rgb,weight);
        vec3 pool=vec3(.115,.28,.228)+.045*stain;
        if(wave_scale>0. && wave_scale<.5) pool=vec3(.24,.27,.13)+stain*.37;
        vec3 silt=vec3(.245,.241,.192)+.11*(current-.45)+monsoon*vec3(.058,.006,-.022);
        vec3 tint=mix(pool,silt,river);
        float froth=smoothstep(.66,.90,current+.32*dot(slope,vec2(1.)));
        tint+=river*(.18+.14*monsoon)*froth;
        ALBEDO=mix(ALBEDO,tint*(1.-fresnel),roads.b);
        EMISSION=mix(EMISSION,reflected*fresnel,roads.b);
        ROUGHNESS=mix(ROUGHNESS,.215+river*.19+monsoon*.06,roads.b);
    }
    if(monsoon>0. && fade>0.){
        float wettable=max(square,smoothstep(.06,.17,roads.r))*(1.-roads.g)*(1.-roads.b)*(1.-river);
        float rough=tar.b-.5;
        float low=tar.a+repair*.62-1.65*stain+.16*rough+monsoon*.14+.17*patching.y-.071*patching.x-.21*patching.z;
        float puddle=wettable*monsoon*fade*(.12+.88*smoothstep(.64,.78,low));
        float grazing=1.-max(dot(NORMAL,VIEW),0.);
        float sheen=puddle*(.09+.35*grazing*grazing+rough*.09);
        ALBEDO*=1.-.31*puddle;
        ROUGHNESS=mix(ROUGHNESS,.32+.13*rough,puddle);
        vec3 mirrored=wet_sky.rgb;
        if(probe_enabled && puddle>.0) {
            vec3 normal=normalize(mix(mat3(VIEW_MATRIX)[1], NORMAL, .28));
            vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,normal);
            vec3 image=street_radiance(ray,1.25+1.5*(1.-puddle),CAMERA_POSITION_WORLD);
            mirrored=mix(mirrored,image,.88);
            sheen*=1.44;
        }
        EMISSION+=mirrored*sheen;
        if(lamp_count>0 && electricity>0. && tarmac>.01 && puddle>0.) {
            float glint=wet_lamps(CAMERA_POSITION_WORLD,world,tar);
            EMISSION+=vec3(1.,.49,.16)*glint*electricity*(.27*monsoon+puddle)*tarmac;
        }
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
    valley_haze(world.y,d,monsoon,ALBEDO,EMISSION);
}
