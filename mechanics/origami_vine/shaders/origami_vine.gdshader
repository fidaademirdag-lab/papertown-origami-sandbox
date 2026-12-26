shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 paper_color : source_color = vec4(0.18, 0.15, 0.24, 1.0);
uniform vec4 back_paper_color : source_color = vec4(0.28, 0.24, 0.35, 1.0);
uniform vec4 crease_highlight_color : source_color = vec4(0.72, 0.67, 0.80, 1.0);
uniform vec4 valley_shadow_color : source_color = vec4(0.06, 0.05, 0.10, 1.0);
uniform vec4 lit_reaction_color : source_color = vec4(1.0, 0.80, 0.40, 1.0);
uniform vec4 backlight_tint : source_color = vec4(0.45, 0.36, 0.62, 1.0);

uniform float fiber_scale : hint_range(16.0, 140.0) = 68.0;
uniform float grain_strength : hint_range(0.0, 0.30) = 0.075;
uniform float bump_strength : hint_range(0.0, 0.40) = 0.075;
uniform float crease_highlight_strength : hint_range(0.0, 1.0) = 0.48;
uniform float valley_ao_strength : hint_range(0.0, 1.0) = 0.48;
uniform float backlight_strength : hint_range(0.0, 1.0) = 0.20;

// Real-time interactive reactivity uniforms driven by origami_vine.gd
uniform float lit_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float curl_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float breeze_strength : hint_range(0.0, 0.05) = 0.010;
uniform float shiver_strength : hint_range(0.0, 0.05) = 0.014;

varying vec3 v_world_pos;
varying float v_tip_factor;
varying float v_curl_factor;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3d(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);

	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));

	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);

	float nxy0 = mix(nx00, nx10, f.y);
	float nxy1 = mix(nx01, nx11, f.y);
	return mix(nxy0, nxy1, f.z);
}

float mulberry_paper_height(vec3 wp) {
	vec3 p = wp * fiber_scale;
	float tooth = noise3d(p * 0.70) * 0.45 + noise3d(p * 2.10) * 0.30;
	float strand_a = smoothstep(0.66, 0.92, noise3d(vec3(p.x * 3.4, p.y * 0.55, p.z * 2.4)));
	float strand_b = smoothstep(0.68, 0.93, noise3d(vec3(p.x * 0.65, p.y * 3.5, p.z * 2.0)));
	return clamp(tooth + (strand_a + strand_b) * 0.14, 0.0, 1.0);
}

void vertex() {
	v_tip_factor = clamp(UV.y, 0.0, 1.0);
	v_curl_factor = clamp(COLOR.b, 0.0, 1.0);

	// Gentle origami paper sway along tip & leaves
	float sway_weight = smoothstep(0.14, 0.95, v_tip_factor);
	float sway = sin(TIME * 1.9 + VERTEX.x * 2.7 + VERTEX.z * 2.1) * breeze_strength * sway_weight;
	VERTEX += NORMAL * sway * 0.30 + vec3(0.0, sway * 0.60, sway * 0.25);

	// Photophobic paper shiver right at the curling tip when exposed to strong light
	float react = lit_intensity * smoothstep(0.08, 0.95, v_curl_factor);
	if (react > 0.001) {
		float shiver_a = sin(TIME * 32.0 + v_tip_factor * 24.0);
		float shiver_b = cos(TIME * 26.0 + VERTEX.y * 20.0);
		VERTEX += (NORMAL * shiver_a + vec3(shiver_b, shiver_a * 0.5, -shiver_b)) * (shiver_strength * react);
	}

	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float h = mulberry_paper_height(v_world_pos);
	float fibers = smoothstep(0.74, 0.95, h);

	float ridge = clamp(COLOR.r, 0.0, 1.0);
	float valley = clamp(COLOR.g, 0.0, 1.0);

	vec3 col = FRONT_FACING ? paper_color.rgb : back_paper_color.rgb;
	col *= (1.0 - grain_strength * 0.5 + h * grain_strength);
	col = mix(col, crease_highlight_color.rgb, fibers * 0.12);

	// Sharp folded origami valley shadow & pale worn mountain-fold edge highlight
	col = mix(valley_shadow_color.rgb, col, mix(1.0 - valley_ao_strength, 1.0, valley));
	col = mix(col, crease_highlight_color.rgb, pow(ridge, 1.75) * crease_highlight_strength);

	// Slight pale tender origami shoot tint near tip + photophobic golden light-scorch edge
	float young_tip = smoothstep(0.76, 1.0, v_tip_factor);
	col = mix(col, crease_highlight_color.rgb * 0.94, young_tip * 0.15);

	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.3);
	float lit_zone = lit_intensity * smoothstep(0.08, 0.92, v_curl_factor);
	col = mix(col, lit_reaction_color.rgb, lit_zone * (0.26 + 0.42 * fresnel + 0.28 * ridge));

	// Subtle Mikkelsen paper micro-tooth bump (keeps crisp flat fold planes intact!)
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhdx = dFdx(h);
	float dhdy = dFdy(h);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	if (abs(det) > 1e-6) {
		vec3 surf_grad = sign(det) * (dhdx * r1 + dhdy * r2);
		NORMAL = normalize(abs(det) * NORMAL - bump_strength * surf_grad);
	}

	ALBEDO = col;
	ROUGHNESS = clamp(0.90 + (0.5 - h) * 0.07, 0.78, 0.99);
	METALLIC = 0.0;
	SPECULAR = 0.12;
	BACKLIGHT = mix(backlight_tint.rgb, lit_reaction_color.rgb, lit_zone * 0.65) * (backlight_strength + lit_zone * 0.30);
	EMISSION = lit_reaction_color.rgb * (lit_zone * (0.28 + 0.85 * fresnel + 0.32 * ridge));
}
