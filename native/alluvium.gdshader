shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grains : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weathering : filter_linear_mipmap, repeat_enable;
uniform bool wet=false;
varying vec3 point;
varying vec3 axis;
void vertex(){
    point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    axis=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
#include "res://skylight.gdshaderinc"
void fragment(){
    vec2 p=point.xz;
    vec3 sediment=texture(weathering,p*.00613).rgb;
    vec3 dune=texture(weathering,p*.041+sediment.rg*.057).rgb;
    vec3 surface=texture(grains,p*.1381).rgb;
    vec3 fine=texture(grains,vec2(-p.y,p.x)*.481).rgb;
    float runoff=smoothstep(.46,.714,sediment.r+.137*dune.r-.081);
    float grit=clamp(.623+.48*surface.r+.32*fine.r+.271*(dune.g-.5)+.346*(sediment.g-.5),.29,1.44);
    float clay=smoothstep(.219,.722,dune.r-.05*dune.b+.145*sediment.r);
    vec3 pigment=mix(vec3(.313,.147,.073),vec3(.474,.305,.171),clay);
    pigment=mix(pigment,vec3(.258,.098,.048),runoff*.64);
    float dry_lake=smoothstep(1014.,1261.,point.x)*smoothstep(-118.,341.,point.z);
    pigment=mix(pigment,vec3(.543,.452,.327),dry_lake*(.63+sediment.r*.24));
    vec2 grit_n=(surface.gb-.5)*.73+vec2(fine.b-.5,.5-fine.g)*.38;
    vec3 normal=normalize(axis+vec3(grit_n.x,.0,grit_n.y));
    if(normal.y<0.)normal=-normal;
    NORMAL=normalize((VIEW_MATRIX*vec4(normal,.0)).xyz);
    ALBEDO=sky_filter(point)*pigment*grit*(wet?.523:1.);
    ROUGHNESS=wet?.568+.208*sediment.r:.891;
    AO=clamp(.673+surface.r*.528,.615,1.);
    SPECULAR=wet?.438:.214;
}
