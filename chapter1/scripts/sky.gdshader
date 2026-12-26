shader_type sky;
uniform float unveil = 1.0;
uniform float dawn = 0.0;

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = max(dir.y, 0.0);

	// Night sky (Chapter 1 & Chapter 2 Eternal Night)
	vec3 silver = vec3(0.049, 0.089, 0.225);
	vec3 base = mix(silver, vec3(0.004, 0.008, 0.036), smoothstep(0.024, 0.54, h));
	float d_moon = distance(dir, normalize(vec3(-0.4, 0.451, -1.0)));
	vec3 night_col = base * (0.43 + 0.57 * unveil) + unveil * vec3(0.103, 0.163, 0.31) * exp(-d_moon * 6.1);

	// Crisp pastel storybook morning sky (warm apricot horizon into clear sky-blue above town roofs)
	vec3 dawn_horizon = vec3(0.96, 0.84, 0.68);
	vec3 dawn_mid = vec3(0.49, 0.72, 0.93);
	vec3 dawn_zenith = vec3(0.30, 0.53, 0.82);
	vec3 dawn_grad = mix(dawn_horizon, dawn_mid, smoothstep(0.0, 0.13, h));
	dawn_grad = mix(dawn_grad, dawn_zenith, smoothstep(0.14, 0.62, h));
	float d_sun = distance(dir, normalize(vec3(0.16, 0.38, -1.0)));
	vec3 dawn_col = dawn_grad + vec3(0.32, 0.22, 0.10) * exp(-d_sun * 4.8);

	COLOR = mix(night_col, dawn_col, clamp(dawn, 0.0, 1.0));
}
