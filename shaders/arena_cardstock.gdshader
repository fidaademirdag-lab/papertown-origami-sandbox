shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D pulp : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D cotton : hint_normal, repeat_enable, filter_linear_mipmap;

// Facet colours carry their own foil/lantern strength in the fourth channel.
// Keep both sides of free paper tabs visible, including the darker backing.
void fragment() {
	vec3 fibres = texture(pulp, UV).rgb;
	vec2 grain = texture(cotton, UV).rg * 2.0 - 1.0;
	vec3 tint = COLOR.rgb * mix(vec3(1.0), clamp(fibres + vec3(0.15,0.22,0.30),vec3(0.6),vec3(1.2)),0.64);
	ALBEDO = tint * (1.0 + dot(grain, vec2(0.16, 0.13)));
	ROUGHNESS = 0.86;
	SPECULAR = 0.19;
	EMISSION = tint * COLOR.a * 5.0;
}
