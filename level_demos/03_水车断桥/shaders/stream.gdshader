shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform vec4 water_color : source_color = vec4(.23,.57,.64,1.);
varying vec3 wp;
void vertex() {
	wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec2 p = wp.xz;
	float wave = sin(p.x*2.8+p.y*4.+TIME*.8)*.3 + sin(p.y*8.1-p.x*1.26+TIME*.62)*.28 + sin(p.y*14.+p.x*.92+TIME)*.22;
	float slope = smoothstep(.53,.74,wave);
	vec3 n=normalize(NORMAL+vec3(.021*wave,.033*sin(p.x+TIME),.03*cos(p.y+TIME)));
	float rim=pow(1.-max(0.,dot(n,VIEW)),3.);
	ALBEDO=water_color.rgb*(.86+wave*.12)+vec3(.07,.19,.20)*(slope+rim*.68);
	NORMAL=n;
	ROUGHNESS=.3+wave*.12;
	SPECULAR=.34;
}
