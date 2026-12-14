// The two arcs match the centerline of tools/wipers.py on the curved pane.
// Return time since the last stroke, normalized by one out-and-back cycle.
uniform float sweep_cycle = 0.83;
uniform float moisture = 1.;
float swept(vec2 p,float x,float y,float r0,float r1,float a0,float a1){
    vec2 rad = vec2(x-p.x,p.y-y);
    float radius=length(rad);
    float phi=atan(rad.y,rad.x);
    float arc=(phi-a0)/(a1-a0);
    float out_time=acos(clamp(1.-2.*arc,-1.,1.))*(.72/6.28318531);
    float back_time=.72-out_time;
    float age=min(fract(sweep_cycle-out_time),fract(sweep_cycle-back_time));
    float mask=smoothstep(r0-.006,r0+.002,radius)*(1.-smoothstep(r1-.002,r1+.006,radius));
    mask*=smoothstep(-.016,.004,arc)*(1.-smoothstep(.996,1.016,arc));
    return mix(1.,age,mask);
}
float wipe_age(vec2 p){
    return min(swept(p,.636,.013,.165,.823,.079,1.438),
               swept(p,-.047,.014,.164,.664,.089,1.613));
}
