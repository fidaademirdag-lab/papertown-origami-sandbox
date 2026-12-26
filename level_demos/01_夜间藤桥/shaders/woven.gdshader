shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 paper_color : source_color = vec4(0.92, 0.88, 0.80, 1.0);
uniform vec4 back_paper_color : source_color = vec4(0.85, 0.80, 0.72, 1.0);
uniform vec4 crease_highlight_color : source_color = vec4(0.99, 0.97, 0.92, 1.0);
uniform vec4 valley_shadow_color : source_color = vec4(0.62, 0.56, 0.49, 1.0);
uniform vec4 backlight_tint : source_color = vec4(0.95, 0.88, 0.68, 1.0);

uniform float fiber_scale : hint_range(12.0, 120.0) = 58.0;
uniform float grain_strength : hint_range(0.0, 0.25) = 0.048;
uniform float bump_strength : hint_range(0.0, 0.35) = 0.048;
uniform float crease_highlight_strength : hint_range(0.0, 1.0) = 0.26;
uniform float valley_ao_strength : hint_range(0.0, 1.0) = 0.28;
uniform float backlight_strength : hint_range(0.0, 1.0) = 0.16;
uniform float base_roughness : hint_range(0.65, 1.0) = 0.92;
uniform bool use_vertex_crease = true;

varying vec3 v_world_pos;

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

float paper_height(vec3 wp) {
	vec3 p = wp * fiber_scale;
	// Delicate handmade watercolor/cardstock micro-tooth (fine & tactile, not chunky)
	float tooth = noise3d(p * 0.75) * 0.45 + noise3d(p * 2.15) * 0.35;
	float fiber_a = noise3d(vec3(p.x * 2.8, p.y * 0.55, p.z * 2.2));
	float fiber_b = noise3d(vec3(p.x * 0.60, p.y * 2.7, p.z * 1.9));
	return tooth + (fiber_a + fiber_b) * 0.10;
}

uniform float root_left = 0.;
uniform float root_right = 0.;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	float weight = (w.x < 0. ? root_left : root_right) * (1. - smoothstep(1.62, 3.45, abs(w.x)));
	float t = clamp((abs(w.z) - 0.36) / 0.52, 0., 1.);
	// Treat the final 52 cm of each paper strip as an arc around its stable middle.
	float bend = weight * 1.91;
	float radius = 0.52 / max(0.001, bend);
	float phi = bend * t;
	if (bend > 0.001) {
		w.z += sign(w.z) * (radius * sin(phi) - 0.52 * t);
		w.y += radius * (1. - cos(phi));
		VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.)).xyz;
	}
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float h = paper_height(v_world_pos);
	// Very subtle organic pulp specks
	float flecks = smoothstep(0.84, 0.96, noise3d(v_world_pos * fiber_scale * 1.9 + vec3(7.1, 3.4, 5.2)));

	vec3 base_col = FRONT_FACING ? paper_color.rgb : back_paper_color.rgb;
	base_col *= (1.0 - grain_strength * 0.5 + h * grain_strength);
	base_col = mix(base_col, base_col * 0.90, flecks * 0.25);

	if (use_vertex_crease) {
		float ridge = clamp(COLOR.r, 0.0, 1.0);
		float valley = clamp(COLOR.g, 0.0, 1.0);
		base_col = mix(valley_shadow_color.rgb, base_col, mix(1.0 - valley_ao_strength, 1.0, valley));
		base_col = mix(base_col, crease_highlight_color.rgb, pow(ridge, 2.4) * crease_highlight_strength);
	}

	// Ultra-subtle Mikkelsen micro-bump for authentic paper tooth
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

	ALBEDO = base_col;
	ROUGHNESS = clamp(base_roughness + (0.5 - h) * 0.06, 0.78, 0.99);
	METALLIC = 0.0;
	SPECULAR = 0.10;
	BACKLIGHT = backlight_tint.rgb * backlight_strength;
}
