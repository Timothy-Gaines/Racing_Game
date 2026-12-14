shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D mineral : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D reflected : source_color,filter_linear,repeat_disable;
uniform float polish=1.;
varying vec3 place;
float seam(vec2 p){
    vec2 delta=abs(fract(p/3.72)-.5)*3.72;
    return 1.-smoothstep(.001,.007,min(delta.x,delta.y));
}
float mark(vec2 p){
    vec2 a=abs(p)-vec2(2.32,3.52);
    float stripe=1.-smoothstep(.007,.024,min(abs(a.x),abs(a.y)));
    return stripe*(1.-smoothstep(.0,.014,max(a.x,a.y)))*smoothstep(-.62,-.31,min(a.x,a.y));
}
void vertex(){place=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
#include "res://skylight.gdshaderinc"
void fragment(){
    vec2 p=place.xz;
    vec3 macro=texture(mineral,p/6.1).rgb;
    vec3 mid=texture(mineral,p/2.4).rgb;
    vec3 micro=texture(mineral,p/.91).rgb;
    float joint=seam(p+vec2(.1,1.76));
    float spill=pow(1.-smoothstep(.16,.61,macro.r*.62+mid.r*.38),1.9);
    float swept=texture(mineral,vec2(length(p+vec2(4.3,.673))*8.71,p.y*.211)).b;
    float tire_x=abs(abs(p.x-.21*sin(p.y+.28))-.79);
    float rubber=(1.-smoothstep(.066,.219,tire_x))*smoothstep(1.37,5.8,p.y)*mid.r;
    float grit=.34*macro.r+.21*mid.r+.23*micro.g+.14*mid.g+.08*swept;
    float stripe=mark(p);
    float shadow=1.-smoothstep(0.,1.,length(max(vec2(0.),abs(p)-vec2(.796,1.87))));
    vec3 color=vec3(.072,.073,.078)*(.45+grit*.94-spill*.264-.27*joint-rubber*.57);
    color+=vec3(.37,.348,.327)*stripe*(.81+.365*micro.b);
    ALBEDO=sky_filter(place)*color*(1.-.79*shadow);
    ROUGHNESS=clamp(.417+.173*mid.g-.13*spill+.077*joint,.242,.65);
    SPECULAR=.082;
    vec2 pos=vec2(SCREEN_UV.x,1.-SCREEN_UV.y);
    float len=distance(place,CAMERA_POSITION_WORLD);
    float blur=(.00067+.000383*len)*(.51+mid.g)*(.96-.37*shadow);
    pos+=vec2(mid.r+.32*micro.r-.66,macro.b+.37*micro.g-.669)*blur*1.51;
    vec2 radius=vec2(.61,1.51)*blur;
    vec3 gloss=texture(reflected,pos).rgb*.26;
    for(int i=0;i<8;i++){
        float a=float(i)*2.399964;
        vec2 d=vec2(cos(a),sin(a))*radius*sqrt(float(i+1)/4.);
        gloss+=texture(reflected,pos+d).rgb*.0925;
    }
    float edge=pow(1.-max(.0,dot(VIEW,NORMAL)),3.4);
    float response=mix(.107,.388,edge)*(1.+.19*spill-.282*joint-.73*stripe-.319*shadow);
    EMISSION=gloss*max(.01,response)*polish*(.64+.694*grit);
}
