shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://swept.gdshaderinc"
uniform sampler2D road_view:hint_screen_texture,repeat_disable,filter_linear;
uniform float rain_clock;
uniform float night;
uniform float air;
uniform float gust;
vec3 seed_drop(vec2 c){
    vec3 h=fract(vec3(c.xyx)*vec3(.1031,.1030,.0973));
    h+=dot(h,h.yzx+33.33);
    return fract((h.xxy+h.yzz)*h.zyx);
}
// Random growing drops retain their positions on the glass until displaced
// by the wiper. A second population rolls with gravity and ram air.
vec4 bead(vec2 p,float cells,float mobile,float wet){
    vec2 st=p*cells;
    vec2 id=floor(st);
    vec3 h=seed_drop(id);
    float clock=rain_clock*(.48+h.y*.313)+h.z*13.;
    vec3 j=seed_drop(id+floor(clock)*vec2(31.819,7.14));
    vec2 offset=fract(st)-.5-(j.xy-.5)*vec2(.604,.439);
    float life=fract(clock);
    float begin=smoothstep(.0,.122,life)*(1.-smoothstep(.768,1.,life));
    offset.y-=mobile*(life-.5)*.47*(air*1.46-.62);
    offset.x-=mobile*(life-.5)*(.071*p.x+.116*gust);
    offset.y*=.872-mobile*.263;
    float r=.042+.127*j.z*j.z;
    float aa=clamp(.43*length(fwidth(st)),.004,.171);
    float mask=smoothstep(.312,.51,h.y)*begin;
    mask*=1.-smoothstep(r-aa,r+aa,length(offset));
    mask*=1.-smoothstep(.33,.96,length(fwidth(st)));
    mask*=smoothstep(.0,.227,wet+.024-j.z*.327);
    vec2 normal=clamp(offset/r,vec2(-1.),vec2(1.));
    float edge=pow(max(0.,1.-length(normal-vec2(-.28,.45))),3.);
    return vec4(normal*mask,edge*mask,mask);
}
void fragment(){
    vec2 p=vec2((UV.x-.5)*1.6,UV.y);
    float age=wipe_age(p);
    float wet=moisture*(.024+.96*smoothstep(.013,.735,age));
    vec4 drop=bead(p,27.,1.,wet)*.876+bead(p+vec2(.381,.791),59.,.0,wet)*.637;
    vec2 uv=SCREEN_UV+vec2(drop.x,-drop.y)*vec2(.011,.017);
    vec3 refraction=texture(road_view,clamp(uv,vec2(.001),vec2(.999))).rgb;
    vec3 sheen=vec3(.107,.142,.176)*(.45+.55*night);
    float translucency=clamp(.63*drop.a+.472*drop.b,0.,.88);
    ALBEDO=refraction*(.942-drop.a*.179+drop.y*.24)+sheen*drop.a;
    ALBEDO+=vec3(1.,1.14,1.22)*drop.b*(.614+night*.442);
    ALPHA=translucency;
}
