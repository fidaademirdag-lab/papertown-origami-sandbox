shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 paper_color : source_color = vec4(0.86, 0.77, 0.63, 1.0);
uniform vec4 back_paper_color : source_color = vec4(0.79, 0.70, 0.56, 1.0);
uniform float fiber_scale : hint_range(12.0, 120.0) = 34.0;
uniform float grain_strength : hint_range(0.0, 0.20) = 0.036;
uniform float bump_strength : hint_range(0.0, 0.25) = 0.015;
uniform float base_roughness : hint_range(0.65, 1.0) = 0.94;
uniform float backlight_strength : hint_range(0.0, 0.5) = 0.08;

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

float cardstock_height(vec3 wp) {
	vec3 p = wp * fiber_scale;
	float tooth = noise3d(p * 0.72) * 0.50 + noise3d(p * 2.1) * 0.30;
	float fiber_a = noise3d(vec3(p.x * 2.6, p.y * 0.55, p.z * 2.2));
	float fiber_b = noise3d(vec3(p.x * 0.58, p.y * 2.6, p.z * 1.9));
	return tooth + (fiber_a + fiber_b) * 0.10;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float h = cardstock_height(v_world_pos);
	float flecks = smoothstep(0.85, 0.96, noise3d(v_world_pos * fiber_scale * 1.8 + vec3(5.3, 2.7, 8.1)));
	vec3 col = FRONT_FACING ? paper_color.rgb : back_paper_color.rgb;
	col *= (1.0 - grain_strength * 0.5 + h * grain_strength);
	col = mix(col, col * 0.91, flecks * 0.22);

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
	ROUGHNESS = clamp(base_roughness + (0.5 - h) * 0.04, 0.85, 0.99);
	METALLIC = 0.0;
	SPECULAR = 0.06;
	BACKLIGHT = col * backlight_strength;
}
