shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Thick matte textured cotton-paperboard tabletop (牧月纸镇厚卡棉纸白模桌面)
varying vec3 desk_position;
void vertex() { desk_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float hash(vec2 v) {
	vec3 p = fract(vec3(v.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}
float grain(vec2 p) {
	vec2 ip = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(ip), hash(ip + vec2(1.0, 0.0)), f.x),
		mix(hash(ip + vec2(0.0, 1.0)), hash(ip + 1.0), f.x), f.y);
}
void fragment() {
	vec2 p = desk_position.xz;
	float fine = grain(p * 320.0);
	float broad = grain(p * 42.0);
	float fibers = grain(p * vec2(140.0, 26.0)) * 0.5 + grain(p * vec2(28.0, 150.0)) * 0.5;
	// Soft warm-ivory / pale powdery dove paperboard (linear RGB)
	vec3 base = vec3(0.56, 0.535, 0.515);
	vec3 light = vec3(0.64, 0.615, 0.590);
	vec3 col = mix(base, light, clamp(0.45 * broad + 0.35 * fibers + 0.20 * fine, 0.0, 1.0));
	// Subtle blind-debossed paper fold seam near rear edge
	float seam = 1.0 - smoothstep(0.0008, 0.0032, abs(desk_position.z + 0.648));
	col *= 1.0 - 0.12 * seam;
	ALBEDO = col;
	ROUGHNESS = 0.90 + 0.06 * fine;
	SPECULAR = 0.12;
	NORMAL_MAP = vec3(0.5 + 0.055 * (fine - 0.5), 0.5 + 0.055 * (fibers - 0.5), 1.0);
}
