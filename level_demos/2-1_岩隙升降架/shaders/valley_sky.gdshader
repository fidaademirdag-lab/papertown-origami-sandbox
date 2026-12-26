shader_type sky;

uniform float dawn : hint_range(0.0,1.0) = 0.0;
uniform vec3 zenith : source_color = vec3(0.056,0.088,0.21);
uniform vec3 horizon : source_color = vec3(0.43,0.46,0.68);
uniform vec3 morning : source_color = vec3(0.32,0.68,0.89);
uniform vec3 haze : source_color = vec3(1.0,0.824,0.626);

float hash(vec3 p) {
	p = fract(p * vec3(0.113,0.137,0.109));
	p += dot(p,p.yzx+19.73);
	return fract((p.x+p.y)*p.z);
}
float glitter(vec3 p) {
	vec3 cell = floor(p);
	vec3 delta = fract(p)-0.5;
	float r=hash(cell);
	return smoothstep(0.977,1.0,r)*(1.0-smoothstep(0.02,0.135,length(delta)));
}
void sky() {
	vec3 d = EYEDIR;
	float t=pow(smoothstep(-0.07,0.92,d.y),0.4);
	vec3 night = mix(horizon,zenith,t);
	float stars=glitter(d*64.0)+0.72*glitter(d*103.0+5.3);
	night+=vec3(1.0,0.94,0.8)*3.4*stars*smoothstep(0.,0.36,d.y);
	vec3 moon=normalize(vec3(-0.134,0.434,-1.0));
	float r=length(d-moon);
	float disc=1.0-smoothstep(0.045,0.046,r);
	night+=vec3(0.66,0.8,1.0)*0.23*exp(-r*9.3);
	night+=vec3(1.,0.91,0.68)*(disc*3.9+0.42*exp(-r*23.));
	vec3 day=mix(haze,morning,pow(t,1.27));
	vec3 sun=normalize(vec3(0.025,1.0,1.36));
	float rs=length(d-sun);
	day+=vec3(1.,.70,.27)*(7.0*(1.0-smoothstep(.052,.053,rs))+0.95*exp(-rs*4.));
	COLOR=mix(night,day,dawn);
}
