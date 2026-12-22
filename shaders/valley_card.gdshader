shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D pulp : source_color, filter_linear_mipmap, repeat_enable;
uniform float glow = 0.;
uniform float windows = 0.;
uniform bool town = false;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	// A single continuous grain on each folded face. Vertex tints are linear.
	vec2 p = vec2(local.x - .65 * local.z, local.y + .8 * local.z);
	vec3 fiber = texture(pulp, .84*p).rgb;
	vec3 paper = COLOR.rgb * (.46 + .62 * fiber);
	if (town) {
		paper = mix(vec3(.143, .098, .117), paper, windows);
	}
	ALBEDO = paper;
	ROUGHNESS = .91;
	SPECULAR = .17;
	EMISSION = paper * (glow + windows * 3.5);
}
