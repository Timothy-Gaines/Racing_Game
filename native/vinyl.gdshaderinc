// Object-space graphics follow the actual panel, its recesses and shut lines.
// No duplicate shells or z-fighting. All lettering comes from tools/graphics.py.
uniform sampler2D graphics : repeat_disable, filter_linear_mipmap_anisotropic;
#include "res://numbers.gdshaderinc"
uniform sampler2D flank_atlas : repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D plate_atlas : repeat_disable,filter_linear_mipmap_anisotropic;
uniform bool solis=false;
uniform bool picture_car=false;
uniform int livery = 0;
uniform int livery_palette = 0;

vec3 stamp(vec2 p,vec2 dims,vec4 tile){
    vec2 uv=p/dims+.5;
    vec2 d=abs(uv-.5);
    vec2 at=tile.xy+uv*tile.zw;
    vec2 dx=dFdx(at),dy=dFdy(at);
    if(max(d.x,d.y)>.498){ return vec3(0.); }
    return textureGrad(graphics,at,dx,dy).rgb;
}
float stripe(float x, float width){
    float a=max(.0003,fwidth(x)*.63);
    return 1.-smoothstep(width-a,width+a,abs(x));
}
vec3 graphics_at(vec3 p){
    float face=sign(p.x);
    float side=abs(p.x);
    vec2 hood=vec2(-p.x,-p.z);
    vec4 logo=vec4(0.,0.,.5,.25);
    vec4 name=vec4(0.,.25,.5,.25);
    vec4 club=vec4(.5,.0,.25,.5);
    vec4 apex=vec4(.75,.0,.25,.25);
    vec4 id=vec4(.5,.5,.5,.25);
    vec4 number=vec4(.0,.5,.5,.5);
    vec4 label=vec4(.5,.75,.5,.25);
    vec3 ink=vec3(0.);
    if(livery==1){
        if(side>.772 && p.y<.84){
            vec2 badge=vec2(-face*(p.z+.528),.511-p.y);
            ink+=stamp(badge,vec2(.269,.412),club);
            ink+=stamp(vec2(-face*(p.z-.079),.344-p.y),vec2(.731,.123),name);
            ink+=stamp(vec2(-face*(p.z+1.878),.318-p.y),vec2(.197,.112),apex);
            ink+=stamp(vec2(-face*(p.z-1.45),.799-p.y),vec2(.338,.069),label);
        }else if(p.y>.67 && p.z< -1.){
            ink+=stamp(hood-vec2(-.358,1.671),vec2(.353,.594),club);
        }else if(p.z< -2.31 && p.y<.187){
            ink+=stamp(vec2(-p.x,.149-p.y),vec2(.309,.053),name);
        }else if(p.z>2.279 && p.y<.32){
            ink+=stamp(vec2(p.x-.482,.223-p.y),vec2(.298,.069),id);
        }
    }else{
        if(side>.758 && p.y<.932){
            vec2 side_uv=vec2(-face*(p.z+.131),.531-p.y);
            vec3 n=stamp(side_uv,vec2(.49,.476),number);
            float q=p.y-.242-.111*smoothstep(-.8,.7,p.z)-.482*smoothstep(.37,1.59,p.z);
            float s=smoothstep(-.839,-.815,p.z)*(1.-smoothstep(1.76,1.954,p.z));
            float cut=1.-smoothstep(.206,.466,p.z);
            float gap=smoothstep(.37,1.21,p.z);
            float width=mix(.024,.063,gap);
            ink=vec3(stripe(q,width),0.,stripe(q+width+.021,.012))*s;
            ink*=1.-smoothstep(.894,.919,p.y);
            ink+=stamp(vec2(-face*(p.z+.532),.541-p.y),vec2(.235,.30),club);
            ink+=stamp(vec2(-face*(p.z-.261),.529-p.y),vec2(.31,.107),logo)*cut;
            ink=ink*(1.-clamp(dot(n,vec3(1.)),0.,1.))+n;
            ink+=stamp(vec2(-face*(p.z+1.88),.327-p.y),vec2(.22,.083),label);
        }else if(p.y>.68 && (p.z< -1.025 || p.z>1.669) && p.y<.987 || p.y>1.296 && p.z<.963){
            float g=p.x+.432;
            ink=vec3(stripe(g,.068),0.,stripe(g+.101,.016));
            if(p.z< -1.17){ink+=stamp(hood-vec2(-.147,1.643),vec2(.691,.221),logo);}
        }else if(p.z< -2.328 && p.y<.187){
            ink+=stamp(vec2(-p.x,.149-p.y),vec2(.321,.053),label);
        }
    }
    return clamp(ink,vec3(0.),vec3(1.));
}

// The grid liveries share a door-number location but the team colors and
// stripe cuts are independent of the pigments. Keep the panel seams visible.
vec3 race_graphics(vec3 p){
    float x=abs(p.x);
    float face=sign(p.x);
    vec3 masks=vec3(0.);
    if(x>.756 && p.y<.915){
        vec2 local=vec2(-face*(p.z+.123),.518-p.y);
        vec3 number=number_mask(local/vec2(.487,.479),entrant);
        float k=smoothstep(-.78,.916,p.z);
        float q=p.y-.246-.124*k-.48*smoothstep(.318,1.984,p.z);
        float flank=smoothstep(-1.965,-1.77,p.z)*(1.-smoothstep(1.864,2.18,p.z));
        if(entrant==1 || entrant==4){
            float slash=.633*(p.y-.527)-p.z+.65;
            masks=vec3(stripe(slash-.318,.039),stripe(slash,.124),stripe(slash-.204,.054));
            masks+=vec3(stripe(q,.023),0.,stripe(q-.041,.013))*flank;
        }else if(entrant==2 || entrant==5){
            float wedge=p.y-.637+.205*(p.z+.369);
            masks=vec3(stripe(wedge-.139,.025),stripe(wedge,.107),stripe(wedge+.163,.035))*flank;
            masks+=vec3(0.,stripe(q+.037,.026),stripe(q,.021))*flank;
        }else{
            masks=vec3(stripe(q-.087,.011),stripe(q,.031),stripe(q-.049,.015))*flank;
            masks+=vec3(0.,0.,stripe(p.z-.64+.29*p.y,.057));
        }
        masks*=1.-smoothstep(.891,.915,p.y);
        masks+=stamp(vec2(-face*(p.z+.557),.527-p.y),vec2(.244,.377),vec4(.5,0.,.25,.5));
        masks+=stamp(vec2(-face*(p.z+1.928),.33-p.y),vec2(.26,.112),vec4(.75,0.,.25,.25));
        masks+=stamp(vec2(-face*(p.z-1.33),.799-p.y),vec2(.466,.084),vec4(0.,.25,.5,.25));
        masks=mix(masks,number,clamp(dot(number,vec3(1.)),0.,1.));
    }else if((p.y>.69 && p.y<1.01 && (p.z< -1.03 || p.z>1.693)) || p.y>1.294){
        float line=p.x-.327;
        if(entrant==1 || entrant==4)line=p.x+.31;
        if(entrant==2 || entrant==5)line=x-.138;
        masks=vec3(stripe(line-.128,.016),stripe(line,.097),stripe(line+.131,.02));
        if(p.z< -1.106){
            vec3 logotype=number_mask(vec2(-p.x, -p.z-1.542)/vec2(.853,.536),6);
            masks=mix(masks,logotype,clamp(dot(logotype,vec3(1.)),0.,1.));
        }
    }else if(p.z< -2.302 && p.y<.192){
        masks=stamp(vec2(-p.x,.149-p.y),vec2(.32,.052),vec4(0.,.25,.5,.25));
    }
    return clamp(masks,vec3(0.),vec3(1.));
}

// Door labels use a separate plate so #17, #34 and the rest of the grid
// keep their actual identity with either chassis. Like the movie, this
// projection is in metres and does not bridge a vent or wheel opening.
vec4 works_ink(vec3 p){
    float x=abs(p.x);
    float y=-sign(p.x)*p.z;
    vec2 uv=vec2(.5+.1875*y,1.-p.y/2.25-(p.x<0.?.5:.0));
    vec3 marks=texture(flank_atlas,uv).rgb;
    vec2 center=solis?vec2(.547,.457):vec2(.116,.539);
    vec2 plate=vec2(-sign(p.x)*(p.z+center.x),center.y-p.y);
    plate/=vec2(288.,255.)*(solis?.357:.461)/(.357*660.);
    int tile=entrant>=0?entrant:(solis?1:0);
    vec2 atlas=(vec2(float(tile%3),float(tile/3))+plate+.5)/vec2(3.,2.);
    vec3 tag=texture(plate_atlas,atlas).rgb;
    if(max(abs(plate.x),abs(plate.y))>.481){tag=vec3(.0);}
    bool side=(x>(solis?.689:.757)) && p.y<(solis?.93:.945);
    bool team=picture_car || entrant>0 || livery==2;
    if(!team && livery==0){marks=vec3(0.);}
    if(team || entrant>=0){marks=mix(marks,tag,clamp(dot(tag,vec3(1.)),0.,1.));}
    if(!side){marks=vec3(.0);}
    vec3 light=vec3(.918,.897,.827);
    vec3 ink=vec3(.005,.006,.0094);
    vec3 color=light*marks.r+ink*marks.g+race_accent.rgb*marks.b;
    float alpha=clamp(dot(marks,vec3(1.)),0.,1.);
    color/=max(alpha,.00001);
    float g=p.x+(solis?.283:.388);
    float interior=stripe(g,solis?.086:.062);
    float pin=stripe(g,solis?.103:.077);
    if(team && p.y>(solis?.496:.68) && !side){
        color=mix(solis?vec3(1.,.85,.56):race_accent.rgb,solis?vec3(.01,.011,.016):vec3(.906,.906,.915),interior);
        alpha=pin;
    }
    return vec4(color,alpha);
}

vec4 team_ink(vec3 p){
    if(solis || picture_car){return works_ink(p);}
    vec3 masks=vec3(.0);
    if(entrant>0){masks=race_graphics(p);}
    else if(livery!=0){masks=graphics_at(p);}
    else if(entrant==0 && abs(p.x)>.76 && p.y<.91){
        masks=number_mask(vec2(-sign(p.x)*(p.z+.123),.518-p.y)/vec2(.487,.479),0);
    }
    vec3 ivory=vec3(.833,.841,.854);
    vec3 dark=vec3(.009,.014,.019);
    vec3 red=vec3(.881,.058,.008);
    if(livery_palette==1 && livery==1){
        ivory=vec3(.017,.024,.041);
        dark=vec3(.872);
    }
    if(livery_palette==2){red=vec3(.016,.03,.059);}
    if(entrant>0){
        red=race_accent.rgb;
        if(livery_palette==1 && p.z< -1.103){ivory=vec3(.014,.02,.042);}
    }
    vec3 value=ivory*masks.r+dark*masks.g+red*masks.b;
    float amount=clamp(dot(masks,vec3(1.)),0.,1.);
    return vec4(value/max(.001,amount),amount);
}
