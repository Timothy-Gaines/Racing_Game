shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://clearcoat.gdshaderinc"
#include "res://beads.gdshaderinc"
#include "res://surround.gdshaderinc"
#include "res://swept.gdshaderinc"
#include "res://numbers.gdshaderinc"
uniform bool solis=false;
uniform bool engine_lid=false;
uniform bool moving_blades=false;
uniform bool studio=false;
uniform bool water=false;
uniform float night_fade=1.;
varying vec3 place;
varying vec3 local;
void vertex(){
    place=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    local=VERTEX;
}
void fragment(){
    vec3 r=normalize(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL));
    float f=clamp(abs(dot(VIEW,NORMAL)),0.,1.);
    float rim=pow(1.-f,4.1);
    float side=smoothstep(.565,.711,abs(local.x));
    float tint=side*.166+.165*smoothstep(.457,.61,local.z);
    vec3 glint=studio?strips(place,r,.047):vec3(.0);
    ALBEDO=vec3(.009,.016,.023);
    SPECULAR=.623;
    METALLIC=.326;
    ROUGHNESS=.104+.042*side;
    CLEARCOAT=studio?.0:.16;
    CLEARCOAT_ROUGHNESS=.081;
    EMISSION=studio?glint*(.421+.741*rim)*mix(1.,.489,side):vec3(.023,.042,.057)*smoothstep(.009,.53,r.y)*night_fade;
    if(has_scene){
        vec3 room=environment_color(place,r,studio,.00124,night_fade);
        RADIANCE=vec4(room,.914);
        EMISSION+=room*((studio?.136:.055)+.247*rim);
    }
    float water_alpha=0.;
    if(water && !studio){
        vec3 b=water_beads(vec2(mix(local.x,local.z,side),local.y*1.61));
        if(moving_blades){
            float age=wipe_age(vec2((UV.x-.5)*1.6,UV.y));
            b*=smoothstep(.023,.662,age)*moisture;
        }
        vec3 t=normalize(cross(NORMAL,vec3(.0,1.,.0)));
        NORMAL=normalize(NORMAL+.248*(t*b.x+cross(t,NORMAL)*b.y));
        water_alpha=.181*b.z;
        EMISSION+=b.z*vec3(.049,.077,.081)*night_fade;
    }
    ALPHA=clamp(.553+tint+.379*rim+water_alpha,.1,.97);
    if(engine_lid){
        ALPHA=clamp(.194+.451*rim+water_alpha,.16,.851);
        EMISSION*=.49;
        ROUGHNESS=.065;
    }else if(solis){
        ALPHA=clamp(.469+tint+.402*rim+water_alpha,.39,.937);
    }
    // Permits identification in the mirror or when following close behind.
    if(!solis && entrant>=0 && local.z>.85 && side<.86){
        vec3 ink=number_mask(vec2(local.x-.415,(local.z-1.156)*1.23)/vec2(.224,.222),entrant);
        float coverage=clamp(dot(ink,vec3(1.)),0.,1.);
        ALBEDO=mix(ALBEDO,vec3(.934,.912,.876)*ink.r+vec3(.008,.012,.02)*ink.g+race_accent.rgb*ink.b,coverage);
        ROUGHNESS=mix(ROUGHNESS,.39,coverage);
        EMISSION=mix(EMISSION,vec3(.083*ink.r),coverage);
        ALPHA=mix(ALPHA,1.,coverage);
    }
}
