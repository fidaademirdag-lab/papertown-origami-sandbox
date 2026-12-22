shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec3 local;
void vertex() { local=VERTEX; }
float stroke(float dist,float radius,float aa) {
    return 1.0-smoothstep(max(0.0,radius-aa*.5),radius+aa*.6,abs(dist));
}
float repeat_centered(float x,float period) {
    return abs(mod(x+period*.5,period)-period*.5);
}
float speckle(vec2 v) {
    vec3 p = fract(vec3(v.xyx)*vec3(0.1031,0.1030,0.0973));
    p += dot(p,p.yzx+33.33);
    return fract((p.x+p.y)*p.z);
}
void fragment() {
    vec2 p=local.xz;
    vec2 q=abs(p);
    vec2 edge=vec2(.620,.560)-q;
    float margin=min(edge.x,edge.y);
    float aa=max(.00033, max(fwidth(p.x),fwidth(p.y)));
    vec2 w=p*vec2(2371.,2065.);
    float weave = sin(w.x)*sin(w.y);
    float noise = speckle(floor(p*882.0));
    float fibre = (noise-.5)*.14+.044*weave;
    vec3 linen = vec3(.020,.068,.072) * (1.0+fibre);
    vec3 ink = vec3(.54,.344,.132);
    float frame = stroke(margin-.038,.00072,aa)+.54*stroke(margin-.042,.00035,aa);
    float stitch = stroke(margin-.012,.00068,aa)*smoothstep(.0024,.004,repeat_centered(edge.x<edge.y?p.y:p.x,.012));
    float ticks=0.;
    float grid=0.;
    float accent=0.;
    if (margin>.0378) {
        vec2 g=abs(mod(p+.025,.05)-.025);
        vec2 major=abs(mod(p+.05,.1)-.05);
        grid=.28*stroke(min(g.x,g.y),.00031,aa)+.28*stroke(min(major.x,major.y),.00036,aa);
        grid+=.14*stroke(min(q.x,q.y),.00052,aa);
        float axis = edge.x<edge.y?p.y:p.x;
        float length_mark = .005+.006*step(repeat_centered(axis,.05),.0014)+.007*step(repeat_centered(axis,.1),.0014);
        ticks=stroke(repeat_centered(axis,.01),.00048,aa)*(1.-smoothstep(length_mark,length_mark+aa,margin-.038));
        vec2 c=edge-vec2(.042);
        float radius=length(c);
        // Quarter protractor, radial registration lines and a small compass rose.
        if (radius < .118) {
            float phi=atan(c.y,c.x);
            accent+=.54*stroke(radius-.094,.00048,aa);
            accent+=.57*stroke(radius-.066,.00045,aa);
            accent+=.84*stroke(c.y-c.x,.00063,aa);
            accent+=.55*stroke(repeat_centered(phi,.261799)*radius,.00045,aa)*step(.076,radius)*step(radius,.094);
            accent+=.65*stroke(abs(c.x-.021)+abs(c.y-.021)-.006,.00062,aa);
        }
        vec2 crossmark=abs(mod(p+vec2(.1),.2)-.1);
        accent+=.38*stroke(min(crossmark.x,crossmark.y),.00066,aa)*(1.-smoothstep(.004,.006,max(crossmark.x,crossmark.y)));
    }
    linen *= 1.0-.18*(1.0-smoothstep(.001,.008,margin));
    float print_strength = clamp(.48*frame+.50*stitch+.48*ticks+.14*grid+.44*accent,0.,.82);
    ALBEDO = mix(linen,ink,print_strength*(.92+.12*noise));
    ROUGHNESS = .91-.19*print_strength;
    SPECULAR = .22;
    NORMAL_MAP = vec3(.5+.03*weave,.5+.045*(noise-.5)+.024*weave,1.);
}
