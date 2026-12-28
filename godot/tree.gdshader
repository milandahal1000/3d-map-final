shader_type spatial;
render_mode cull_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
void vertex(){
	vec3 right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 center = MODEL_MATRIX[3].xyz;
	float sway = .1*sin(TIME*1.8 + center.x)*max(0.,VERTEX.y/8.);
	VERTEX.xz = (inverse(mat3(MODEL_MATRIX)) * (right * (VERTEX.x+sway)*length(MODEL_MATRIX[0].xyz))).xz;
	NORMAL = vec3(0.,1.,0.);
}
void fragment(){
	vec4 leaf=texture(atlas,UV*.496+vec2(.002,.502));
	float trunk = float(UV.y>.47 && abs(UV.x-.5)<.018*(.55+UV.y));
	ALBEDO = mix(leaf.rgb*vec3(.49,.55,.49),vec3(.32,.22,.14),trunk);
	ALPHA = max(leaf.a,trunk);
	ALPHA_SCISSOR_THRESHOLD=.37;
}
