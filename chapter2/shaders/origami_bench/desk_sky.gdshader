shader_type sky;

// Indigo night beyond the far edge. Stars are fixed in world space.
float hash(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031,0.1030,0.0973));
    p3 += dot(p3,p3.yzx+33.33);
    return fract((p3.x + p3.y) * p3.z);
}
void sky() {
    vec2 sphere = SKY_COORDS * vec2(288.0,144.0);
    float sky_fade = smoothstep(-0.6,0.45,EYEDIR.y);
    vec3 col = mix(vec3(0.046,0.049,0.084),vec3(0.009,0.015,0.041),sky_fade);
    float rad = length(fract(sphere)-0.5);
    col += vec3(0.35,0.32,0.23) * (1.0-smoothstep(0.0,0.09,rad)) * step(0.945,hash(floor(sphere)));
    COLOR = col;
}
