shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// xy is the contact in world XZ, z its simulation timestamp, w its amplitude.
// The finite ring buffer lets several wakes and a splash coexist.
uniform vec4 impacts[10];
uniform float clock = 0.;
uniform float beacon = 0.;
uniform sampler2D scene_color : hint_screen_texture, filter_linear, repeat_disable;
varying vec3 world;

float hash(vec2 p) {
	vec3 a = fract(p.xyx * vec3(.1031, .103, .0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y)*a.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 u = fract(p);
	u = u*u*(3.-2.*u);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),u.x),
		mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),u.x),u.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	float x = world.x, z = world.z;
	VERTEX.y += .008 * sin(z*4.4 + x*1.21 + clock*2.05) + .005 * sin(x*4.9 - z*2.6 + clock*1.8);
}

void fragment() {
	vec2 p = world.xz;
	float t = clock;
	float shore = min(2.3 - abs(p.x), min(-p.y-2.2,p.y+12.6));
	vec2 current = vec2(p.x+.068*sin(2.42*p.y+t), p.y+t*.32);
	float swell = sin(p.y*4.4+p.x*1.21+t*2.05);
	float roll = sin(p.x*4.9-p.y*2.6+t*1.8);
	float grain = noise(current * vec2(4.,28.) + .53*swell);
	float bands = noise(current * vec2(1.9, 7.) + .7*roll);
	float jag = grain-.5+.39*(bands-.5);
	float edge = shore + jag*.064 + .016*swell;
	float ripples = 0.;
	vec2 bump = vec2(0.);
	for (int i=0; i<10; i++) {
		float age = t - impacts[i].z;
		if (age < 0. || age > 1.7 || impacts[i].w < .01) { continue; }
		vec2 q = p - impacts[i].xy;
		float d = length(q);
		float phase = d - (.11 + age*.81);
		float falloff = (1.-smoothstep(.06,1.7,age))*impacts[i].w;
		float aa = max(.013, fwidth(d));
		float line = 1. - smoothstep(.007, .015+aa, abs(phase));
		float echo = 1. - smoothstep(.003, .009+aa, abs(phase+.125));
		ripples += (line + .55*echo) * falloff;
		bump += q / max(.01,d) * sin(phase*36.) * (1.-smoothstep(.01,.15,abs(phase))) * .25 * falloff;
	}
	vec3 normal = normalize(vec3(-.048*roll+.08*jag+bump.x, 1., -.055*swell+.15*jag+bump.y));
	NORMAL = normalize(mat3(VIEW_MATRIX) * normal);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - world);
	vec3 ray = reflect(-eye,normal);
	float grazing = pow(1.-clamp(dot(normal,eye),0.,1.),3.);
	float sheet = smoothstep(.05,.96,shore);
	vec3 ink = mix(vec3(.052,.277,.303),vec3(.022,.095,.185),sheet);
	ink *= .86 + .31*bands + .16*grain;
	ink += vec3(.033,.056,.116)*max(0.,-ray.z)*(.5+.5*grazing);
	// Intersect the reflected view ray with the folded banks and the pier,
	// then project the hit into the opaque image. No second world render.
	vec2 wall = vec2(ray.x > 0. ? 2.3 : -2.3, ray.z > 0. ? -2.2 : -12.6);
	vec2 hit = abs(wall-p) / max(abs(ray.xz), vec2(.0001));
	float run = min(hit.x,hit.y);
	if (p.y > -11.2 && ray.z < -.001) {
		float pier = (-11.2 - p.y)/ray.z;
		if (abs(p.x + pier*ray.x) < .85) { run = min(run,pier); }
	}
	vec3 reflected = world + ray*run;
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(reflected, 1.);
	vec2 st = .5 + .5*clip.xy/max(.001,clip.w);
	float screen_edge = min(min(st.x,1.-st.x),min(st.y,1.-st.y));
	float bank = smoothstep(.0,.055,screen_edge) * (1.-smoothstep(.42,2.15,reflected.y));
	if (bank > .0) {
		vec3 sky = textureLod(scene_color,st,0.).rgb;
		ink = mix(ink, min(sky,vec3(1.65)), bank*(.28+.24*grazing));
	}
	// Broken mint-silver wash under a low moon and the lantern's orange reflection.
	float path = exp(-pow(abs(p.x+.44+.28*sin(.52*p.y)+jag*.77)*1.24,2.));
	float glint = smoothstep(.22,.54, jag+.1*swell);
	float moon = path*(.052 + glint*.69);
	float fleck = smoothstep(.81,.97, grain+.15*bands);
	float gold = beacon*exp(-abs(p.x+jag*1.23)*2.3)*smoothstep(5.,11.,-p.y)*(.2+1.6*glint);
	float foam = 1.-smoothstep(.008,.046,abs(edge-.038));
	foam += (1.-smoothstep(.004,.013,abs(edge-.12)))*smoothstep(.29,.68,bands)*.55;
	vec3 silver = vec3(.52,.88,1.)*(moon+.29*fleck+foam*.65+ripples);
	vec3 lamp = vec3(1.,.43,.095)*gold;
	ALBEDO = ink + silver*.57 + lamp;
	EMISSION = ink*.41 + silver*.76 + lamp*.74;
	ROUGHNESS = .22+.1*grain;
	SPECULAR = .58;
	METALLIC = .16;
}
