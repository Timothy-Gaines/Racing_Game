shader_type spatial;
render_mode cull_disabled;
uniform sampler2D mineral:filter_linear_mipmap_anisotropic,repeat_enable;
uniform int period=0;
uniform vec4 tint:source_color;
uniform int skin=0;
varying vec3 p;
varying vec3 axis;
varying float tower;
float pick(vec2 cell){
    vec3 q=fract(cell.xyx*vec3(.1087,.1263,.1193));
    q+=dot(q,q.yzx+19.19);
    return fract((q.x+q.y)*q.z);
}
void vertex(){
    p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    axis=abs(normalize(MODEL_NORMAL_MATRIX*NORMAL));
    tower=pick(floor(MODEL_MATRIX[3].xz));
}
void fragment(){
    vec2 uv=axis.y>.631?p.xz:vec2(axis.x>.681?p.z:p.x,p.y);
    vec3 stain=texture(mineral,uv*vec2(.126,.0275)).rgb;
    vec3 tint_color=tint.rgb*(.624+.641*tower)*(.927+.151*stain.b);
    vec3 light=vec3(0.);
    float mirror=.0;
    if(skin<2){
        vec2 layout=uv/vec2(1.66+tower*.861,3.42+tower*.664)+vec2(tower,.02);
        vec2 tile=floor(layout);
        vec2 window=abs(fract(layout)-.5);
        vec2 aa=clamp(fwidth(layout)*.61,vec2(.018),vec2(.45));
        vec2 frame=skin==0?vec2(.456,.417):vec2(.393,.317);
        vec2 part=1.-smoothstep(frame-aa,frame+aa,window);
        float pane=part.x*part.y;
        float blind=pick(tile+vec2(tower*322.));
        float room=pick(floor(tile*.33)+vec2(tower*32.));
        float lit=smoothstep(.43,.611,.63*room+.52*blind)*smoothstep(.278,.439,tower+.13);
        float row=pick(vec2(tile.y,tower*326.));
        mirror=pane*.821+.119;
        vec3 glass=mix(vec3(.032,.072,.105),vec3(.163,.223,.261),row)*(.614+blind*.447);
        glass*=.774+.408*smoothstep(0.,129.,p.y);
        vec3 glow=mix(vec3(.267,.428,.55),vec3(1.15,.773,.344),smoothstep(.324,.767,pick(tile*.56)));
        tint_color=mix(tint_color,glass,pane);
        light=lit*pane*glow*(period==2?1.52:(period==1?.382:.026));
        if(period==2)light+=vec3(.007,.011,.021)*pane;
    }else{
        // Shallow cladding ridges and edge weathering on the cargo sheds.
        float x=fract(uv.x*3.41);
        float alternating=smoothstep(.03,.17,x)*(1.-smoothstep(.44,.51,x));
        float detail=1.-smoothstep(.054,.23,length(fwidth(uv)));
        tint_color*=1.-.244*(1.-alternating)*detail;
        tint_color*=.86+.269*stain.b+.123*(stain.r-.49);
        mirror=.09+alternating*.119*detail;
    }
    ALBEDO=tint_color;
    ROUGHNESS=.641-.413*mirror;
    METALLIC=.154+.503*mirror;
    SPECULAR=.37;
    EMISSION=light;
}
