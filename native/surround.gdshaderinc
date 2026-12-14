// The cube is stable in world axes. Its 2.5 degree overscan supplies the
// bilinear footprint at boundaries and keeps the seams out of view.
uniform sampler2D scene_east:source_color,filter_linear,repeat_disable;
uniform sampler2D scene_west:source_color,filter_linear,repeat_disable;
uniform sampler2D scene_north:source_color,filter_linear,repeat_disable;
uniform sampler2D scene_south:source_color,filter_linear,repeat_disable;
uniform sampler2D scene_zenith:source_color,filter_linear,repeat_disable;
uniform vec3 scene_center;
uniform bool has_scene=false;
vec3 face_value(sampler2D field,vec2 q,float width){
    vec2 at=.5+q*.478645;
    vec2 d=vec2(width,0.);
    return texture(field,at).rgb*.442+
        (texture(field,at+d.xy).rgb+texture(field,at-d.xy).rgb+
        texture(field,at+d.yx).rgb+texture(field,at-d.yx).rgb)*.1395;
}
vec3 environment_color(vec3 pos,vec3 ray,bool atelier,float width,float strength){
    vec3 offset=pos-scene_center;
    vec3 boundary=(mix(vec3(-10.09,-.946,-12.121),vec3(10.09,3.62,12.121),step(vec3(.0),ray))-offset)/(ray+vec3(.000001));
    vec3 r=atelier?normalize(offset+min(boundary.x,min(boundary.y,boundary.z))*ray):normalize(ray+offset*.028);
    vec3 a=abs(r);
    vec3 s=vec3(.0);
    if(a.x>=a.z && a.x>=a.y){
        if(r.x>0.){s=face_value(scene_east,vec2(r.z,-r.y)/a.x,width);}
        else{s=face_value(scene_west,vec2(-r.z,-r.y)/a.x,width);}
    }else if(a.z>=a.y){
        if(r.z>0.){s=face_value(scene_south,vec2(-r.x,-r.y)/a.z,width);}
        else{s=face_value(scene_north,vec2(r.x,-r.y)/a.z,width);}
    }else if(r.y>0.){
        s=face_value(scene_zenith,vec2(r.x,-r.z)/a.y,width);
    }else{
        s=vec3(.031,.032,.037)*(atelier?.634:strength);
    }
    // Lift highlights back out of the viewport's display transfer.
    float peak=max(s.r,max(s.g,s.b));
    vec3 recovered=s*(.697+.396*peak+.949*peak*peak*peak);
    if(atelier){
        // Only the soft field belongs to this lobe. The analytic area
        // lights already supply the sharp images of the ceiling fixtures.
        float mask=smoothstep(.233,.546,r.y);
        recovered=s*(.725+.144*peak)/(1.+.692*peak);
        recovered=mix(recovered,vec3(.035,.04,.048)+.056*recovered,mask);
    }
    vec3 floor_color=vec3(.043,.042,.044)*(atelier?.61:strength);
    float ground=1.-smoothstep(-.622,-.264,r.y);
    return mix(recovered,floor_color,ground);
}
