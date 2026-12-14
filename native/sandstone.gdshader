shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// RGB holds pigment, d/dx and d/dy from the same eroded relief.
uniform sampler2D bedding : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D mineral : filter_linear_mipmap,repeat_enable;
uniform bool wet=false;
uniform bool far_field=false;
varying vec3 stone;
varying vec3 up;

void vertex(){
    stone=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    up=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

#include "res://skylight.gdshaderinc"
void fragment(){
    vec3 n=normalize(up);
    vec3 ray=stone-CAMERA_POSITION_WORLD;
    float view_dist=length(ray);
    vec3 weight=pow(abs(n),vec3(4.));
    weight/=max(.00001,weight.x+weight.y+weight.z);
    // Regional uplift and secondary cross-bedding are continuous across
    // neighbouring pieces, including the underside of the stone arch.
    float bed=stone.y+stone.x*.037+stone.z*.016;
    vec2 basin=stone.xz*vec2(.00323,.00461)+vec2(.219,.031);
    vec3 sediment=texture(mineral,basin).rgb;
    bed+=sediment.r*1.81+sin(stone.x*.048+stone.z*.059)*.47;
    vec3 grain=texture(mineral,vec2((stone.x-stone.z*.71-stone.y*.089)*.018,bed*.013)).rgb;
    float rim=smoothstep(.772,.924,n.y);
    vec2 level=vec2(-bed*.03981,-bed*.07716);
    vec3 east=texture(bedding,vec2(stone.z*.033,level.x)).rgb;
    vec3 west=texture(bedding,vec2(stone.x*.0432,level.x)).rgb;
    vec3 roof=texture(bedding,stone.xz*.03816).rgb;
    float luster=dot(weight,vec3(east.r,roof.r,west.r));
    vec3 relief=vec3(.0,east.b-.5,east.g-.5)*weight.x+
                vec3(west.g-.5,west.b-.5,.0)*weight.z+
                vec3(roof.g-.5,.0,roof.b-.5)*weight.y;
    float bands=bed*.018;
    float pale=smoothstep(.18,.32,fract(bands))*(1.-smoothstep(.334,.363,fract(bands)));
    float seam=smoothstep(.72,.735,fract(bands))*(1.-smoothstep(.742,.79,fract(bands)));
    float warm=clamp(.361+(sediment.g-.5)*1.8+(grain.r-.49)*1.18+.39*COLOR.r,.0,1.);
    vec3 rock=mix(vec3(.221,.078,.043),vec3(.428,.155,.069),warm);
    rock=mix(rock,vec3(.503,.237,.115),pale*.493);
    float leach=smoothstep(.63,.827,grain.b);
    // Iron-rich bedding, bleached sediment caps and vertical rain streaks.
    float washes=smoothstep(.32,.69,texture(bedding,vec2(dot(stone.xz,vec2(.072,.049)),bed*.0037)).r);
    float strata=sin(bed*1.87+grain.b*.33)*.038+sin(bed*.44)*.066;
    rock=mix(rock,vec3(.53,.299,.162),.41*smoothstep(.14,.31,fract(bed*.032+grain.b*.038)));
    rock*=1.+strata-.19*washes-seam*.27-leach*.259;
    vec3 scatter=vec3(.452,.255,.125);
    rock=mix(rock,scatter,clamp(.66*rim+.42*(1.-smoothstep(.03,.19,COLOR.b)),.0,.8));
    float face=clamp(.546+.463*COLOR.g-.24*smoothstep(.0,.88,-n.y),.28,1.);
    float tint=.231+1.433*luster+.542*(sediment.r-.5)+.314*(grain.r-.46);
    if(!far_field){
        vec3 small=texture(bedding,vec2((.713*stone.z+stone.x)*.106,level.y)).rgb;
        tint+=(small.r-.49)*(.614-.503*smoothstep(45.,136.,view_dist));
        relief.y+=(small.b-.5)*.431;
        tint+=.066*(grain.g-.5);
    }
    // Derivatives of the vertical texture have the opposite Y direction.
    relief.y=-relief.y;
    relief-=dot(n,relief)*n;
    vec3 real_n=normalize(n+relief*(.755-.463*smoothstep(80.,455.,view_dist)));
    NORMAL=normalize((VIEW_MATRIX*vec4(real_n,.0)).xyz);
    float occlusion=clamp(face*(.659+.671*luster),.267,1.);
    ALBEDO=sky_filter(stone)*rock*clamp(tint,.131,1.84)*face*(wet?.654:1.);
    AO=occlusion;
    ROUGHNESS=wet?.637:.904;
    SPECULAR=wet?.36:.184;
}
