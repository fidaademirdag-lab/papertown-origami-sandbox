shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D plane : filter_linear,repeat_disable;
void fragment(){
 ALBEDO=texture(plane,vec2(1.-SCREEN_UV.x,SCREEN_UV.y)).rgb*vec3(.95,.966,1.0)+vec3(.009,.016,.028);
}
