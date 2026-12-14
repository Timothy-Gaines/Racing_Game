shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D mineral : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 stone : source_color=vec4(.40,.39,.37,1.);
varying vec3 place;
varying vec3 axis;
void vertex(){
    place=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    axis=normalize(mat3(MODEL_MATRIX)*NORMAL);
}
void fragment(){
    vec2 uv=abs(axis.z)>.65?place.xy:place.zy;
    uv.x+=abs(axis.x)*1.21;
    vec3 body=texture(mineral,uv/4.5).rgb;
    vec3 fine=texture(mineral,uv/1.96).rgb;
    vec3 mixcoat=texture(mineral,uv*vec2(.335,.084)).rgb;
    vec2 panel=fract(uv/vec2(2.7,1.32)+.5);
    vec2 edge=min(panel,1.-panel)*vec2(2.7,1.32);
    float join=1.-smoothstep(.002,.007,min(edge.x,edge.y));
    float holes=distance(abs(panel-.5)*vec2(2.7,1.32),vec2(.998,.371));
    float air=1.-smoothstep(.017,.024,holes);
    float bead=smoothstep(.012,.022,holes)*(1.-smoothstep(.024,.028,holes));
    float cast=.86+.56*(body.r-.5)+.35*(body.b-.5)+.42*(fine.g-.55)+.34*(fine.b-.48);
    float stain=smoothstep(.51,.94,mixcoat.r*.43+mixcoat.b*.57)*smoothstep(.35,1.7,place.y);
    float grime=1.-smoothstep(.01,.74+.57*body.r,place.y);
    float dim=.86+.14*smoothstep(.1,1.7,place.y);
    cast*=dim*(1.-.38*join-.525*air+.19*bead-.46*stain-.42*grime);
    ALBEDO=stone.rgb*max(.05,cast);
    ROUGHNESS=clamp(.558+fine.r*.336+.18*stain,.48,.953);
    SPECULAR=.27;
    vec2 bump=vec2(dFdx(cast),dFdy(cast))*.48;
    NORMAL=normalize(NORMAL+vec3(bump.x,-bump.y,0.));
}
