shader_type spatial;
render_mode cull_disabled;
uniform bool live=false;
uniform int sequence=5;
// Top and bottom optics have different coloured filters. Leave the inactive
// one in its hood so the full unit still reads at oblique angles.
void fragment(){
    vec2 p=(UV-.5)*2.;
    float radius=length(p);
    vec3 tint=COLOR.r>.5?vec3(.007,.98,.256):vec3(1.,.012,.0017);
    bool active=live?(COLOR.r>.5):(COLOR.r<.5 && int(round(COLOR.g*4.))<sequence);
    float dots=length(fract(p*7.5)-.5);
    float cells=1.-smoothstep(.15,.39,dots);
    float optic=1.-smoothstep(.79,.922,radius);
    float micro=mix(cells,.61,smoothstep(.018,.18,fwidth(radius)));
    float rim=smoothstep(.91,.966,radius)*(1.-smoothstep(.966,.99,radius));
    ALBEDO=tint*(.097*optic+.04)+vec3(.031+.098*rim);
    EMISSION=active?tint*optic*(1.69+micro*4.1):vec3(0.);
    ROUGHNESS=.18+.16*rim;
    METALLIC=.27;
}
