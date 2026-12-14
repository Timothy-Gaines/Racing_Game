shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float rain_clock=0.;
uniform float night=1.;
uniform float rain_level=1.;
uniform bool harbor=false;
uniform bool desert=false;
uniform vec3 movement=vec3(0.);
varying float weight;
varying float strength;
void vertex(){
    // World-space, wrapped around the eye so rain has parallax when cornering.
    // The streak length is the relative velocity over a short shutter time.
    vec3 tile=vec3(42.,16.,42.);
    float seed=INSTANCE_CUSTOM.w;
    float w=1.+.13*cos(rain_clock*.72+seed);
    vec3 wind=vec3(1.035,-mix(8.3,12.5,seed),1.19);
    vec3 centre=mod(INSTANCE_CUSTOM.xyz*tile+wind*rain_clock+vec3(.64*w,0.,0.)-CAMERA_POSITION_WORLD+tile*.5,tile)-tile*.5;
    vec3 trail=wind-movement;
    float depth=length(centre);
    vec3 width=normalize(cross(trail,centre+vec3(.0001)));
    float shutter=mix(.0055,.014,seed);
    float cross_section=max(.003,min(.018,depth*.0011));
    vec3 q=centre+CAMERA_POSITION_WORLD+trail*VERTEX.y*shutter+width*VERTEX.x*cross_section;
    POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(q,1.);
    weight=smoothstep(.94,2.5,depth)*(1.-smoothstep(12.,20.,depth));
    weight*=1.-smoothstep(5.61,7.86,abs(centre.y));
    // No drops under the roof of the port's covered cutting.
    float roof=(1.-smoothstep(11.,14.,abs(q.x-540.)))*smoothstep(347.,360.,-q.z)*(1.-smoothstep(464.,478.,-q.z));
    if(harbor){weight*=1.-roof;}
    if(desert){
        float arch=(1.-smoothstep(12.,18.,abs(q.x)))*smoothstep(222.,239.,-q.z)*(1.-smoothstep(274.,290.,-q.z));
        weight*=1.-arch;
    }
    strength=(.043+.131*seed)*mix(.852,1.,night);
}
void fragment(){
    float falloff=1.-smoothstep(.64,.981,abs(UV.y-.5)*2.);
    falloff*=1.-smoothstep(.311,.99,abs(UV.x-.5)*2.);
    ALBEDO=mix(vec3(.23,.34,.51),vec3(1.08,1.22,1.39),night);
    ALPHA=falloff*weight*strength*rain_level;
}
