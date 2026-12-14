shader_type spatial;
render_mode cull_disabled;
uniform sampler2D road:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D damage:filter_linear_mipmap_anisotropic,repeat_enable;
uniform bool wet=false;
void fragment(){
    vec2 tile=UV*.572;
    vec3 surface=texture(road,tile).rgb;
    vec3 worn=texture(damage,tile*vec2(.671,.168)).rgb;
    float a=abs(fract(UV.x*.611+UV.y*.049+.013*sin(UV.y*18.)+.067*worn.r)-.416);
    float rubber=(1.-smoothstep(.029,.156,a))*smoothstep(.293,.571,worn.g);
    float part=abs(fract(UV.y*.5+.5)-.5);
    float joint=1.-smoothstep(.001,.01+min(.05,fwidth(UV.y)*.316),part);
    float chip=smoothstep(.603,.826,surface.r+.339*(worn.r-.256))*.65;
    float fade=clamp(.935+.734*(surface.r-.49)+.335*(worn.r-.5)-.381*rubber-.249*worn.b,.13,1.24);
    vec3 paint=mix(COLOR.rgb,vec3(.114,.117,.113),chip);
    ALBEDO=paint*fade*(1.-joint*.67)*(wet?.714:1.);
    NORMAL_MAP=vec3(surface.gb,1.);
    NORMAL_MAP_DEPTH=wet?.235:.747;
    ROUGHNESS=(wet?.174:.606)+.159*(surface.r-.3);
    CLEARCOAT=wet?.751:.044;
    CLEARCOAT_ROUGHNESS=wet?.109:.296;
}
