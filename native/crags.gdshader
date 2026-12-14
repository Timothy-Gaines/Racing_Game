shader_type spatial;
render_mode cull_disabled,unshaded,fog_disabled;
// Two bytes of lossless vertical precision and a third channel of catchment
// data in a field spanning 7.152 km. The ring is displaced in the vertex pass.
uniform sampler2D elevations : repeat_disable,filter_linear;
uniform sampler2D relief : repeat_disable,filter_linear_mipmap;
uniform sampler2D mineral : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D earth : repeat_enable,filter_linear_mipmap;
uniform vec3 sun_axis=vec3(0.,1.,0.);
uniform bool wet=false;
uniform bool coastal=false;
uniform int period=0;
varying vec3 p;
varying vec2 map;
varying float scale_x;
varying float scale_y;
float terrain(vec2 uv){
    return dot(textureLod(elevations,uv,0.).rg,vec2(65280.,255.))*1792./65535.-48.;
}
void vertex(){
    map=VERTEX.xz/7152.+.5;
    float h=terrain(map);
    scale_x=1.;
    scale_y=1.;
    if(coastal){
        float coastal_arc=smoothstep(-.65,.05,normalize(VERTEX.xz).x);
        scale_x=1.382;
        scale_y=mix(.437,.234,coastal_arc);
        float c=smoothstep(1007.,1689.,length(VERTEX.xz));
        VERTEX.y=c*h*scale_y-68.;
        VERTEX.xz*=scale_x;
    }else{
        float cut=smoothstep(-.72,.61,normalize(VERTEX.xz).x);
        scale_x=1.203;
        scale_y=.463+.126*cut;
        VERTEX.y=h*scale_y-5.;
        VERTEX.xz*=scale_x;
    }
    p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
#include "res://skylight.gdshaderinc"
void fragment(){
    vec2 t=vec2(.00048828125,.0);
    vec2 slope=vec2(terrain(map+t)-terrain(map-t),terrain(map+t.yx)-terrain(map-t.yx))*.14317673*scale_y/scale_x;
    vec3 n=normalize(vec3(-slope.x,1.,-slope.y));
    float dist=length(CAMERA_POSITION_WORLD-p);
    vec3 r=texture(relief,map).rgb;
    float drainage=texture(elevations,map).b;
    vec2 plane=p.xz+vec2(p.y*.49,p.y*.737);
    vec3 grit=texture(mineral,plane*.0078).rgb;
    vec3 stratum=texture(mineral,vec2(dot(p.xz,vec2(.518,.722)),p.y-.28*p.x)*vec2(.0033,.0122)).rgb;
    vec3 wash=texture(mineral,p.xz*.00129).rgb;
    vec3 brush=texture(earth,plane*.0378).rgb;
    vec3 canopy=texture(mineral,plane*.059).rgb;
    float cliff=smoothstep(.198,.531,1.-n.y+.163*grit.r+.319*stratum.b-.136);
    float stripe=sin(p.y*.613-p.x*.051+p.z*.047+3.*wash.r)*.048;
    float forest=1.-smoothstep(117.,343.,p.y+244.*(wash.r-.47)+183.*(grit.r-.67));
    float exposure=smoothstep(-.21,.73,dot(n,normalize(sun_axis)));
    float pine=smoothstep(.314,.655,.497*wash.b+.39*grit.b+.326*canopy.g-.22*drainage);
    vec3 slope_tint=mix(vec3(.166,.157,.097),vec3(.077,.109,.063),forest);
    vec3 tree=mix(vec3(.023,.042,.029),vec3(.083,.111,.064),canopy.b);
    vec3 base=mix(slope_tint,tree,pine*forest);
    vec3 rock=mix(vec3(.153,.142,.129),vec3(.361,.333,.302),stratum.g);
    rock*=.631+.38*stratum.r+.331*grit.g-.26*drainage+stripe;
    base=mix(base,rock,cliff);
    float high=smoothstep(341.,538.,p.y+128.*(wash.b-.39));
    float ice=high*smoothstep(.442,.919,n.y-.198*cliff+.236*drainage+.408*(grit.r-.5)+.155*stratum.b);
    if(coastal){ice=0.;}
    base=mix(base,vec3(.719,.767,.838),ice);
    base*=.575+.49*canopy.r+.297*grit.b+.291*(brush.r-.48);
    float shadow=period==1?r.g:r.r;
    float occlusion=.443+.771*r.b;
    float scatter=clamp(dot(normalize(p-CAMERA_POSITION_WORLD),normalize(sun_axis)),.0,1.);
    vec3 sky=vec3(.492,.607,.771);
    vec3 direct=vec3(1.17,.986,.781);
    vec3 air=vec3(.268,.393,.587)+vec3(.381,.291,.221)*pow(scatter,6.);
    float density=.000295;
    if(period==1){
        sky=vec3(.329,.312,.443);
        direct=vec3(1.51,.693,.214);
        air=mix(vec3(.259,.247,.336),vec3(.857,.339,.134),pow(scatter,4.));
        density=.000536;
    }else if(period==2){
        sky=vec3(.036,.051,.096);
        direct=vec3(.035,.048,.079);
        air=mix(vec3(.022,.038,.082),vec3(.187,.066,.054),pow(scatter,4.));
        density=.000748;
    }
    if(wet){
        direct*=.679;
        density*=1.38;
    }
    float attenuation=1.-exp(-density*max(.0,dist-142.)*(1.08-.416*high));
    vec3 shade=base*(sky*occlusion+direct*exposure*shadow);
    ALBEDO=mix(shade*sky_filter(p),air,attenuation);
}
