shader_type spatial;
global uniform float rainfall_strength;
varying vec3 offset;
varying float seed;

float hash(vec2 p){
    vec3 f=fract(vec3(p.xyx)*.1031);
    f+=dot(f,f.yzx+33.33);
    return fract((f.x+f.y)*f.z);
}
float noise(vec2 p){
    vec2 i=floor(p),f=smoothstep(0.,1.,fract(p));
    return mix(mix(hash(i), hash(i+vec2(1.,0.)),f.x),
               mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}
void vertex(){
    vec3 center=MODEL_MATRIX[3].xyz;
    seed=hash(center.xz);
    // Flatten and bevel each cobble differently, leaving the bottom below the terrain.
    VERTEX*=.89+.18*hash(floor(VERTEX.xz*2.+VERTEX.y)+seed*17.);
    VERTEX.y=min(VERTEX.y,.66+.23*seed+.16*VERTEX.x);
    VERTEX.x+=VERTEX.y*(seed-.5)*.44;
    VERTEX.y-=1.05*smoothstep(77.,116.,distance(center,CAMERA_POSITION_WORLD));
    offset=VERTEX;
}
void fragment(){
    vec2 p=offset.xz+vec2(.43,.63)*offset.y+seed*107.;
    float mottling=noise(p*3.5);
    float grit=noise(p*21.)-.5;
    float fade=1.-smoothstep(4.,17.,length(VERTEX));
    vec3 stone=mix(vec3(.33,.335,.34),vec3(.64,.563,.46),seed);
    stone+=.17*(mottling-.5)+fade*(.14*grit+.15*(hash(floor(p*125.))-.5));
    // Faint mineral seams slant through the rock.
    float band=abs(offset.y+offset.x*.51+.32*mottling-.41+grit*.068);
    stone+=fade*.116*(1.-smoothstep(.002,.04,band))*step(.65,seed);
    float wet=mix(1.-smoothstep(.04,.37,offset.y),1.,rainfall_strength);
    ALBEDO=stone*(.55+.45*smoothstep(.02,.61,offset.y))*(1.-.26*wet);
    vec3 face=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
    NORMAL=normalize(mix(NORMAL,face*sign(dot(NORMAL,face)),.47));
    ROUGHNESS=mix(.91,.29,wet);
    SPECULAR=.22+.26*wet;
}
