// The broad cones are real lights. This optical distribution restores the
// projector cut-off and the two asymmetric pools on coarse and wet aggregate.
// lamp_frame is the inverse of the sprung body transform, so a brake dive
// brings the lit patch towards the driver, with individual rays on a crest.
uniform mat4 lamp_frame;
uniform float dipped=0.;
uniform vec3 housing=vec3(.613,.623,-2.296);
float reflector_footprint(vec3 point,float side){
    vec3 v=point-vec3(housing.x*side,housing.yz);
    float ahead=max(.167,-v.z);
    vec2 angle=v.xy/ahead;
    angle.x-=.034*side;
    float lift=.021*smoothstep(-.16,.19,angle.x);
    float cutoff=1.-smoothstep(-.034+lift,.012+lift,angle.y);
    float width=1.-smoothstep(.17,.658,abs(angle.x));
    float lum=exp(-8.29*angle.x*angle.x-94.*pow(abs(angle.y+.063),2.));
    float core=exp(-57.*angle.x*angle.x-718.*pow(abs(angle.y+.038),2.));
    float field=exp(-4.1*angle.x*angle.x-19.*pow(abs(angle.y+.091),2.));
    float rolloff=(1.-smoothstep(28.,77.,ahead))/(1.+.00087*ahead*ahead);
    return cutoff*width*rolloff*smoothstep(.89,3.87,ahead)*(.827*lum+.854*core+.344*field);
}
vec3 projector_light(vec3 spot,vec3 base,float aggregate_luma,float water){
    vec3 p=(lamp_frame*vec4(spot,1.)).xyz;
    if(p.z>-3.1 || p.z< -80. || abs(p.x)>18.)return vec3(.0);
    float beam=reflector_footprint(p,-1.)+reflector_footprint(p,1.);
    vec3 spread=mix(base,vec3(.057,.061,.064),water*.383);
    return vec3(.838,.921,1.)*spread*beam*dipped*(.426+.382*aggregate_luma);
}
