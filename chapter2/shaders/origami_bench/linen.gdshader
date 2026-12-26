shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Clean matte thick stone-lavender paperboard pad (无绿垫/无繁杂刻度，衬托纸张剪影)
varying vec3 local;
void vertex() { local = VERTEX; }

float stroke(float dist, float radius, float aa) {
	return 1.0 - smoothstep(max(0.0, radius - aa * 0.5), radius + aa * 0.6, abs(dist));
}
float speckle(vec2 v) {
	vec3 p = fract(vec3(v.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}
void fragment() {
	vec2 p = local.xz;
	vec2 q = abs(p);
	vec2 edge = vec2(0.620, 0.560) - q;
	float margin = min(edge.x, edge.y);
	float aa = max(0.00035, max(fwidth(p.x), fwidth(p.y)));
	float noise = speckle(floor(p * 640.0));
	float broad = speckle(floor(p * 110.0));
	// Soft matte warm-dove lavender thick paperboard so ivory/apricot/kraft origami sheets read crisply
	vec3 board = vec3(0.41, 0.395, 0.445) * (0.96 + 0.06 * noise + 0.03 * broad);
	// Subtle recessed bevel border + whisper-thin blind-embossed margin & center registration cross
	float frame = stroke(margin - 0.028, 0.00065, aa);
	float center_mark = 0.0;
	if (length(p) < 0.018) {
		center_mark = max(stroke(p.x, 0.00045, aa), stroke(p.y, 0.00045, aa)) * 0.42;
	}
	float edge_shade = 1.0 - 0.12 * (1.0 - smoothstep(0.001, 0.007, margin));
	vec3 line_tint = vec3(0.62, 0.60, 0.65);
	ALBEDO = mix(board * edge_shade, line_tint, clamp(0.36 * frame + center_mark, 0.0, 0.60));
	ROUGHNESS = 0.93;
	SPECULAR = 0.10;
	NORMAL_MAP = vec3(0.5 + 0.055 * (noise - 0.5), 0.5 + 0.045 * (broad - 0.5), 1.0);
}
