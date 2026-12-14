shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://surround.gdshaderinc"
#include "res://clearcoat.gdshaderinc"
uniform vec4 tint:source_color=vec4(.5,.49,.47,1.);
uniform float roughness=.224;
uniform float metal=.87;
uniform bool studio=false;
uniform float light_scale=1.;
uniform bool turned=false;
uniform bool engine=false;
uniform float cast_grain=0.;
uniform bool door_mirror=false;
uniform bool solis=false;
varying vec3 lens_axis;
varying vec3 place;
varying vec3 local;
void vertex(){
    local=VERTEX;
    lens_axis=vec3(0.);
    if(door_mirror){
        // A shallow convex lens, independent of the radial fan topology.
        float side=sign(VERTEX.x);
        vec2 offset=vec2(abs(VERTEX.x),VERTEX.y)-(solis?vec2(1.041,.844):vec2(.98,.947));
        lens_axis=MODEL_NORMAL_MATRIX*normalize(vec3(side*((solis?.16:.259)+.916*offset.x),1.09*offset.y,1.));
        if(solis && abs(VERTEX.x)<.4){lens_axis=MODEL_NORMAL_MATRIX*NORMAL;}
    }
    place=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
    vec3 n=normalize(NORMAL);
    float face=clamp(abs(dot(n,VIEW)),0.,1.);
    vec3 r=normalize(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n));
    float edge=pow(1.-face,4.);
    if(door_mirror){
        vec3 line=mat3(INV_VIEW_MATRIX)*(-VIEW);
        r=reflect(line,normalize(lens_axis));
    }
    float d=length(local.yz);
    float grooves=(1.-smoothstep(.0005,.003,fwidth(d)))*sin(d*3360.);
    float flake=fract(sin(dot(floor(local*1041.),vec3(17.331,48.313,21.714)))*7643.421)-.5;
    float grain=flake*(1.-smoothstep(.0006,.0025,length(fwidth(local))));
    float sheen=turned?.073*grooves:.059*grain;
    vec3 color=tint.rgb*(.963+sheen);
    ALBEDO=color;
    METALLIC=metal;
    ROUGHNESS=roughness+.357*sheen;
    SPECULAR=.51;
    CLEARCOAT=studio?.0:.51;
    CLEARCOAT_ROUGHNESS=.157;
    float occlusion=mix(.16,1.,COLOR.r);
    if(!engine){
        ALBEDO*=occlusion;
        AO=occlusion;
    }
    if(engine){
        occlusion=COLOR.r;
        float grit=(grain-.42)*cast_grain;
        ALBEDO*=occlusion*(.91+.41*grit);
        ROUGHNESS=clamp(roughness+.184*grit,.135,.631);
        SPECULAR=.39;
        CLEARCOAT=.18-.143*cast_grain;
        NORMAL=normalize(n+vec3(grit*.102,-grit*.055,.0));
    }
    float intensity=studio?1.0:light_scale;
    vec3 ambient=mix(vec3(.081,.083,.091),vec3(.527,.614,.743),smoothstep(-.65,.79,r.y));
    vec3 scene=ambient*intensity;
    if(has_scene){
        vec3 sample_color=environment_color(place,r,studio,.0063+.022*roughness,light_scale);
        scene=mix(scene,sample_color,studio?.635:.834);
        if(studio)scene+=strips(place,r,.091+.284*roughness)*1.922;
        RADIANCE=vec4(scene*occlusion,studio?.98:.91);
    }
    if(door_mirror && has_scene){
        vec3 view=environment_color(place,r,studio,.0012,light_scale);
        if(studio)view=view*1.472+vec3(.063,.079,.096)*smoothstep(-.53,.49,r.y);
        // Polished silver under slightly blue glass.
        scene=view*vec3(.846,.939,1.);
        color=vec3(.036,.049,.064);
        ALBEDO=color;
        RADIANCE=vec4(vec3(.013),1.);
    }
    float anis=exp(-abs(r.y-.112)*13.);
    EMISSION=color*intensity*(.033+.054*anis)+scene*(.028+.032*edge)*(.52+.48*sqrt(max(.0,color.g)));
    EMISSION*=occlusion*(engine?.65:1.);
    if(door_mirror && has_scene)EMISSION+=scene*.704;
}
