shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

// Low-cost light spill baked into the shop sockets, independent of shadow maps.
void fragment() {
	vec2 p = (UV-.5)*2.;
	float attenuation = max(0., 1.-dot(p,p));
	ALBEDO = vec3(.99,.45,.12);
	ALPHA = .245 * attenuation * attenuation;
}
