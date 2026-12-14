shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://clearcoat.gdshaderinc"
#include "res://surround.gdshaderinc"
uniform bool studio=false;
uniform float light_scale=1.;
varying vec3 place;
// Local coordinates in metres. The weave stays attached through body roll
// and steering. Its contrast fades when a pixel contains several yarns.
uniform int finish=0;
instance uniform float disc_celsius=46.;
uniform vec4 base_color:source_color=vec4(.07,.075,.078,1.);
uniform sampler2D mineral:repeat_enable,filter_linear_mipmap_anisotropic;
varying vec3 loc;
varying vec3 face;

void vertex(){
    loc=VERTEX;
    place=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    face=NORMAL;
}
void fragment(){
    vec3 dr=abs(face);
    vec2 p=dr.x>max(dr.y,dr.z)?loc.zy:(dr.y>dr.z?loc.xz:loc.xy);
    float footprint=length(fwidth(p));
    vec3 grain=texture(mineral,p/.184).rgb;
    vec3 noise=texture(mineral,p/.773).rgb;
    vec3 sheen=base_color.rgb;
    if(finish==0){
        // 2 by 2 twill, oriented diagonally to the length of the part.
        vec2 uv=vec2(p.x-p.y,p.y+p.x)*162.3;
        vec2 cell=floor(uv);
        vec2 frac=fract(uv);
        float over=step(2.,mod(cell.x+cell.y,4.));
        float w=mix(frac.x,frac.y,over);
        float thread=sin(w*3.14159);
        float resolve=1.-smoothstep(.0016,.0041,footprint);
        float pattern=((.69+.62*over)*(.23+thread)-.81)*resolve;
        ALBEDO=sheen*(1.+pattern*.58+.157*(noise.r-.5));
        METALLIC=.341;
        ROUGHNESS=.335+.117*pattern;
        SPECULAR=.311;
        CLEARCOAT=studio?.0:.814;
        CLEARCOAT_ROUGHNESS=.177;
        vec3 ray=normalize(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL));
        float edge=pow(1.-abs(dot(NORMAL,VIEW)),3.);
        vec3 room=vec3(.0);
        if(has_scene){
            room=environment_color(place,ray,studio,.0058,light_scale);
            RADIANCE=vec4(room,.831);
        }
        if(studio){
            room+=strips(place,ray,.066)*1.72;
            room+=vec3(.16,.194,.231)*smoothstep(-.241,.607,ray.y);
        }
        EMISSION=room*(.056+.152*edge)*(.93+pattern*.36);
        EMISSION+=sheen*(.136+.217*pattern)*(studio?1.:light_scale);
    }else if(finish==1){
        // Moulded rubber, slightly burnished shoulders, matte rolling surface.
        float shoulder=smoothstep(.301,.332,length(loc.yz));
        float angle=atan(loc.y,loc.z);
        vec2 uv=vec2(angle*.132,loc.x);
        vec2 rib=texture(mineral,uv/.293).gb;
        float side=1.-shoulder;
        float fine=1.-smoothstep(.00067,.003,footprint);
        float ridge=side*sin(length(loc.yz)*3021.)*fine;
        float scuff=.21*noise.r+.35*grain.g+.44*rib.x;
        ALBEDO=sheen*(.611+.754*scuff+.071*ridge+.211*shoulder);
        ROUGHNESS=.521+.124*scuff+.082*shoulder+.03*ridge;
        METALLIC=0.;
        SPECULAR=.261;
    }else if(finish==2){
        // Fine grooves in the swept band of each brake disc.
        float r=length(loc.yz);
        float cut=sin(r*3513.+noise.r*.78)*.086*(1.-smoothstep(.0006,.0022,footprint));
        float band=smoothstep(.122,.128,r)*(1.-smoothstep(.175,.182,r));
        ALBEDO=sheen*(.625+.455*band+.18*grain.b+cut)*mix(vec3(.937,.784,.702),vec3(1.),band);
        METALLIC=.789;
        ROUGHNESS=.402-.134*cut+.071*noise.r;
        SPECULAR=.387;
        float hot=smoothstep(416.,746.,disc_celsius);
        float fire=smoothstep(725.,935.,disc_celsius);
        vec3 thermal=vec3(1.0,.022,.003)*hot*hot*1.32;
        thermal+=vec3(1.8,.505,.043)*fire;
        EMISSION=thermal*(.281+.819*band+cut);
    }else{
        // The fleece of the cuff, woven aramid and micro-perforated
        // leather each need a different return at grazing incidence.
        float suit=finish==5?1.:0.;
        float fabric=finish==4 || finish==6 || finish==5?1.:0.;
        float detail=1.-smoothstep(.00058,.00154,footprint);
        vec2 yarns=vec2(p.x+p.y,p.y-p.x);
        float seat=fabric*sin(yarns.x*4189.)*sin(yarns.y*3231.)*detail;
        float g=grain.g*.452+grain.b*.41+noise.r*.138;
        float angle=1.-clamp(abs(dot(normalize(NORMAL),VIEW)),0.,1.);
        float edge=pow(angle,3.);
        float spec_grain=g-.51;
        ALBEDO=sheen*(1.+.694*spec_grain+.216*seat);
        ROUGHNESS=.628+fabric*.159+.285*spec_grain-.026*seat;
        SPECULAR=.297-.129*fabric;
        METALLIC=.011;
        if(finish==7){
            // Twin offset rows of perforations in the leather wrapping.
            float theta=atan(loc.y,loc.x);
            float handle=smoothstep(.102,.141,length(loc.xy))*(1.-smoothstep(.75,.93,abs(sin(theta))));
            float roll=atan(loc.z-.002,length(loc.xy)-.166);
            vec2 dots=vec2(theta*42.,roll*4.);
            dots.x+=.5*mod(floor(dots.y),2.);
            float radius=length(fract(dots)-vec2(.5));
            float pin=(1.-smoothstep(.11,.209,radius))*handle*(1.-smoothstep(.00081,.00225,footprint));
            ALBEDO*=1.-pin*.741;
            ROUGHNESS=.589+.223*spec_grain+.131*pin;
            SPECULAR=.313-.209*pin;
        }
        if(suit>.5){
            float seam=abs(abs(loc.x)-.016);
            float across=1.-smoothstep(.00045,.00135,seam);
            float y=loc.y+.0019*cos(loc.z*71.);
            float trim=(1.-smoothstep(.0024,.0033,abs(y-.232)))+.55*(1.-smoothstep(.00081,.00155,abs(y-.24)));
            ALBEDO=mix(ALBEDO,vec3(.069,.088,.132),across*.533);
            ALBEDO=mix(ALBEDO,vec3(.761,.34,.044)*(.967+.22*seat),trim);
        }
        float nap=(.0081+.0139*fabric)*edge*(1.+.436*spec_grain);
        EMISSION=(vec3(.886,.907,1.)*nap+ALBEDO*(.04+fabric*.042))*light_scale;
        vec3 tangent=normalize(cross(NORMAL,abs(NORMAL.y)<.96?vec3(0.,1.,0.):vec3(1.,0.,0.)));
        NORMAL=normalize(NORMAL+.042*(tangent*(grain.g-.5)+cross(NORMAL,tangent)*(grain.b-.5)));
    }
    float cavity=.128+.872*COLOR.r;
    ALBEDO*=cavity;
    EMISSION*=cavity;
    AO=cavity;
}
