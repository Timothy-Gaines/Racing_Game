// A few small beads of spray remain after the road becomes wet. Work in
// panel coordinates to keep the water still on the moving car.
vec3 water_beads(vec2 plane){
    vec2 p=plane*92.;
    float coverage=1.-smoothstep(.38,1.18,length(fwidth(p)));
    vec2 cell=floor(p);
    vec3 seed=fract(cell.xyx*vec3(.1031,.11369,.13787));
    seed+=dot(seed,seed.yzx+19.19);
    vec3 h=fract((seed.xxy+seed.yzz)*seed.zyx);
    vec2 d=fract(p)-.5-.59*(h.xy-.5);
    float size=.041+.173*h.z*h.z;
    float aa=clamp(.39*length(fwidth(p)),.002,.12);
    float blob=(1.-smoothstep(size-aa,size+aa,length(d)))*coverage*smoothstep(.24,.571,h.x);
    return vec3(d*blob/max(size,.04),blob);
}
