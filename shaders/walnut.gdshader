shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

varying vec3 desk_position;
void vertex() { desk_position = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; }

float hash(vec2 v) {
    vec3 p = fract(vec3(v.xyx)*vec3(0.1031,0.1030,0.0973));
    p += dot(p,p.yzx + 33.33);
    return fract((p.x+p.y)*p.z);
}
float grain(vec2 p) {
    vec2 ip=floor(p);
    vec2 f=fract(p);
    f=f*f*(3.0-2.0*f);
    return mix(mix(hash(ip),hash(ip+vec2(1.,0.)),f.x),
               mix(hash(ip+vec2(0.,1.)),hash(ip+1.0),f.x), f.y);
}
void fragment() {
    vec2 p = desk_position.xz;
    float board = floor((p.y+0.697)/0.236);
    float indent = min(fract((p.y+0.697)/0.236),1.0-fract((p.y+0.697)/0.236));
    float seam = 1.0 - smoothstep(0.0008,0.006,indent);
    float seed=hash(vec2(board, 43.9));
    p.x += seed*3.5;
    float curl = (grain(p*vec2(1.9,5.1))-.5)*.036 + (grain(p*vec2(4.2,16.0))-.5)*.008;
    float water = p.y + curl + .011*sin(p.x*2.5+seed*12.0);
    vec2 field=vec2(p.x,water);
    float broad = grain(field*vec2(1.7,45.0));
    float rings = sin(655.0*water+grain(field*vec2(6.0,25.0))*6.0);
    float pores=grain(field*vec2(38.,450.));
    float fibres=grain(field*vec2(9.,210.));
    float age = grain(field*vec2(1.0,7.0));
    float pattern = .22*broad+.21*fibres+.17*pores+.033*rings+.27*age+.19*seed;
    vec3 dark = vec3(.024,.009,.008);
    vec3 honey = vec3(.154,.062,.037);
    vec3 color=mix(dark,honey,clamp(pattern,0.0,1.0));
    float cut=abs(desk_position.z+.648);
    color=mix(color,vec3(.44,.218,.071),1.0-smoothstep(.0006,.0017,cut));
    color*=1.0-.53*seam;
    ALBEDO = color;
    ROUGHNESS=.53+.18*pores+.17*seam;
    SPECULAR = .18;
    NORMAL_MAP = vec3(.5+.016*(pores-.5), .5+.048*(fibres-.5)+.017*rings-.06*seam,1.0);
}
