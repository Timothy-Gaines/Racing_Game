shader_type spatial;
render_mode cull_back;
// Six-metre suites behind three panes. Intersect the reflected direction of
// the view ray with the interior walls for parallax without another draw.
uniform int period=0;
uniform sampler2D mineral:filter_linear_mipmap,repeat_enable;
varying vec3 p;
varying vec3 normal_world;
varying vec3 size;
varying vec3 local;
varying vec3 origin;
void vertex(){
    p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    origin=MODEL_MATRIX[3].xyz;
    size=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
    normal_world=normalize(MODEL_NORMAL_MATRIX*NORMAL);
    local=VERTEX;
}
float hash(float k){return fract(sin(k*9.21)*9183.241);}
void fragment(){
    vec3 ray=normalize(p-CAMERA_POSITION_WORLD);
    bool x=abs(normal_world.x)>.56;
    float wide=x?size.z:size.x;
    vec3 d=vec3(x?ray.z:ray.x,ray.y,max(.01,-dot(normal_world,ray)));
    vec3 room=vec3((x?local.z:local.x)*wide,local.y*size.y,.0);
    vec3 bounds=vec3(wide*.5,size.y*.5,4.123);
    vec3 hit=(mix(-bounds,bounds,step(vec3(.0),d))-room)/(d+vec3(.000001));
    float depth=min(hit.x,min(hit.y,hit.z));
    vec3 wall=room+d*depth;
    float seed=dot(floor(origin),vec3(.312,.471,.191));
    float glass=hash(seed+.28);
    float board=step(.38,wall.z)*step(.245,wall.y);
    vec3 indoor=mix(vec3(.047,.05,.053),vec3(.132,.119,.094),smoothstep(-.81,.93,wall.y));
    float spots=1.-smoothstep(.051,.111,abs(fract((wall.z+.27)*.426)-.5));
    float panels=spots*step(.49*size.y,wall.y)*step(abs(wall.x),wide*.37);
    float blinds=step(.588,glass)*step(.061+.794*hash(seed+1.),room.y+.625);
    float louver=.49+.51*smoothstep(.18,.27,fract(p.y*13.));
    float on=step(.193,hash(seed+1.67));
    vec3 bulb=mix(vec3(.911,.958,1.),vec3(1.,.491,.23),hash(seed+.17));
    vec3 back=indoor*(.517+on*.52)+bulb*panels*2.12*on;
    back*=1.-.741*step(wall.y,-.39)*step(.81,wall.z);
    back+=vec3(.03,.067,.09)*board*step(.405,fract((wall.x+wall.z)*.88));
    back=mix(back,vec3(.144,.157,.17)*louver,blinds);
    float dirt=texture(mineral,vec2(x?p.z:p.x,p.y)*vec2(.29,.413)).r;
    float fresnel=pow(1.-clamp(-dot(ray,normal_world),.0,1.),3.);
    float strength=period==0?.41:(period==1?.743:1.414);
    EMISSION=back*strength*(.751-.57*fresnel)*mix(vec3(.729,.893,1.),bulb,.26);
    ALBEDO=vec3(.048,.086,.128)*(.761+.39*dirt);
    ROUGHNESS=.078+.094*dirt;
    METALLIC=.48+.25*fresnel;
    SPECULAR=.71;
    CLEARCOAT=.824;
    CLEARCOAT_ROUGHNESS=.076;
}
