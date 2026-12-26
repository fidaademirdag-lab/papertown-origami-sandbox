shader_type spatial;
// Closed volume. Stop on the nearest scene surface so the player and street stay clear.
render_mode unshaded, cull_front, blend_mix, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler3D grain : repeat_enable, filter_linear;
uniform vec3 floor_center;
uniform vec3 volume_size;
uniform float cleared_to = -2.0;
uniform float last_light = 0.0;
uniform float dispersion = 0.0;

float sample_ink(vec3 p) {
	return textureLod(grain, (p+0.5)/32.0, 0.0).r-0.5;
}
float hash_screen(vec2 p) {
	return fract(52.982 * fract(dot(p, vec2(0.06711056,0.00583715))));
}
void fragment() {
	vec3 ray = normalize(mat3(INV_VIEW_MATRIX)*VERTEX);
	vec3 ro = CAMERA_POSITION_WORLD-floor_center;
	vec3 half_size = volume_size * 0.5;
	vec3 mid = MODEL_MATRIX[3].xyz - floor_center;
	vec3 inv = mix(vec3(-1.0),vec3(1.0),step(vec3(0.0),ray))/max(abs(ray),vec3(0.00001));
	vec3 entry = (mid-ro)*inv - half_size*abs(inv);
	float start = max(0.0,max(entry.x,max(entry.y,entry.z)));
	float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	vec4 surface = INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.0-1.0,depth,1.0);
	float end = min(length(VERTEX),length(surface.xyz)/max(0.00001,surface.w));
	if(end <= start) discard;

	float stride = clamp((end-start)/61.0,0.067,0.69);
	float travel = start + stride*hash_screen(FRAGCOORD.xy);
	float transmit=1.0;
	vec3 tint=vec3(0.0);
	float t=TIME*0.44;
	for(int i=0;i<63;i++){
		if(travel>=end || transmit<0.003) break;
		vec3 p=ro+ray*travel;
		travel+=stride;
		if(p.y<1.76 || p.y<cleared_to-2.3) continue;
		float drift=sin(0.50*p.y + 0.55*t);
		vec3 flow=vec3(sin(p.z*0.86+drift+t*0.37),cos(p.x*0.73+p.z*0.52+t*0.25),drift);
		vec3 q=p*vec3(0.46,0.67,0.46)+vec3(t*0.53,-t*0.28,0.)+flow*vec3(0.41,0.55,0.49);
		float roll=sample_ink(q);
		float billow=sample_ink(q.yzx*2.36 + vec3(-0.28*t,roll*1.4,0.29*t));
		float ash=sample_ink(q.zxy*5.5+vec3(0.44*t,billow,roll)*1.5);
		float n=roll*0.81+billow*0.46+ash*0.24;

		// A dense core over the full footprint, plus a lower plume reaching the cottage eaves.
		float span=length(p.xz+vec2(drift*0.46,0.37*cos(0.8*p.y+0.36*t)));
		float radius=6.03+0.51*sin(0.85*p.y+0.38*t)+0.31*drift;
		float wall=radius-span;
		float crown=20.92-p.y - 0.077*span*span;
		float body=min(wall,crown);
		vec3 tail=(p-vec3(6.65,5.60+0.42*drift,0.1))*vec3(0.53,0.94,1.0);
		float reach=3.46-length(tail);
		float distance_in=max(body,reach);
		float skirt=smoothstep(2.95,6.15,span);
		float lower=2.94+skirt*(0.48+0.41*flow.y+0.22*flow.x);
		float edge=min(distance_in+4.1*n,p.y-lower+n*(1.28+skirt*1.7));
		float mass=smoothstep(-0.51,0.91,edge);
		// Wind may tear the outline, but it must not open pinholes over a corner or eave.
		float cover=smoothstep(2.58,3.28,p.y)*(1.0-smoothstep(18.65,20.18,p.y));
		float core=max(abs(p.x),abs(p.z));
		cover*=1.0-smoothstep(4.35,5.15,core+0.43*n);
		mass=max(mass,cover);
		float rim=p.y-cleared_to+3.95*n+0.34*flow.x;
		mass*=smoothstep(-0.57,0.97,rim);
		if(mass<0.0005) continue;
		float density=mass*mix(1.24,3.35,max(cover,smoothstep(-0.24,1.04,edge)));
		float alpha=1.0-exp(-density*stride);
		float vein=sample_ink(q*10.4+vec3(-t*0.38,ash,billow));
		float raised=smoothstep(-0.02,0.48,n+0.23*billow+0.15*vein);
		float halo=(1.0-smoothstep(-0.24,1.14,min(edge,rim)))*raised;
		float wisp=1.-smoothstep(0.01,0.17,abs(n-0.11+vein*0.23));
		vec3 ink=mix(vec3(0.0015,0.0012,0.006),vec3(0.023,0.019,0.059),raised);
		ink+=vec3(0.044,0.047,0.093)*halo+vec3(0.012,0.009,0.032)*wisp;
		ink+=vec3(0.17,0.071,0.025)*last_light*(1.0-smoothstep(0.1,1.75,rim))*raised;
		tint+=transmit*alpha*ink;
		transmit*=1.0-alpha;
	}
	float a=1.0-transmit;
	if(a<0.003) discard;
	ALBEDO=tint/max(a,0.003);
	ALPHA=a*(1.0-dispersion);
}
