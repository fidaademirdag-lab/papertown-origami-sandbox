shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never, blend_add;
void fragment(){
	float edge = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0),1.7);
	float fade = smoothstep(0.01,0.30,UV.y);
	ALBEDO=vec3(1.0,0.73,0.36);
	ALPHA=fade*edge*(0.17 + 0.20*UV.y);
}
