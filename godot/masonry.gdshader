shader_type spatial;
global uniform float rainfall_strength;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;

void fragment(){
    // The landmark models store linear tints and two metres per UV repeat.
    vec3 tint=1.055*pow(COLOR.rgb,vec3(1./2.4))-.055;
    vec4 stone=texture(relief,UV*.5);
    float wet=rainfall_strength*(.78+.22*stone.a);
    ALBEDO=tint*(.15+.84*stone.b)*(1.-.24*wet);
    // Derive relief from the visible surface, including stretched and curved stone faces.
    vec3 dx=dFdx(VERTEX), dy=dFdy(VERTEX);
    vec3 u=cross(dy,NORMAL), v=cross(NORMAL,dx);
    float depth=stone.b*.008;
    float det=dot(dx,u);
    NORMAL=normalize(max(abs(det),1e-9)*NORMAL-sign(det)*(u*dFdx(depth)+v*dFdy(depth)));
    ROUGHNESS=mix(.89,.35,wet);
    SPECULAR=.2+.22*wet;
}
