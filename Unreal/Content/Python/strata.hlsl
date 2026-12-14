struct StoneNoise {
 float h(float2 p) {
    float3 a=frac(float3(p.xyx)*float3(.1031,.103,.0973));
    a+=dot(a,a.yzx+33.33);
    return frac((a.x+a.y)*a.z);
 }
 float n(float2 p){
    float2 c=floor(p),f=frac(p);
    f=f*f*(3.-2.*f);
    return lerp(lerp(h(c),h(c+float2(1,0)),f.x),lerp(h(c+float2(0,1)),h(c+1.),f.x),f.y);
 }
};
StoneNoise s;
float3 p=Pos*.01;
float2 v=p.xy;
float large=s.n(v*.051);
float mid=s.n(v*.55);
float grain=s.n(v*17.);
float atten=1.-smoothstep(.01,.18,length(fwidth(p)));
if(Mode<1.5) {
 float t=.70+.35*large+.29*mid+.14*(grain-.5)+atten*.48*(s.n(v*121.)-.5);
 float crack=abs(frac(p.x*.077+.004*mid+.002*grain)-.5);
 return Tint*t*(.74+.26*smoothstep(0.,.0025,crack));
}
if(Mode<2.5) {
 float z=p.z+.018*p.x+.85*large+.175*mid+.025*grain;
 float2 strata=float2(.8*p.x+.5*p.y,z);
 float streak=s.n(strata*float2(.58,.051));
 float beds=s.n(strata*float2(.032,1.93));
 float fine=s.n(strata*float2(.71,13.6));
 float seam=smoothstep(.42,.49,abs(frac(z*.271)-.5));
 float3 pigment=lerp(Tint*float3(.52,.39,.36),Tint*float3(1.44,1.66,1.78),s.n(strata*.094));
 return pigment*(.37+.39*beds+.23*streak+.28*mid+.24*fine-.17*seam+.10*(grain-.5));
}
return Tint*(.48+.56*large+.28*mid+.24*grain+atten*.31*(s.n(v*86.)-.5));
