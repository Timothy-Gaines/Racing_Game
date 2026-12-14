// Low points pool rain at different scales. Normal breakup and a directional
// footprint turn a sharp reflected lamp into a vertical streak.
uniform sampler2D mirror_car : source_color,filter_linear,repeat_disable;
uniform vec3 mirror_source;
uniform bool planar=false;
vec4 puddle_car(vec2 uv,float water,float gloss,float depth,vec3 a,vec3 b,vec2 ripple){
    vec2 p=vec2(uv.x,1.-uv.y);
    float radius=(.00163+.00016*min(depth,22.))*(1.58-.88*water+gloss*.57);
    vec2 n=vec2(a.r+.36*b.r-.662,b.g+.48*a.g-.732);
    vec2 scale=vec2(.623,2.91)*radius;
    p+=n*scale*2.73+ripple*vec2(.0024,.012);
    vec4 color=texture(mirror_car,p)*.237;
    for(int i=0;i<10;i++){
        float a1=float(i)*2.399964;
        vec2 delta=vec2(cos(a1),sin(a1))*sqrt(float(i+1)*.164);
        color+=texture(mirror_car,p+delta*scale)*.0763;
    }
    vec4 streak=vec4(.0);
    for(int i=-3;i<=3;i++){
        float f=float(i);
        streak+=texture(mirror_car,p+vec2(.19*scale.x*sin(f),f*scale.y*1.331))*.142857;
    }
    float stripe=clamp(streak.r-max(streak.g,streak.b)*1.41,.0,.415);
    color.rgb+=streak.rgb*(.131+stripe*1.85);
    color.a=clamp(color.a*.93+streak.a*.07,.0,1.);
    return color;
}

// Independent raindrop impacts disturb the puddle normal and the reflected
// image together. Spatial derivatives suppress the subpixel ripples.
uniform float rain_time = -1.;
vec2 impact_wave(vec2 p, float t){
    vec2 tile=floor(p);
    vec3 h=fract(tile.xyx*vec3(.1031,.11369,.13787));
    h+=dot(h,h.yzx+19.19);
    h=fract((h.xxy+h.yzz)*h.zyx);
    float life=fract(t*(.76+.571*h.y)+h.z);
    vec2 delta=fract(p)-.5-vec2(.229,.261)*(h.xy-.5);
    float r=length(delta);
    float edge=r-(.017+.63*life);
    float ring=exp(-abs(edge)*31.)*sin(edge*54.);
    float envelope=(1.-smoothstep(.119,.485,life))*smoothstep(.012,.074,life);
    return delta*(ring*envelope/max(r,.015));
}
vec2 rainfall(vec2 p,float coverage){
    return (impact_wave(p*3.67,rain_time)+impact_wave(p*2.61+.573,rain_time*.876))*coverage;
}
