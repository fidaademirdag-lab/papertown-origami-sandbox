shader_type canvas_item;
render_mode unshaded;
uniform vec4 ground : source_color=vec4(1.);
float seed(vec2 p){
	return fract(sin(dot(p,vec2(41.147,65.339)))*7154.73);
}
void fragment(){
	vec2 x=UV*492.;
	float fibers=seed(floor(x*vec2(.35,1.6)))+.64*seed(floor(x*vec2(1.95,.3)))-.82;
	float lum=.98 + (.51-UV.y)*.081 + .038*fibers + .058*(seed(floor(x*1.75))-.5);
	vec2 edge=min(UV,1.-UV);
	lum-=.067*(1.-smoothstep(.0,.015,min(edge.x,edge.y)));
	COLOR=vec4(ground.rgb*lum,1.);
}