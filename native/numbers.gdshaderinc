uniform sampler2D cup_atlas : repeat_disable, filter_linear_mipmap_anisotropic;
uniform int entrant = -1;
uniform vec4 race_accent : source_color = vec4(1.,.34,.12,1.);
vec3 number_mask(vec2 uv, int tile){
    vec2 t=vec2(float(tile%4),float(tile/4));
    vec2 xy=(uv+.5+t)*vec2(.25,.5);
    vec2 dx=dFdx(xy),dy=dFdy(xy);
    if(max(abs(uv.x),abs(uv.y))>.496){return vec3(.0);}
    return textureGrad(cup_atlas,xy,dx,dy).rgb;
}
