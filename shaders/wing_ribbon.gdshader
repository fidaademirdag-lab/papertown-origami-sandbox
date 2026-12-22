shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform vec4 paper : source_color = vec4(1.0, 0.816, 0.369, 1.0);
uniform vec4 glint : source_color = vec4(1.0, 0.949, 0.769, 1.0);

void fragment() {
	// A luminous thread runs down the spine. The amber edges retain their
	// colour against the water and where the two planes cross.
	float across = abs(UV.x * 2.0 - 1.0);
	float core = 1.0 - smoothstep(0.0, 0.24, across);
	float fade = smoothstep(0.0, 0.68, UV.y);
	ALBEDO = mix(paper.rgb, glint.rgb, core * (0.52 + 0.42 * UV.y));
	EMISSION = paper.rgb * (0.13 + core * 0.71);
	ALPHA = (1.0 - smoothstep(0.73, 1.0, across)) * (.38 + .56 * fade) * smoothstep(0.0, 0.25, UV.y);
}
