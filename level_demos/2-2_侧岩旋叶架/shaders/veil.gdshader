shader_type canvas_item;
render_mode unshaded;
uniform sampler2D backdrop: hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float amount = 1.;
void fragment(){
	vec2 p=SCREEN_UV;
	vec2 stepper=SCREEN_PIXEL_SIZE * 1.86 * amount;
	float lod=amount*2.35;
	vec3 clear=textureLod(backdrop,p,0.).rgb;
	vec3 blur=textureLod(backdrop,p,lod).rgb * .28;
	blur+=.18*textureLod(backdrop,p+stepper*vec2(-1.,-1.),lod).rgb;
	blur+=.18*textureLod(backdrop,p+stepper*vec2(1.,-1.),lod).rgb;
	blur+=.18*textureLod(backdrop,p+stepper*vec2(-1.,1.),lod).rgb;
	blur+=.18*textureLod(backdrop,p+stepper*vec2(1.,1.),lod).rgb;
	float shade=.29 + .26*smoothstep(.18,.82,length(p-vec2(.5)));
	COLOR=vec4(mix(clear,mix(blur,vec3(.066,.058,.105),shade),amount),1.);
}