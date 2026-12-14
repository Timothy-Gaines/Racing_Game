shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://surround.gdshaderinc"
uniform vec4 tint:source_color=vec4(.62,.61,.64,1.);
uniform float finish=.22;
uniform bool six=false;
uniform bool pairs=false;
uniform bool studio=false;
uniform float light_scale=1.;
instance uniform float sweep=.75;
varying vec3 place;
varying vec3 local;
varying vec3 eye;

void vertex(){
    local=VERTEX;
    place=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    eye=transpose(mat3(MODEL_MATRIX))*(CAMERA_POSITION_WORLD-place);
}
// Integral of a periodic pulse. Using the actual angular extent prevents
// aliasing even if a wheel travels several spoke intervals in a single frame.
float area(float phase,float width){
    float q=phase+.5+width;
    return floor(q)*2.*width+min(fract(q),width*2.);
}
float coverage(float phase,float angle,float width){
    return (area(phase+.5*angle,width)-area(phase-.5*angle,width))/angle;
}
void fragment(){
    vec3 d=normalize(eye);
    vec2 spoke=normalize(local.yz);
    float count=(six?6.:(pairs?7.:10.))/TAU;
    vec2 tangent=vec2(-spoke.y,spoke.x);
    float wall=clamp(UV2.x*dot(d.yz,tangent)/max(.19,abs(d.x)), -.064,.064);
    float projected=atan(wall/UV2.y)*.42;
    float lead=six?.121:(pairs?-.079*smoothstep(.065,.134,UV2.y):.0);
    float u=(atan(local.z,local.y)+lead-projected)*count;
    float theta=max(sweep*count,.003);
    float bevel=.226*abs(projected);
    float outer=min(.497,(UV.x+bevel)*count);
    float inner=max(0.,(UV.y-bevel)*count);
    float covered_area=coverage(u,theta,outer)-coverage(u,theta,inner);
    float front_area=coverage(u+projected*count,theta,UV.x*count)-coverage(u+projected*count,theta,UV.y*count);
    float power=mix(.313,1.,clamp(front_area/max(.001,covered_area),0.,1.));
    float satin=.5+.5*cos(UV2.y*406.);
    vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
    vec3 scene=vec3(.164,.172,.18)*light_scale;
    if(has_scene){
        scene=environment_color(place,normalize(r),studio,.013,light_scale);
        RADIANCE=vec4(scene,.817);
    }
    ALBEDO=tint.rgb*power*(.894+.068*satin);
    ROUGHNESS=finish+.093;
    METALLIC=.739;
    SPECULAR=.531;
    EMISSION=(scene*.037+tint.rgb*.049*light_scale)*power;
    ALPHA=clamp(covered_area*1.06,.0,1.)*smoothstep(.057,.183,sweep);
}
