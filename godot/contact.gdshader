shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
void fragment() {
	vec2 d = (UV-.5)*2.;
	ALBEDO = vec3(.042,.039,.051);
	ALPHA = (1.-smoothstep(.1,1.,dot(d,d)))*.53;
}
