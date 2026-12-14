shader_type spatial;
render_mode cull_disabled;
uniform sampler2D mineral:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D earth:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 p;
varying vec3 n;
void vertex(){
    p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
    vec3 q=pow(abs(n),vec3(3.51));
    q/=q.x+q.y+q.z;
    vec2 x=p.yz*vec2(1.41,.84);
    vec2 y=p.xz*.61;
    vec2 z=p.xy*vec2(.67,1.38);
    vec3 a=texture(mineral,x).rgb*q.x+texture(mineral,y).rgb*q.y+texture(mineral,z).rgb*q.z;
    vec3 b=texture(mineral,vec2(p.x+p.z,p.y+p.x*.196)*vec2(.099,.36)).rgb;
    vec3 g=texture(earth,p.xz*.731+p.y*.329).rgb;
    vec3 slit=texture(mineral,vec2(p.x+p.z,p.y-p.x*.097)*vec2(.312,1.15)).rgb;
    float joint=smoothstep(.281,.586,slit.g)*.21;
    vec3 rock=mix(vec3(.071,.072,.074),vec3(.264,.239,.21),b.r)*(.462+a.g*.816+.416*a.r+joint-.127);
    float moss=smoothstep(.439,.855,n.y*.7+a.g*.49+b.r*.38-.287);
    vec3 stain=mix(g*vec3(.37,.449,.197),vec3(.061,.085,.027),.416);
    ALBEDO=mix(rock,stain,moss*.912)*COLOR.rgb;
    NORMAL=normalize(NORMAL+vec3(a.rg-.5,.0)*.247);
    AO=clamp(.867+.455*(slit.r-.49)+.127*a.g,.47,1.);
    ROUGHNESS=.83;
    SPECULAR=.223;
}
