// Shared low-frequency shadows. Use world space so clouds span track,
 // cliffs, foliage and car bodies without a seam at a material boundary.
vec3 sky_filter(vec3 shadow_world){
    vec2 uv=(shadow_world.xz+shadow_world.y*vec2(.49,.33))*.009;
    float broad=sin(uv.x+sin(uv.y*.74))*cos(.71*uv.y+.22*uv.x);
    float broken=sin(dot(uv,vec2(2.13,.81)))*cos(dot(uv,vec2(-.85,1.81)));
    float mottled=sin(dot(uv,vec2(6.61,3.13)))*cos(uv.y*5.7);
    float cover=smoothstep(.07,.76,broad+.262*broken+.073*mottled);
    return mix(vec3(1.),vec3(.52,.615,.755),cover);
}
