// Positions are in workshop coordinates. Trace the long luminaires in the
// coat, where the ordinary blurred reflection probe would lose the filament.
float soft_strip(float s, float width, float blur){
    return 1.-smoothstep(max(0.,width-blur),width+blur,abs(s));
}
// Project the specular ray onto each rectangular emitter. Integrate over a
// roughness-dependent footprint, so the narrow sources widen on curved sheet
// metal and lose energy instead of breaking into dots as the camera moves.
float softbox_hit(vec3 pos,vec3 ray,vec3 lamp,vec3 toward,vec2 size,float spread,vec3 footprint) {
    vec3 plane=normalize(lamp-toward);
    float incidence=dot(plane,ray);
    float t=dot(plane,lamp-pos)/max(incidence,.055);
    vec3 local=pos+t*ray-lamp;
    vec3 along=normalize(cross(plane,vec3(.0,1.,.0)));
    vec2 uv=abs(vec2(dot(local,along),dot(local,cross(along,plane))));
    vec2 blur=max(vec2(.018),t*(spread+min(.15,length(footprint)*.22)))*vec2(1.,1.079);
    vec2 area=clamp((size+blur-uv)/(2.*blur),vec2(0.),vec2(1.));
    area-=clamp((blur-size-uv)/(2.*blur),vec2(0.),vec2(1.));
    return area.x*area.y*smoothstep(.18,.57,incidence);
}
vec3 strips(vec3 pos,vec3 r,float width){
    vec3 pixels=fwidth(r);
    float scatter=width*.615;
    vec3 center=vec3(.0,.78,.05);
    // Positions in design coordinates mirror the area lights in Atelier 34.
    float key=softbox_hit(pos,r,vec3(3.451,3.684,-.62),center,vec2(2.85,.135),scatter,pixels);
    float pearl=softbox_hit(pos,r,vec3(-3.76,3.471,.16),center,vec2(3.211,.23),scatter,pixels);
    float rear=softbox_hit(pos,r,vec3(2.54,2.77,6.666),vec3(.0,.67,1.8),vec2(2.02,.2),scatter,pixels);
    float silver=softbox_hit(pos,r,vec3(6.39,1.476,2.322),center,vec2(.256,2.435),scatter*1.44,pixels);
    float door=softbox_hit(pos,r,vec3(-4.827,2.568,-4.381),center,vec2(.317,2.06),scatter*1.28,pixels);
    float rim=softbox_hit(pos,r,vec3(-1.56,2.73,-4.37),vec3(.0,.48,-1.8),vec2(2.08,.168),scatter,pixels);
    vec3 boxes=vec3(.775,.893,1.)*(key*.853+silver*.928+rim*.541)
        +vec3(.568,.749,1.)*(pearl*1.57+door*1.267)+vec3(1.,.917,.802)*rear*.629;

    // Small secondary reflections from the fixed ceiling rails.
    vec2 l=abs(pos.xz+(4.598-pos.y)*r.xz/max(.045,r.y));
    vec2 aa=clamp(fwidth(l)*.68,vec2(.004),vec2(.42));
    float sx=min(min(abs(l.x-1.24),abs(l.x-3.89)),abs(l.x-7.644));
    float sz=min(abs(l.y-4.02),abs(l.y-8.786));
    float xlight=soft_strip(sx,.072,width*1.86+aa.x)*(1.-smoothstep(8.702,8.928,l.y));
    float zlight=soft_strip(sz,.062,width*1.86+aa.y)*(1.-smoothstep(3.83,3.95,l.x));
    float k=max(xlight,zlight)*smoothstep(.049,.28,r.y);
    // Low reflector at the feet of the pearl box. Its return picks up
    // the rolled sill and the bottom of each bumper near grazing incidence.
    vec2 foot=abs(pos.xz+(.019-pos.y)*r.xz/min(-.031,r.y));
    float edge=soft_strip(foot.x-1.512,.082,.097+min(.19,abs(fwidth(foot).x)*.4));
    float blade=soft_strip(foot.y-2.838,.138,.125+min(.19,abs(fwidth(foot).y)*.4));
    float base=(edge*(1.-smoothstep(1.61,1.859,foot.y))+.32*blade*(1.-smoothstep(.5,1.22,foot.x)))*smoothstep(.337,.747,-r.y);
    return boxes+vec3(.867,.916,1.)*(k*.064+base*.412);
}
