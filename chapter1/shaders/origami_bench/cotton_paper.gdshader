shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// UV follows the original pulp sheet even through repeated reflections.
// UV2 is the local stack depth in leaves, then an exposed-edge mask.
uniform sampler2D pulp_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D fiber_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sizing_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D burnished_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D edge_pulp_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D crease_tex : hint_default_black, filter_linear, repeat_disable;
uniform int paper_type : hint_enum("Fire", "Wood", "Sound") = 0;
uniform float layer_count = 1.0;

uniform vec2 iron_line_a;
uniform vec2 iron_line_b;
uniform float iron_progress = -1.0;
uniform bool iron_mirror = false;
uniform float iron_center_x = 0.0;
uniform float aero_hint : hint_range(0.0, 1.0) = 0.0;
uniform float spring_hint : hint_range(0.0, 1.0) = 0.0;
uniform float cavity_hint : hint_range(0.0, 1.0) = 0.0;
uniform float gold_tier : hint_range(0.0, 1.0) = 0.0;
uniform float breath : hint_range(0.0, 1.0) = 0.0;
uniform float breath_phase = 0.0;
uniform vec2 breath_center = vec2(0.0);

varying vec2 paper_xz;

// Linear RGB for #ffcf5c. Specular foil and its glow share this hue.
const vec3 GOLD = vec3(1.0, 0.6240, 0.1070);

void vertex() {
	paper_xz = VERTEX.xz;
	// All layers follow the same displacement field. Differentiating the dome
	// also rolls the normal and tangent frame under the moving light.
	if (breath > 0.0) {
		vec2 offset = paper_xz - breath_center;
		float r2 = dot(offset, offset);
		float envelope = breath * exp(-10.5 * r2);
		float phase = breath_phase - 21.0 * r2;
		float lift = 0.077 + 0.008 * sin(phase);
		vec2 gradient = 2.0 * offset * envelope * (-10.5 * lift - 0.168 * cos(phase));
		VERTEX.y += envelope * lift;
		VERTEX.xz += offset * envelope * 0.052;
		NORMAL.xz -= gradient * NORMAL.y;
		NORMAL = normalize(NORMAL);
		TANGENT.y += dot(gradient, TANGENT.xz);
		BINORMAL.y += dot(gradient, BINORMAL.xz);
	}
}

// Measure the sweep in metres on the folded object. Several unrelated UV
// islands can then catch the iron in a single stroke across the stack.
float burnish(vec2 p) {
	vec2 axis = iron_line_b - iron_line_a;
	float span = max(length(axis), 0.00001);
	vec2 dir = axis / span;
	vec2 q = p - iron_line_a;
	float along = dot(q, dir);
	float across = abs(dot(q, vec2(-dir.y, dir.x)));
	float head = mix(-0.045, span + 0.045, iron_progress);
	float beam = 1.0 - smoothstep(0.0, 0.014, across);
	return beam * (1.0 - smoothstep(0.0, 0.076, abs(along - head)))
		* smoothstep(-0.008, 0.0, along) * (1.0 - smoothstep(span, span + 0.008, along));
}

void fragment() {
	bool water = paper_type == 1;
	bool sound = paper_type == 2;
	// Chapter 1 Dual-Attribute Cotton-Paper Palette (linear RGB):
	// Fire (paper_type == 0): warm glowing amber-gold front / soft tangerine-terracotta verso.
	// Water (paper_type == 1): NON-GLOWING crisp bamboo-celadon front / deeper river-teal verso.
	vec3 dye = FRONT_FACING ? vec3(1.0, 0.875, 0.515) : vec3(0.905, 0.485, 0.215);
	vec3 mean_pulp = vec3(1.0, 0.8796, 0.5395);
	if (water) {
		dye = FRONT_FACING ? vec3(0.305, 0.675, 0.565) : vec3(0.115, 0.395, 0.355);
		mean_pulp = vec3(0.7231, 0.6308, 0.4793);
	} else if (sound) {
		dye = FRONT_FACING ? vec3(0.955, 0.935, 0.905) : vec3(0.565, 0.555, 0.745);
		mean_pulp = vec3(0.9560, 0.9387, 0.8879);
	}
	vec3 pulp = texture(pulp_tex, UV).rgb / mean_pulp;
	vec2 fibre = texture(fiber_tex, UV).rg * 2.0 - 1.0;
	float sizing = texture(sizing_tex, UV).g;
	vec3 paper = dye * clamp(mix(vec3(1.0), pulp, 1.25), vec3(0.66), vec3(1.34));
	float leaves = max(1.0, UV2.x > 0.5 ? UV2.x : layer_count);
	float transmission = 1.0 / (1.0 + 0.48 * (leaves - 1.0));
	float cut_edge = clamp(UV2.y, 0.0, 1.0);
	vec2 margin = min(UV, vec2(1.0) - UV);
	float rim = max(cut_edge, 1.0 - smoothstep(0.0, 0.009, min(margin.x, margin.y)));
	float grazing = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);

	// A raised, bleached ridge with a slender compressed shadow on either side.
	vec2 mark = texture(crease_tex, UV).rg;
	vec2 dx = vec2(1.15 / 512.0, 0.0);
	vec2 dy = dx.yx;
	vec2 left = texture(crease_tex, UV - dx).rg;
	vec2 right = texture(crease_tex, UV + dx).rg;
	vec2 top = texture(crease_tex, UV - dy).rg;
	vec2 bottom = texture(crease_tex, UV + dy).rg;
	vec2 slope = vec2(left.r - right.r, top.r - bottom.r);
	vec2 nearby = max(max(left, right), max(top, bottom));
	float compression = max(nearby.r - mark.r, 0.0);
	float fold = smoothstep(0.02, 0.92, mark.r);
	float foil = smoothstep(0.045, 0.78, mark.g + nearby.g * 0.12);
	float tinsel = pow(0.5 + 0.5 * sin(dot(UV, vec2(35.0, 22.0)) - TIME * 1.8), 6.0);
	vec3 sheen = sound ? vec3(0.92, 0.82, 0.56) : (water ? vec3(0.36, 0.76, 0.68) : GOLD);
	paper *= 1.0 - compression * (water ? 0.42 : 0.36);
	vec3 exposed = texture(edge_pulp_tex, UV).rgb;
	paper = mix(paper, mix(exposed, vec3(0.95, 0.985, 0.96), 0.78), fold * 0.90);
	sizing = mix(sizing, texture(burnished_tex, UV).g, min(0.72, fold + (sound ? 0.12 : 0.0)));
	paper = mix(paper, paper * vec3(0.76, 0.82, 0.80), cut_edge);
	if (!water) {
		paper = mix(paper, vec3(0.91, 0.48, 0.08), foil);
	} else {
		paper = mix(paper, vec3(0.42, 0.74, 0.67), foil * 0.65);
	}
	float slit = smoothstep(1.04, 1.62, UV2.y);
	paper = mix(paper, vec3(0.055, 0.028, 0.026), slit * 0.93);
	foil *= 1.0 - slit;
	ALBEDO = clamp(paper, vec3(0.0), vec3(1.0));
	vec2 detail = fibre * (water ? 1.04 : 0.92) + slope * (water ? 0.48 : 0.40);
	NORMAL_MAP = vec3(clamp(0.5 + detail * 0.5, vec2(0.03), vec2(0.97)), 1.0);
	NORMAL_MAP_DEPTH = mix(1.0, 0.54, foil);
	ROUGHNESS = mix(clamp(sizing + (water ? 0.045 : (sound ? -0.04 : 0.0)), 0.62, 0.99), 0.42, foil);
	METALLIC = (water ? 0.18 : 0.52) * foil;
	SPECULAR = mix(sound ? 0.28 : 0.20, 0.44, foil);
	float thinness = (water ? 0.48 : 1.0) * transmission;
	SSS_STRENGTH = (0.065 + rim * 0.12) * thinness;
	SSS_TRANSMITTANCE_COLOR = vec4(sheen, thinness * 0.36);
	SSS_TRANSMITTANCE_DEPTH = 0.024;
	SSS_TRANSMITTANCE_BOOST = 0.0;

	float wave = 0.0;
	if (iron_progress >= 0.0 && iron_progress <= 1.0) {
		wave = burnish(paper_xz);
		if (iron_mirror) {
			wave = max(wave, burnish(vec2(2.0 * iron_center_x - paper_xz.x, paper_xz.y)));
		}
	}
	// Fire paper radiates a gentle warm golden luminescence; Water paper is strictly NON-GLOWING at rest!
	float inhale = breath * (0.65 + 0.35 * sin(breath_phase - length(paper_xz - breath_center) * 20.0));
	if (water) {
		EMISSION = vec3(0.58, 0.88, 0.80) * wave * 0.55 + vec3(0.45, 0.82, 0.74) * inhale * (fold * 0.85 + rim * 0.25) * (1.0 - slit);
	} else {
		float light = (sound ? 0.018 : 0.062) * transmission;
		light += rim * (0.032 + 0.056 * aero_hint + 0.042 * cavity_hint);
		light += grazing * (sound ? 0.055 : 0.032) + fold * 0.052 * spring_hint;
		float glint = foil * (0.28 + 0.20 * gold_tier + tinsel * 0.48);
		glint += inhale * (fold * 1.88 + foil * 0.85 + rim * 0.42) * (1.0 - slit);
		EMISSION = sheen * light + GOLD * glint + vec3(1.0, 0.81, 0.39) * wave * 1.34
			+ vec3(0.11, 0.106, 0.098) * fold * (1.0 - foil);
	}
}
