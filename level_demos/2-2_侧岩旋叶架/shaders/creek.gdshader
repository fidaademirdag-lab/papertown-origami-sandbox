shader_type spatial;
render_mode cull_disabled;
uniform float rush = 0.0;
uniform float turn = 0.0;
uniform vec3 rest:source_color=vec3(0.21,0.66,0.68);
uniform vec3 flow:source_color=vec3(0.14,0.38,0.54);
varying vec2 coordinate;
float hash(vec2 p) {
	return fract(sin(dot(p,vec2(71.77,135.05)))*43758.54);
}
float field(vec2 p) {
	vec2 u=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(u),hash(u+vec2(1.,0.)),f.x),mix(hash(u+vec2(0.,1.)),hash(u+vec2(1.,1.)),f.x),f.y);
}
void vertex(){
	vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	coordinate=mix(world.xz,world.zx,turn);
	float t=coordinate.y-TIME*3.6;
	VERTEX.y+=mix(.006*sin(world.z*3.3+TIME),.062*sin(.8*coordinate.x+5.0*t)+.03*sin(17.3*coordinate.x+t*3.3),rush);
}
void fragment(){
	vec2 p=coordinate;
	float t=TIME;
	float s=field(p*vec2(0.59,2.27)+vec2(t*.03,t*.11));
	float silk=smoothstep(.61,.64,s)-smoothstep(.65,.66,s);
	vec3 still=rest*(.72+.54*s)+vec3(.11,.26,.22)*silk*.54;
	float u=p.y-t*3.8;
	float bend=.11*sin(u*2.3+p.x);
	float froth=field(vec2(5.*(p.x+bend),1.13*u))+field(vec2(12.2*p.x,u*.42))*.41;
	vec3 fast=flow*(.45+1.5*froth);
	fast=mix(fast,vec3(.76,.96,.99),smoothstep(.99,1.11,froth)*.84);
	ALBEDO=mix(still,fast,rush);
	EMISSION=ALBEDO*mix(.055,.025,rush);
	ROUGHNESS=.55;
	SPECULAR=.28;
}
