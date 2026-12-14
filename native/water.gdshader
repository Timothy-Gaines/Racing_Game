shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D field:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D ripple:filter_linear_mipmap_anisotropic,repeat_enable;
uniform int period=0;
uniform bool lake=false;
uniform vec3 sun_axis=vec3(0.,1.,0.);
varying vec3 p;
void vertex(){
    p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    float shore=sin(.0876*p.x+.126*p.z-TIME*.48)+.551*sin(.213*p.x-.044*p.z+TIME*.361);
    VERTEX.y+=(lake?.027:.127)*shore;
}
void fragment(){
    vec2 pos=p.xz;
    float dist=length(VERTEX);
    vec2 drift=vec2(.27,-.494)*TIME;
    vec2 v=vec2(dot(pos,vec2(.816,.578)),dot(pos,vec2(-.578,.816)));
    vec3 large=texture(field,(pos+drift)/vec2(27.4,56.5)).rgb;
    vec3 crosswind=texture(field,(v-drift*.47+large.rr*.843)/vec2(19.72,59.82)).rgb;
    vec2 w=texture(ripple,(pos*.244-drift*.247+large.rg*.12)).gb-.5;
    vec2 fine=texture(ripple,(v*.628+drift*.4+crosswind.rr*.49)).gb-.5;
    vec2 dir=(large.xz-.5)*vec2(.153,.147)+(crosswind.gr-.49)*vec2(.12,.082);
    dir+=.087*w+.058*fine;
    if(lake){dir*=.483;}
    vec3 n=normalize(vec3(dir.x,1.,dir.y));
    vec3 eye=normalize(CAMERA_POSITION_WORLD-p);
    vec3 reflected=reflect(-eye,n);
    vec3 sun=normalize(sun_axis);
    float facing=clamp(dot(eye,n),.0,1.);
    float f=pow(1.-facing,4.7);
    float sunspot=pow(max(dot(reflected,sun),.0),1731.);
    float trail=pow(max(dot(reflected,sun),.0),87.);
    float sheen=smoothstep(.34,.66,large.r*.61+crosswind.r*.39);
    vec3 tone=period==0?vec3(.644,.893,1.18):(period==1?vec3(1.694,.5,.153):vec3(.098,.152,.278));
    vec3 ocean=mix(vec3(.009,.064,.093),vec3(.031,.159,.171),sheen);
    if(lake){ocean*=vec3(.784,.572,.554);}
    float crest=smoothstep(.902,.988,large.r*.684+crosswind.r*.43);
    ALBEDO=ocean*(1.-.64*f)+crest*vec3(.438,.565,.57);
    NORMAL=normalize(mat3(VIEW_MATRIX)*n);
    SPECULAR=lake?.372:.473;
    ROUGHNESS=clamp(.112+.13*large.x+.04*sheen,.116,.294);
    METALLIC=.036;
    EMISSION=tone*(sunspot*1.324+trail*.114+.062*f)+vec3(.0,.012,.015)*sheen;
}
