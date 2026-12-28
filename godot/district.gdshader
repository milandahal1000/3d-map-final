shader_type spatial;
render_mode cull_disabled;
uniform sampler2D shade : filter_linear, repeat_disable;
uniform float baked = 1.;
uniform sampler2D asphalt : filter_linear_mipmap, repeat_enable;
uniform sampler2D brick : filter_linear_mipmap, repeat_enable;
uniform sampler2D boards : source_color, filter_linear_mipmap;
uniform float night = 0.;
global uniform float rainfall_strength;
varying vec3 position_ws;
varying flat float surface;
varying flat float seed;
float rand(vec2 p) {
	return fract(52.982 * fract(dot(p, vec2(.06711,.00584))));
}
void vertex(){
	NORMAL = vec3(0.,1.,0.);
	position_ws = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	surface = UV2.x;
	seed = UV2.y;
}
void fragment(){
	vec3 normal = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(normal,VIEW)<0. ? -normal : normal;
	vec2 p = position_ws.xz;
	float wet = rainfall_strength;
	float kind = floor(surface+.5);
	vec3 c;
	float rough = .87;
	float glow = 0.;
	float dist = length(VERTEX);
	if(kind==4.){
		float id = fract(seed*.618034);
		float floors = -UV.y/3.14;
		vec2 panel = vec2(UV.x/2.32, floors);
		vec2 q = fract(panel);
		float detail = 1.-smoothstep(55.,160.,dist);
		float age = rand(floor(panel)+seed);
		vec3 wall = mix(vec3(.73,.58,.49),vec3(.91,.83,.65),fract(seed*.13));
		if (id<.31) wall = vec3(.63,.32,.23);
		if (id>.72) wall = mix(vec3(.45,.61,.58),vec3(.86,.70,.57),age*.1+fract(id*16.)*.83);
		vec3 mason = texture(brick,UV/3.2).rgb;
		c = wall*(.77+.33*mason.r);
		if (id<.31) {
			vec2 bond = vec2(UV.x*4.1+step(.5,fract(UV.y*5.5))*.5,UV.y*11.);
			c *= 1.-detail*.16*float(fract(bond.x)<.043 || fract(bond.y)<.062);
		}
		float lintel = smoothstep(.02,.08,q.y);
		c *= .6+.4*lintel;
		if(q.y<.036) c = wall*1.11;
		if(q.x>.165 && q.x<.835 && q.y>.20 && q.y<.788){
			vec2 glass = abs(q-.5);
			vec3 frame = id<.31 ? vec3(.24,.12,.068) : vec3(.24,.25,.22);
			vec3 pane = mix(vec3(.105,.18,.22),vec3(.32,.45,.54),age*.54+(1.-q.y)*.39);
			if(age>.56 && night>.05){
				pane += night*vec3(.69,.43,.17);
				glow = night*.92;
			}
			float border = float(glass.x>.302||glass.y>.26||glass.x<.014||abs(q.y-.356)<.014);
			c = mix(pane,frame,border*detail);
			rough = .24;
			glow *= 1.-border;
		}
		if(q.y>.78 && q.y<.83 && q.x>.12 && q.x<.88) c *= .57;
		if(id>.35 && dist<72.){
			float storey = fract(floors);
			float row = floor(floors);
			float floor_id = floor(seed/2048.);
			if(row==floor_id-1. && storey>.03 && storey<.35){
				float sign_id = mod(floor(seed)+floor(UV.x/4.64),24.);
				vec2 atlas = vec2(mod(sign_id,4.),floor(sign_id/4.));
				c = texture(boards,(atlas+vec2(fract(UV.x/4.64),(storey-.03)/.32))/vec2(4.,6.)).rgb;
				glow = .22+night*.45;
			}
		}
		c *= mix(.76,1.,smoothstep(0.,.26,q.y));
	}else if(kind==1.){
		vec3 grain = texture(asphalt,p*.17).rgb;
		float patch = texture(asphalt,p*.034).b;
		c = vec3(.258,.266,.285)*(.48+grain.r*.87+patch*.24);
		float w = abs(seed);
		float shoulder = (1.-abs(UV.y))*w*.5;
		bool stripe = w>=5.4 && (shoulder>.19 && shoulder<.29);
		if(w>=5.6 && abs(UV.y)*w<.145 && fract(UV.x/5.)<.53) stripe=true;
		if(stripe) c = mix(c,vec3(.92,.89,.73),.61+grain.r*.3);
		rough = mix(.88,.15+grain.g*.16,wet);
		float grazing = pow(1.-max(0.,dot(NORMAL,VIEW)),3.);
		c = mix(c,c*.51+vec3(.13,.16,.18)*grazing*smoothstep(.13,.56,patch),wet);
		if(dist<45.){
			// Paired steel covers, set into occasional repaired sections.
			vec2 cover = mod(p,vec2(31.,24.))-vec2(15.,12.);
			if(length(cover)<.34) c = vec3(.11+.07*step(.52,fract((p.x+p.y)*15.)));
		}
	}else if(kind==2.||kind==7.){
		vec2 tile = fract(p*vec2(1.75,2.6));
		c = vec3(.62,.576,.506)*(.72+.24*texture(asphalt,p*.22).r);
		if(min(tile.x,tile.y)<.044) c*=.76;
		if(kind==7.){
			c *= .71;
			if(abs(UV.y)>.936 || fract(UV.x/5.33)<.022) c=vec3(.94,.68,.22);
		}
	}else if(kind==3.){
		c=vec3(.19,.37,.414)+texture(asphalt,p*.11+TIME*.02).rrr*.1;
		rough=.1;
	}else if(kind==5.){
		c=mix(vec3(.4,.39,.35),vec3(.68,.53,.45),fract(seed*.41));
	}else{
		float grass=texture(asphalt,p*.044).r;
		c = mix(vec3(.31,.37,.2),vec3(.57,.517,.38),grass);
		if(kind==6.) c=vec3(.29,.43,.20)*(.78+grass*.43);
	}
	if(kind!=4. && kind!=5.){
		float shadow = texture(shade,(p+vec2(3200.,5200.))/10240.).r;
		c *= 1.-shadow*baked*.78;
	}
	ALBEDO = c;
	EMISSION = c*glow;
	ROUGHNESS = rough;
}
