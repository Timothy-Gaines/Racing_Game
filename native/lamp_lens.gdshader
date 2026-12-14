shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://surround.gdshaderinc"
#include "res://beads.gdshaderinc"

uniform bool studio=false;
uniform bool solis=false;
uniform bool water=false;
uniform float light_scale=1.;
uniform float beam=0.;
uniform float pedal=0.;
uniform float backing=0.;
varying vec3 place;
varying vec3 local;
varying vec3 eye;

void vertex(){
    place=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    local=VERTEX;
    eye=transpose(mat3(MODEL_MATRIX))*(CAMERA_POSITION_WORLD-place);
}

void fragment(){
    vec3 n=normalize(NORMAL);
    vec3 look=normalize(eye);
    float glancing=pow(1.-clamp(abs(dot(n,VIEW)),0.,1.),4.);
    vec2 p=vec2(abs(local.x),local.y);
    vec3 ripples=vec3(.0);
    if(water && !studio){
        ripples=water_beads(local.xy+vec2(.14,.69));
        n=normalize(n+.312*(dFdx(n)+dFdy(n))*ripples.z+vec3(.112*ripples.xy,.0));
    }
    vec3 ray=normalize(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n));
    NORMAL=n;
    vec3 room=vec3(.0);
    if(has_scene){
        room=environment_color(place,ray,studio,.00132,light_scale);
        RADIANCE=vec4(room,.954);
    }
    vec3 surface=vec3(.028,.044,.060);
    vec3 shine=room*(.156+.407*glancing+.185*ripples.z);
    float opacity=.118+.42*glancing+.263*ripples.z;
    float on=studio?0.:beam;
    float focus=1.-smoothstep(.0011,.0056,length(fwidth(p)));
    if(solis && local.z<0.){
        // Keep the clear cover insubstantial. The main lens, high-beam
        // cells, DRL and shutter are individual parts below it. Light is
        // scattered along the viewer's ray from the actual recessed optic.
        vec3 delta=vec3(p-vec2(.739,.538),local.z+2.326);
        vec3 dir=look*vec3(sign(local.x),1.,1.);
        vec3 ortho=delta-dir*dot(dir,delta);
        float r=length(ortho);
        float forward=pow(clamp(dot(dir,normalize(vec3(.077,.108,-1.))),0.,1.),4.);
        float shoulder=exp(-r*r*1278.);
        float halo=exp(-r*23.);
        float opening=smoothstep(-.02,.021,dot(dir,delta));
        float direct=opening*(.14+.86*forward)*on*on;
        opacity=.11+.21*glancing+.193*ripples.z+direct*.132*shoulder;
        shine*=.47;
        shine+=vec3(.737,.842,1.)*(shoulder*6.3+1.91*halo)*direct;
        shine+=vec3(.213,.48,.888)*exp(-abs(r-.027)*574.)*direct;
        float side=smoothstep(.764,.823,p.x);
        float groove=.5+.5*cos((p.x+p.y*.161)*1952.);
        shine+=vec3(.077,.066,.043)*side*groove*focus;
    }else if(solis){
        // Smoked continuous tail optic over two ruby guide rods and the
        // individual stop cells. The middle carries raised metal lettering.
        float x=p.x/.939;
        float arc=.012*pow(sin(PI*clamp(x,0.,1.)),2.)-.061*pow(x,7.);
        float offset=p.y-arc;
        float cell=step(.232,x)*(1.-step(.859,x));
        float ribs=.5+.5*cos(261.*x-132.*offset);
        float edge=smoothstep(.043,.078,abs(offset-.647));
        float strip=exp(-abs(offset-.685)*65.)+exp(-abs(offset-.657)*75.);
        float band=smoothstep(.144,.2,x)*(1.-smoothstep(.873,.948,x));
        float spread=(.17+.271*on+1.432*pedal)*band;
        opacity=.241+.172*glancing+.126*edge+.205*ripples.z;
        surface=vec3(.018,.001,.004);
        shine*=vec3(.574,.438,.469);
        shine+=vec3(1.,.009,.001)*spread*strip;
        shine+=vec3(1.,.016,.009)*pedal*exp(-abs(offset-.619)*84.)*cell*(1.+.343*ribs*focus);
    }else if(local.z>0.){
        // The two covers have separate centres and diameters. The outer
        // carries a red filter while the reverse window is optically clear.
        bool red=p.x>.508;
        vec2 a=red?(p-vec2(.642,.755))/.131:(p-vec2(.401,.753))/.094;
        float radius=length(a);
        float angle=atan(a.y,a.x);
        float band=1.-smoothstep(.053,.148,abs(radius-.719));
        float prism=.5+.5*cos(angle*(red?52.:40.)+.52);
        float edge=smoothstep(.761,.925,radius);
        float ribs=.5+.5*cos(radius*164.);
        float center=1.-smoothstep(.296,.488,radius);
        float pulse=(studio?0.:pedal);
        float lamp=(red?pulse:backing);
        opacity+=.044+.197*edge+(red?.112:.011)+focus*(ribs*.061+prism*.051);
        surface=red?vec3(.123,.0004,.0013):surface;
        if(red){shine*=vec3(.887,.653,.704);}
        if(!red){surface=mix(surface,vec3(.19,.003,.001),smoothstep(.415,.565,radius));}
        // The prismatic reflection migrates around the annulus with the eye.
        float caustic=smoothstep(.64,1.,cos(angle*2.+look.x*4.+look.y*7.43));
        shine+=vec3(1.,.012,.004)*band*(.142+.265*on+1.97*pulse)*(.54+.421*prism*focus+.43*caustic);
        shine+=(red?vec3(1.,.016,.004):vec3(.882,.913,1.))*lamp*center*(1.+ribs*focus)*2.73;
        shine+=vec3(.196,.013,.006)*caustic*focus*ribs*edge;
    }else{
        // Real reflector bowls and projector sit behind the polycarbonate.
        // The cover only carries the shallow return, scatter and prismatic edge.
        vec2 axis=p-vec2(.614,.624);
        axis-=vec2(sign(local.x)*look.x,look.y)*.007;
        float radius=length(axis);
        float front=pow(max(-look.z,0.),6.);
        float hot=exp(-radius*radius*1493.);
        float falloff=exp(-radius*31.);
        float spill=exp(-abs(axis.y)*292.-abs(axis.x)*11.);
        float flare=(.341+front*.873)*on*on;
        shine+=vec3(.778,.898,1.)*(hot*10.26+2.42*falloff+1.97*spill)*flare;
        shine+=vec3(.242,.389,.489)*exp(-abs(radius-.027)*470.)*(.47+front);
        float corner=smoothstep(.682,.739,p.x);
        float flute=.5+.5*cos((p.x+p.y*.053)*1057.);
        shine+=corner*flute*focus*vec3(.031,.041,.057);
        shine+=vec3(.965,.374,.069)*exp(-length((p-vec2(.745,.63))*vec2(1.3,.934))*37.)*corner*on*.93;
        opacity+=.182*hot+.089*falloff+.076*corner;
    }
    ALBEDO=surface;
    METALLIC=.231;
    SPECULAR=.597;
    ROUGHNESS=.103+.037*ripples.z;
    CLEARCOAT=studio?.0:.84;
    CLEARCOAT_ROUGHNESS=.066;
    EMISSION=shine;
    ALPHA=clamp(opacity,.111,.945);
}
