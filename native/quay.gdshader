shader_type spatial;
render_mode cull_disabled;
uniform sampler2D aggregate:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D mineral:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D patches:filter_linear_mipmap_anisotropic,repeat_enable;
uniform bool wet=false;
varying vec3 point;
void vertex(){
    point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
    vec2 uv=point.xz;
    vec3 a=texture(aggregate,uv/3.26).rgb;
    vec3 m=texture(mineral,uv/7.86).rgb;
    vec3 w=texture(patches,uv/12.57).rgb;
    float old=texture(patches,uv/48.52).r;
    vec2 grid=fract(uv/vec2(4.4,5.76));
    vec2 seam=min(grid,1.-grid);
    float joint=1.-smoothstep(.001,.009,min(seam.x,seam.y));
    float tile=texture(mineral,floor(uv/vec2(4.4,5.76))/71.).r;
    float chipped=smoothstep(.56,.89,w.z);
    float shade=.53+.53*m.r+.315*m.g+.567*(a.r-.487)+.249*(tile-.5)+.292*(old-.53);
    shade*=1.-.296*joint-.327*chipped;
    vec3 color=mix(vec3(.119,.122,.136),vec3(.191,.187,.164),w.x)*shade;
    ALBEDO=color*(wet?.476:1.);
    ROUGHNESS=wet?(.192+.427*w.x):(.726+.198*m.r);
    NORMAL_MAP=vec3(a.gb,1.);
    NORMAL_MAP_DEPTH=wet?.125:.721;
    SPECULAR=.276;
}
