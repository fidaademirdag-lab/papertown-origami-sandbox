shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never, blend_add;
void fragment() {
	float falloff = pow(max(dot(NORMAL, VIEW),0.),2.2);
	float d = smoothstep(0.,.08,UV.y);
	float shimmer = .91+.09*sin(UV.y*3.14+TIME*.37);
	ALBEDO = vec3(1.,.70,.32);
	ALPHA = falloff*d*(.047+.022*UV.y)*shimmer;
}
