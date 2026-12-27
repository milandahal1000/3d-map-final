shader_type spatial;
render_mode cull_disabled;
#include "res://tiles.gdshaderinc"
uniform float electricity = 0.;
uniform bool contemporary = false;
uniform float monsoon = 0.;
uniform sampler2D masonry : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D streetlights : filter_linear_mipmap, repeat_disable;
uniform sampler2D shop_signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 core;
varying vec3 world;
varying vec2 roof_uv;
varying vec2 wall_uv;
#include "res://street_probe.gdshaderinc"

void vertex(){
    world=VERTEX;
    roof_uv=UV;
    // Metres along each wall. Brick size is independent of the window count.
    wall_uv=vec2(dot(VERTEX,cross(NORMAL,vec3(0.,1.,0.))),VERTEX.y)/3.2;
    if (UV2.x==5. || UV2.x==-3.) {
        // Project onto the slope so courses stay parallel on tapered tiers.
        vec3 across=normalize(cross(NORMAL,vec3(0.,1.,0.)));
        roof_uv=vec2(dot(VERTEX,across),dot(VERTEX,cross(across,NORMAL)));
    }
}
void fragment(){
    float kind=round(UV2.x);
    bool projecting=kind==-7.;
    if(projecting) kind=2.;
    bool clay_roof=kind==5. || kind==-5. || kind==-3.;
    float d=length(VERTEX);
    vec3 c=COLOR.rgb;
    bool glass=false;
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
        // Keep the framing consistent across a house, with different interiors in each bay.
        float id=floor(COLOR.a*255.+.5);
        float layout=fract(id*.618034);
        float paint=fract(id*.414214);
        float bay=hash(floor(UV)+vec2(id,-id));
        float f=v.y;
        bool modern=kind==2.;
        bool balcony=modern && (projecting || layout<.31) && UV.y>=1.;
        bool gallery=wood && UV.y>=1. && UV.y<3. && layout>.3;
        vec3 dark=wood?vec3(.162,.084,.056):vec3(.146,.158,.163);
        vec3 trim=mix(COLOR.rgb*.54,vec3(.98,.925,.807),step(.38,paint));
        vec4 surface=texture(masonry,wall_uv+vec2(paint,layout));
        bool exposed_brick=false;
        if(wood || blank){
            // Shared walls remain windowless above a lower neighbour.
            if(blank) c=mix(vec3(.58,.32,.225),c,.23);
            c*=1.+fine*((surface.b-.50)*vec3(.71,.91,1.04)+.4*(surface.a-.5));
            if(blank && (f>.94 || p.x>.47)) c=mix(COLOR.rgb,vec3(.54,.49,.43),.78);
            else if(gallery && p.y>.38) c=dark*(1.17+.57*fine*step(abs(p.y-.401),.011));
            else if(wood && (f>.94 || f<.036)) c=dark;
            else exposed_brick=true;
        }else{
            c*=tile_tint(UV,COLOR.a,0.,palace?.23:.44);
            c*=1.+(surface.a-.5)*fine*(palace?.34:.68);
            if(modern){
                c*=mix(vec3(.82,1.,1.03),vec3(1.03,.90,.80),paint);
                if(balcony && !projecting) c*=.50+.34*(1.-f);
                if(f>.925 || f<.03 || (layout<.55 && p.x>.455)) c=trim;
                else if(f>.855) c*=.78;
            }
            if(palace && (p.x>.397 || f<.11 || f>.91)) c=vec3(.99,.935,.794);
        }
        if(!blank && UV.y>=0.){
            bool shop=UV.y<1. && UV2.y>.5;
            if(shop && p.x<.448 && f<.875){
                exposed_brick=false;
                c=dark;
                if(f>.72){
                    float index=floor(bay*23.98);
                    vec2 board=vec2(mod(index,4.),floor(index/4.));
                    vec2 st=vec2((v.x-.052)/.896,1.-(f-.72)/.155);
                    c=texture(shop_signs,(board+clamp(st,vec2(.012,.018),vec2(.988,.982)))/vec2(4.,6.)).rgb;
                    EMISSION=c*electricity*(contemporary ? 1.04 : .54);
                }else if(p.x<.395 && f<.689){
                    if(bay<.34){
                        c=mix(vec3(.18,.27,.255),vec3(.52,.416,.36),bay*3.)*(.86+.13*cos(230.*f));
                    }else{
                        // View-dependent recess behind the outer door jambs.
                        vec2 inside=vec2(v.x+.078*dot(VIEW,vec3(NORMAL.z,0.,-NORMAL.x)),f);
                        vec2 shelf=inside*vec2(12.,7.);
                        float packet=hash(floor(shelf)+id);
                        vec3 goods=mix(vec3(.65,.237,.102),vec3(.847,.639,.214),packet);
                        if(packet<.34) goods=vec3(.134,.371,.342);
                        float stocked=step(.145,fract(shelf.y))*step(.17,fract(shelf.x));
                        stocked*=step(.18,abs(inside.x-.5))*step(.08,f)*step(f,.58);
                        c=mix(dark*.46,goods,stocked);
                        if(f>.622 && f<.642) c=vec3(.99,.89,.66);
                        EMISSION=c*vec3(1.25,.82,.42)*(.17+electricity*1.52);
                    }
                }
            } else if(!shop){
                float half_w=wood?(gallery?.405:.215+.085*paint):.258;
                if(modern) half_w=projecting || layout<.55?.325:(layout<.8?.172:.265);
                bool door=UV.y<1. && floor(UV.x)==0.;
                float bottom=door?0.:(balcony?.105:(gallery?.215:.255+.10*paint));
                float top=palace?.62+sqrt(max(0.,.0625-p.x*p.x)):.794;
                float panes=wood?(gallery?5.:3.):(half_w>.30?3.:2.);
                if(p.x<half_w+.042 && f>bottom-.038 && f<top+.041){
                    exposed_brick=false;
                    c=modern && paint>.68?trim:dark;
                    if(p.x<half_w && f>bottom && f<top) {
                        float pane=(v.x-.5)/(2.*half_w)+.5;
                        float joint=abs(fract(pane*panes)-.5);
                        bool frame=joint>.46 || abs(f-(top-.14))<.014;
                        c=mix(dark,vec3(.33,.19,.12),bay);
                        if(!wood && !door){
                            c=mix(vec3(.077,.12,.146),vec3(.32,.43,.48),bay);
                            glass=!frame;
                            c*=.74+.42*f;
                            if(bay>.77 && p.x>half_w*.49) c=mix(c,vec3(.79,.67,.50),.56);
                        }
                        c*=.66+.34*smoothstep(0.,.074,top-f);
                        if(frame)c=dark*.6;
                        float lattice=wood?fine*step(.61,fract(v.x*21.))*step(.61,fract(f*24.)):0.;
                        c*=1.-.46*lattice;
                        if(electricity>0. && !frame && !door && bay>.68){
                            vec3 lamp=mix(vec3(.93,.52,.21),vec3(.88,.77,.55),step(.94,bay));
                            EMISSION=lamp*electricity*(.42+.72*f)*(1.-.88*lattice);
                        }
                    }
                }
                if(p.x<half_w+.081 && (abs(f-top-.054)<.022 || abs(f-bottom+.045)<.02)){
                    exposed_brick=false;
                    c=wood?dark:trim;
                }
                if(balcony && !projecting && f<.388){
                    if(f<.12) c=trim*.84;
                    else if(f>.36 || abs(f-.234)<.008 || fract(v.x*9.)<.115*fine) c=dark;
                    else c*=.8;
                    EMISSION=vec3(0.);
                }
            }
        }
        if(fine>0.){
            if(exposed_brick){
                vec3 up=mat3(VIEW_MATRIX)[1];
                vec2 slope=(surface.rg-.5)*.86*fine;
                NORMAL=normalize(NORMAL+cross(NORMAL,up)*slope.x+up*slope.y);
            }
            float aging=-.18*(1.-smoothstep(.0,.39,UV.y));
            c*=1.+aging*fine*(contemporary?.63:1.);
            if(wood && !blank && f>.84 && f<.9){
                c*=.79+.18*step(.39,fract(v.x*21.));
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
    if(glass && probe_enabled && fine>0.) {
        vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
        float grazing=1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.);
        float film=(.21+.37*grazing*grazing+.07*monsoon)*fine;
        ALBEDO*=1.-1.12*film;
        EMISSION+=street_radiance(ray,1.25+1.8*(1.-fine),CAMERA_POSITION_WORLD)*film;
        ROUGHNESS=mix(ROUGHNESS,.21,fine);
        SPECULAR=mix(SPECULAR,.42,fine);
    }
}
