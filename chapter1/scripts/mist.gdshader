shader_type fog;
uniform float seconds=0.;
uniform float strength=.4;
uniform vec3 lamp_position;
uniform float lit=0.;
void fog() {
    vec3 q=WORLD_POSITION;
    float phase=q.x*1.37+seconds*.62+sin(q.z*1.92+seconds*.32)*1.72;
    float curl=.6+.32*cos(phase+q.y*1.2)+.2*cos(q.z*2.5+cos(phase*1.5)+seconds*.42);
    float halo=mix(1.,smoothstep(3.23,6.22,distance(lamp_position,q)),lit);
    float soft=1.-smoothstep(.18,.5,abs(UVW.y-.5));
    DENSITY=strength*max(0.,curl)*halo*soft;
    ALBEDO=vec3(.42,.55,.79);
    EMISSION=vec3(.035,.071,.172);
}
