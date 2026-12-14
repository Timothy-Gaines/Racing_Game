shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://puddles.gdshaderinc"
#include "res://projectors.gdshaderinc"
uniform sampler2D aggregate : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patches : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mineral : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool coastal=false;
uniform bool desert=false;
uniform bool wet=false;
uniform float circuit_length=2987.175;
varying vec3 world;
float band(float x,float half_width,float aa){
    return 1.-smoothstep(half_width-aa,half_width+aa,abs(x));
}
float mask(vec2 p,vec2 extent,vec2 aa){
    return band(p.x,extent.x,aa.x)*band(p.y,extent.y,aa.y);
}
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
#include "res://skylight.gdshaderinc"
void fragment(){
    // X across the raceway, s measured along the centreline in metres.
    float x=UV.x-7.25;
    float s=UV.y;
    float z=s>circuit_length*.5?s-circuit_length:s;
    float off=abs(x);
    float dist=length(VERTEX);
    float lane=1.-smoothstep(7.23,7.26,off);
    vec2 aa=clamp(fwidth(UV)*.531,vec2(.0024),vec2(.226,.628));
    vec2 p=vec2(x,s);
    vec3 a=texture(aggregate,p/2.18).rgb;
    vec3 b=texture(aggregate,vec2(-s,x)*.327+vec2(.627,.187)).rgb;
    vec3 chip=texture(aggregate,p*1.183).rgb;
    vec3 scars=texture(patches,p*vec2(.0813,.0574)).rgb;
    vec3 old=texture(patches,p*vec2(.163,.133)+vec2(.878,.711)).rgb;
    vec3 wide=texture(patches,world.xz*.0193).rgb;
    vec3 longgrain=texture(mineral,p*vec2(.354,.123)).rgb;
    float variation=clamp(.46+1.61*(scars.r-.47),.156,.832);
    float stone=mix(a.r,b.r,.671*variation)*.824+chip.r*.176;
    float speckle=(stone-.476)*1.735+(chip.r-.477)*.257;
    float cracks=clamp(scars.b*.895+old.b*.56,0.,1.)*smoothstep(.194,.54,wide.r);
    // The two strips of the racing line reach the apex before moving out
    // towards the next bend. Braking leaves narrower, darker locked streaks.
    float offset=(COLOR.r-.5)*8.;
    float race=x-offset+.19*sin(s*.092)+.39*sin(s*.0397);
    float brake=COLOR.g;
    float d=abs(race+.036*(longgrain.g-.5))-.807;
    float line=band(d,.527,.584)*lane;
    float rubber=band(race,1.63,1.417)*lane;
    float load=(scars.g-.5)*.52+.923;
    float downhill=abs(race+.352+.23*sin(.078*s))-.821;
    float lock=band(d,.119,aa.x+.061)*smoothstep(.235,.57,old.g+.12)*brake;
    float scuff=band(downhill,.134,aa.x+.037)*brake*smoothstep(.294,.553,longgrain.b);
    float collector=band(abs(race)-2.51,.638,1.325)*brake;
    float marbles=collector*smoothstep(.605,.731,chip.r+old.b*.19);
    float drift=band(abs(x+.214*sin(s*.067)+1.16*sin(s*.042))-.81,.136,aa.x+.04);
    drift*=exp(-abs(z+13.)*.064)*smoothstep(.227,.555,old.g);
    // Butt joints, cold joints between paving passes and sealed edges.
    float bend=.009*sin(s*1.953)+.031*sin(s*.374)+.034*(old.r-.48);
    float joint=band(abs(x+bend)-3.571,.018,.011+aa.x);
    float seam=band(abs(x+bend)-6.874,.011,.006+aa.x);
    float lane_tint=sign(x)*.017+smoothstep(3.538,3.596,abs(x+bend))*.078;
    float strip=fract((s+.049*scars.r+1.16)/92.471);
    float cut=band((strip-.5)*92.471,.049,aa.y+.023);
    float repair=smoothstep(.835,.961,texture(patches,p*.0091).r+.187);
    float edge=smoothstep(4.53,7.181,off);
    float toner=1.+(scars.r-.47)*.344+(wide.r-.47)*.341+(old.r-.47)*.181+lane_tint;
    toner+=(scars.g-.49)*(.11+.13*brake)+.108*edge-.128*repair;
    toner*=1.+speckle;
    toner*=1.-(.192*rubber+.105*line+.186*brake*line+.217*lock+.33*scuff+.416*marbles+.319*drift)*load;
    toner*=1.-.298*joint-.23*seam-.246*cut-.516*cracks;
    vec3 base=mix(vec3(.0617,.0635,.068),vec3(.078,.078,.079),edge);
    if(coastal){base*=vec3(.893,.966,1.022);}
    vec3 color=base*clamp(toner,.136,2.482);
    if(desert){
        color*=vec3(1.05,1.,.97);
        float dust=smoothstep(6.13,7.64,off+.648*(scars.r-.41)+.326*(wide.r-.452));
        color=mix(color,vec3(.251,.138,.072)*toner,.411*dust);
    }
    // Paved runoff has its own pigment and the same mineral beneath it.
    float apron=1.-lane;
    float run=apron*smoothstep(7.372,7.733,off)*smoothstep(0.,6.,max(z-170.,-z-114.));
    if(coastal){
        float hatch=band(fract((x*sign(x)+s)*.292)*3.425-1.71,.275,aa.x+aa.y+.022);
        color=mix(color,vec3(.018,.147,.196)*(.76+.21*toner),run*.87);
        color+=vec3(.087,.122,.139)*hatch*run*smoothstep(8.51,8.87,off);
        float drain=band(off-10.766,.189,aa.x+.016);
        float rib=band(fract(s*6.89)-.5,.113,.096);
        color=mix(color,vec3(.016,.024,.027)*(.448+rib),drain*(1.-smoothstep(43.,76.,dist)));
    }
    float edge_alpha=band(off-7.047,.092,aa.x+.003);
    float paint=edge_alpha;
    float black=0.;
    float red=0.;
    float grid_x=abs(x)-3.;
    float start= -z-3.0-step(0.,x)*3.43;
    float segment=mod(start+3.46,6.92)-3.46;
    float enabled=step(-2.,start)*step(start,78.);
    float front=mask(vec2(grid_x,segment),vec2(1.332,.062),aa)*enabled;
    float sleeves=mask(vec2(abs(grid_x)-1.268,segment-.444),vec2(.058,.491),aa)*enabled;
    red=mask(vec2(grid_x,segment+.39),vec2(.566,.055),aa)*enabled;
    paint=max(paint,max(front,sleeves));
    // Two continuous anti-aliased rows at the finish, no floating polygons.
    float finish=mask(vec2(x,z-.45),vec2(7.2,.45),aa);
    float check=sin((x+7.2)*6.981317)*sin(z*6.981317);
    float pattern=smoothstep(-.046-aa.y*3.,.046+aa.y*3.,check);
    paint=max(paint,finish*pattern);
    black=finish*(1.-pattern);
    float fleck=smoothstep(.145,.371,stone+.123*(old.r-.512));
    float abrasion=clamp(.784+.33*(longgrain.r-.41)+.6*speckle-.288*drift-.217*brake*line-.42*cracks,.212,1.17);
    float pigment=mix(.532,1.,fleck);
    color=mix(color,vec3(.754,.748,.704)*abrasion,paint*pigment);
    color=mix(color,vec3(.719,.071,.019)*abrasion,red*pigment);
    color=mix(color,vec3(.008,.01,.013)*(.763+stone),black*pigment);
    float markings=max(paint,max(red,black));
    float gloss=clamp(.704-.148*rubber-.075*line-.132*markings-.137*cracks-.109*lock+.124*(a.r-.476),.389,.928);
    float strength=.916-.24*markings-.094*rubber;
    float reflection=.344+.126*rubber;
    float coat=.031+.083*line+.104*rubber;
    float coat_blur=.321;
    vec3 returned=vec3(.0);
    vec2 waves=vec2(.0);
    if(wet){
        // Pooled water slowly replaces the stone normal. Cars have swept a
        // drier two-track path but the rain has filled the low outer edge.
        float basin=.5+.398*(scars.r-.46)+.308*(old.r-.46)+.226*(longgrain.r-.47)+.113*(longgrain.g-.52);
        basin+=.071*edge+.092*joint+.048*cracks-.114*line-.047*rubber;
        float puddle=smoothstep(.508,.612,basin);
        float water=clamp(.73+.313*puddle-.237*line+.416*(basin-.5),.38,1.);
        if(rain_time>=0. && dist<16.){
            float visibility=coastal?smoothstep(9.,13.,abs(world.x-540.))+smoothstep(46.,65.,abs(world.z+411.)):1.;
            if(desert){
                float arch=(1.-smoothstep(12.,18.,abs(world.x)))*smoothstep(222.,239.,-world.z)*(1.-smoothstep(274.,290.,-world.z));
                visibility*=1.-arch;
            }
            waves=rainfall(world.xz,puddle*(1.-smoothstep(6.,16.,dist))*clamp(visibility,0.,1.));
        }
        color*=mix(vec3(.949,.974,.982),vec3(.273,.312,.367),water);
        gloss=mix(gloss*.714,.046,water);
        coat=.593+.333*puddle;
        coat_blur=.043+.146*(1.-water);
        reflection=.48+.116*water;
        strength=mix(.522,.016,water);
        if(planar && distance(CAMERA_POSITION_WORLD,mirror_source)<.46 && dist<67.){
            vec4 image=puddle_car(SCREEN_UV,water,gloss,dist,scars,old,a.gb-.5+waves*.674);
            float pressure=pow(1.-min(1.,abs(dot(NORMAL,VIEW))),2.7);
            float mirror=mix(.053,.814,pressure)*pow(water,1.87);
            float shade=1.-image.a*mix(.11,.84,water);
            float hot=clamp(image.r-1.49*max(image.g,image.b),.0,1.);
            color*=mix(.364,1.,shade);
            reflection*=shade;
            coat*=shade;
            returned=image.rgb*mirror*1.276+hot*vec3(.611,.019,.008)*water;
        }
    }
    vec2 n=mix(a.gb-.5,vec2(b.b-.5,.5-b.g),variation*.43)+.27*(chip.gb-.5);
    NORMAL_MAP=vec3(n*strength+.5+waves*.076,1.);
    NORMAL_MAP_DEPTH=1.;
    ALBEDO=sky_filter(world)*color;
    if(dipped>.0001 && dist<91.){returned+=projector_light(world,color,stone,coat);}
    EMISSION=returned;
    SPECULAR=reflection;
    ROUGHNESS=gloss;
    CLEARCOAT=coat;
    CLEARCOAT_ROUGHNESS=coat_blur;
    AO=clamp(.972+.46*(stone-.442)-.127*cracks,.665,1.);
}
