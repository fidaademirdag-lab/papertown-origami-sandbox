shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never, blend_add;
void fragment() {
	float incidence = max(dot(NORMAL, VIEW),0.0);
	float veil = smoothstep(0.0,.18,UV.y)*(1.0-smoothstep(.56,1.0,UV.y));
	ALBEDO = vec3(1.0,.86,.62);
	ALPHA = incidence * incidence * veil * .055;
}
