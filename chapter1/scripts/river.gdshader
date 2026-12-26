shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D plane : filter_linear, repeat_disable;
uniform float bend=0.0;
uniform float span=0.0;
uniform float clock_s=0.;
uniform float dawn=0.;
uniform float river_width=14.0;
uniform bool ear=false;
uniform vec3 pad_dent[6];
varying vec3 pt;
varying float h;
float arch(vec2 p){
 float f=max(0.,1.-p.x*p.x/2.56);
 return bend*f*(1.-smoothstep(span-.8,span+1.4,-p.y));
}
void vertex(){
 pt=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 h=arch(pt.xz);
 if (!ear) {
    VERTEX.y+=h;
    for(int i=0;i<6;i++){
       vec3 pad=pad_dent[i];
       VERTEX.y-=pad.z*(1.0-smoothstep(.24,.55,distance(pt.xz,pad.xy)));
    }
    NORMAL=normalize(vec3(arch(pt.xz-vec2(.015,0.))-arch(pt.xz+vec2(.015,0.)),.03,arch(pt.xz-vec2(0.,.015))-arch(pt.xz+vec2(0.,.015))));
 }
}
void fragment(){
 vec2 p=pt.xz;
 float t=clock_s;
 float wave=sin(p.y*31.+1.52*t+1.71*sin(p.x*3.-t))*.56+sin(75.*p.y+3.5*t+sin(p.x*8.+t))*.22+sin(p.x*2.+p.y*14.-t)*.6;
 vec2 uv=vec2(SCREEN_UV.x,1.-SCREEN_UV.y);
 vec2 slope=vec2(.00084*cos(8.*p.x+4.*p.y-t),.0028*wave);
 float lift=ear?0.6:smoothstep(.0,.46,h);
 uv+=slope*(1.+lift*2.);
 if(lift>0.0){
    uv=mix(uv,vec2(.5+.47*sin((p.x*.89+NORMAL.x)*1.44+wave*.018),.46+.39*sin(p.y*.64+t*.061+NORMAL.y*2.+wave*.032)),lift*.89);
 }
 vec3 sky=texture(plane,clamp(uv,vec2(.002),vec2(.998))).rgb;
 float edge=pow(1.-abs(dot(NORMAL,VIEW)),3.);
 float rim=1.-smoothstep(.0,.036,min(abs(p.y),abs(p.y+river_width)));
 float flow=.5+.5*sin(11.*p.x+sin(p.y*3.+t)*.42+t*.63);
 vec3 sheen=vec3(.11,.38,.69)*(lift*(.23+pow(flow,12.)*.38)+edge*.053);
 EMISSION=pow(sky,vec3(1.76))*.78*vec3(.81,.91,1.0)*(.94+wave*.027)+sheen+vec3(.006,.016,.043)+rim*mix(vec3(.058,.13,.18),vec3(.22,.57,.89),lift);
 ALBEDO=vec3(.009,.023,.051);
 METALLIC=.62;
 SPECULAR=.37;
 ROUGHNESS=.03;
 NORMAL=normalize(NORMAL+vec3(slope*3.5,0.));
}

