shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec4 mist_color : source_color = vec4(0.05, 0.04, 0.09, 0.72);
uniform float opacity_mul : hint_range(0.0, 1.0) = 1.0;
uniform float time_offset = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	// Camera-facing soft ink-mist billboard
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0],
		INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]
	);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
}

void fragment() {
	vec2 uv_c = UV * 2.0 - 1.0;
	float r = length(uv_c);
	float radial = smoothstep(1.0, 0.12, r);
	float t = TIME * 0.28 + time_offset;
	float n = noise2(UV * 3.4 + vec2(t, -t * 0.6)) * 0.62 + noise2(UV * 6.8 - vec2(t * 0.8, t * 0.5)) * 0.38;
	float wisp = smoothstep(0.24, 0.82, radial * (0.58 + 0.72 * n));
	ALBEDO = mix(mist_color.rgb, vec3(0.14, 0.11, 0.22), n * 0.45);
	ALPHA = wisp * mist_color.a * opacity_mul;
}
