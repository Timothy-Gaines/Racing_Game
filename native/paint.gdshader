shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://clearcoat.gdshaderinc"
#include "res://vinyl.gdshaderinc"
#include "res://beads.gdshaderinc"
#include "res://surround.gdshaderinc"
uniform vec4 pigment: source_color = vec4(.04,.305,.66,1.);
uniform float light_scale = 1.;
uniform bool studio=false;
uniform bool water=false;
uniform float metal=.6;
varying vec3 local;
varying vec3 place;
varying vec3 axis;
float grain(vec3 p){
    p=fract(p*.1031);
    p+=dot(p,p.yxz+33.33);
    return fract((p.x+p.y)*p.z);
}
void vertex(){
    local=VERTEX;
    place=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    axis=NORMAL;
}
#include "res://skylight.gdshaderinc"
void fragment(){
    vec3 n=normalize(NORMAL);
    float face=clamp(abs(dot(n,VIEW)),0.,1.);
    vec3 r=normalize(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n));
    float edge=pow(1.-face,4.);
    // Flake contrast dies away before it aliases to a noisy silhouette.
    float detail=1.-smoothstep(.0011,.007,length(fwidth(local)));
    float flake=grain(floor(local*1260.));
    float scintillation=(flake-.5)*detail;
    float falloff=clamp(.449+.748*smoothstep(.048,.977,local.y),.42,1.);
    float shade=clamp(.448+.586*face+.071*axis.y,.4,1.24);
    vec3 paint=pigment.rgb*(shade+.34*scintillation)*falloff;
    vec3 tone=mix(vec3(1.),vec3(.792,.948,1.164),1.-face);
    vec3 glint=studio?strips(place,r,.039):vec3(.0);
    // A deeper basecoat emerges on surfaces facing away from the key.
    // The clear layer remains spectrally neutral at grazing angles.
    float tint=solis?smoothstep(.28,.572,pigment.r-pigment.g):.0;
    float flop=clamp(.818-.611*axis.y-.264*face,0.,1.);
    vec3 ember=mix(vec3(1.),vec3(.966,.863,.674),tint*(.415+.585*flop));
    ALBEDO=paint*tone*ember;
    SPECULAR=.507;
    METALLIC=metal;
    ROUGHNESS=(studio?.234:.18)+.071*scintillation;
    CLEARCOAT=studio?0.:1.;
    CLEARCOAT_ROUGHNESS=studio?.125:.079;
    vec3 shine=vec3(.00186);
    if(studio){
        vec3 base=vec3(.372,.389,.412)+vec3(.12,.155,.167)*sqrt(pigment.rgb);
        float grazing=pow(1.-face,2.94);
        shine=glint*(.943+2.078*grazing)*base;
        // Broad reflected walls, a feathered bright horizon under the
        // clerestory, then the dark plinth at waist level.
        float band=exp(-abs(r.y-.211)*10.28);
        float wash=exp(-abs(r.y+.336)*5.65);
        float rim=pow(1.-face,1.584);
        float lift=smoothstep(.066,.561,r.y);
        vec3 bounce=vec3(.931,1.04,.926)*pigment.rgb*ember;
        shine+=bounce*(.075*lift+.019+.28*band+.126*wash)*falloff;
        shine+=bounce*rim*(.108+.221*band)*smoothstep(.04,.23,local.y);
        shine+=vec3(.168,.198,.241)*band*(.131+edge)*smoothstep(.02,.77,local.y);
        shine+=vec3(.121,.13,.154)*wash*(.028+.274*rim);
        float side=exp(-abs(r.y-.032)*22.5);
        shine+=vec3(.057,.066,.083)*side*(.19+grazing);
        // Subtle bronze flop and aluminium flake in the orange pigment.
        shine+=.029*scintillation*max(vec3(0.),bounce)*falloff;
        ALBEDO*=.79+.128*lift+.23*band+.117*wash;
        // Keep the indirect field from filling occluded lower bodywork.
        float lower=.56+.44*smoothstep(.115,.72,local.y);
        shine=mix(shine*lower,shine,smoothstep(.044,.433,length(glint)));
        ALBEDO*=.794+.206*smoothstep(.26,.82,local.y);
        ALBEDO*=vec3(.923,1.026,.948);
    }else{
        shine+=paint*.031*light_scale;
        shine+=paint*(.068+.037*edge)*(1.-smoothstep(.34,.615,light_scale));
        // Fresnel response in the clear layer remains neutral over every pigment.
        float horizon=exp(-abs(r.y-.187)*10.7);
        shine+=vec3(.053,.066,.081)*horizon*(.404+edge)*light_scale;
    }
    if(livery!=0 || entrant>=0){
        vec4 vinyl=team_ink(local);
        ALBEDO=mix(ALBEDO,vinyl.rgb*mix(.64,1.,falloff),vinyl.a);
        ROUGHNESS=mix(ROUGHNESS,.357,vinyl.a);
        METALLIC=mix(METALLIC,.064,vinyl.a);
        CLEARCOAT=mix(CLEARCOAT,studio?.0:.224,vinyl.a);
        shine*=1.-.72*vinyl.a;
    }
    if(water && !studio){
        vec3 ax=abs(axis);
        vec2 surface=ax.x>max(ax.y,ax.z)?local.zy:(ax.y>ax.z?local.xz:local.xy);
        vec3 beads=water_beads(surface);
        vec3 tangent=normalize(cross(n,abs(n.y)<.92?vec3(0.,1.,0.):vec3(1.,0.,0.)));
        NORMAL=normalize(n+.183*(tangent*beads.x+cross(n,tangent)*beads.y));
        ROUGHNESS-=.087*beads.z;
        CLEARCOAT_ROUGHNESS=.079;
        shine+=vec3(.031,.048,.056)*beads.z*light_scale;
    }
    if(has_scene){
        vec3 scene=environment_color(place,r,studio,studio?.00213:.00293,light_scale);
        RADIANCE=vec4(scene,studio?.89:.862);
        float cover=mix(.74,1.,edge)*smoothstep(.017,.38,local.y);
        // The colored metallic base reflects broad, soft wall shapes.
        // A narrower neutral lobe on top retains tall window edges.
        vec3 under=pigment.rgb*sqrt(max(vec3(.00001),scene))*metal;
        shine+=(scene*((studio?.205:.083)+.111*edge)+under*(studio?.31:.104))*cover;
    }
    float cavity=clamp(COLOR.r,.52,1.);
    ALBEDO*=cavity*(studio?vec3(1.):sky_filter(place));
    AO=cavity;
    EMISSION=shine*cavity;
}
