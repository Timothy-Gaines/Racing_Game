shader_type sky;
uniform sampler2D cloud:filter_linear_mipmap,repeat_enable;
uniform sampler2D cumulus:filter_linear_mipmap,repeat_enable;
uniform bool wet=false;
uniform bool coastal=false;
uniform bool desert=false;
uniform int period=0;
uniform vec3 sun_axis=vec3(0.,1.,0.);

float scatter(float base,float power){
    return pow(clamp(base,.0,1.),power);
}
void sky(){
    vec3 d=normalize(EYEDIR);
    vec3 sun=normalize(sun_axis);
    float altitude=max(.0,d.y);
    float low=1.-smoothstep(-.024,.023,d.y);
    float cosine=clamp(dot(d,sun),-1.,1.);
    float forward=clamp(cosine,0.,1.);
    vec2 azimuth=normalize(sun.xz+vec2(.0001,.0));
    vec2 s=vec2(dot(d.xz,azimuth),dot(d.xz,vec2(azimuth.y,-azimuth.x)));
    // Two heights give the high streaks a different horizon from the banks.
    vec2 location=coastal?vec2(.315,.445):vec2(.884,.754);
    vec2 uv=location+.112*s/(altitude+.048);
    vec2 far_uv=location.yx+.168*s/(altitude+.137);
    vec3 bank=texture(cloud,uv).rgb;
    vec3 thin=texture(cloud,far_uv).rgb;
    float fade=smoothstep(.021,.194,altitude);
    float height=pow(altitude,.598);
    float haze=exp(-5.941*altitude);
    float light=scatter(forward,7.);
    float earth=exp(-9.45*altitude);
    float veil=thin.b*(.254+.211*thin.g)+.137*bank.b;
    float density=bank.r*.924+.093*thin.r;
    float shade=.268+.626*bank.g-.218*bank.r;
    float disk=smoothstep(.999924,.999986,cosine);
    float halo=scatter(forward,291.);
    float halo2=scatter(forward,33.);
    vec3 tint=mix(vec3(.137,.312,.652),vec3(.127,.297,.581),height);
    vec3 horizon=mix(vec3(.624,.747,.881),vec3(.864,.867,.871),light);
    vec3 sky_color=mix(tint*vec3(.59,.686,.902),horizon,haze);
    sky_color+=vec3(.094,.186,.243)*exp(-1.71*altitude)+vec3(.242,.214,.149)*light;
    vec3 shadow=vec3(.423,.537,.682);
    vec3 cloud_color=mix(shadow,vec3(1.465,1.518,1.656),shade);
    vec3 high_color=vec3(1.155,1.253,1.447);
    vec3 sun_color=vec3(1.,.882,.713);
    vec3 dirt=vec3(.061,.066,.073);
    float direct=1.;
    if(period==1){
        vec3 high=vec3(.071,.161,.39);
        vec3 warm=mix(vec3(.371,.328,.394),vec3(2.143,.844,.292),scatter(forward,3.27));
        sky_color=mix(high,warm,exp(-4.28*altitude));
        sky_color+=vec3(.396,.097,.047)*earth+vec3(.616,.283,.087)*light;
        cloud_color=mix(vec3(.163,.146,.217),vec3(.691,.456,.418),shade)+light*vec3(1.618,.448,.101)*bank.g;
        high_color=mix(vec3(.551,.366,.372),vec3(1.655,.733,.27),light);
        sun_color=vec3(1.493,.612,.237);
        dirt=vec3(.053,.047,.043);
        direct=1.47;
    }else if(period==2){
        vec3 high=vec3(.0051,.0127,.0415);
        vec3 evening=mix(vec3(.054,.091,.174),vec3(.379,.122,.063),scatter(forward,3.01));
        sky_color=mix(high,evening,exp(-6.197*altitude));
        sky_color+=vec3(.055,.032,.03)*earth;
        cloud_color=mix(vec3(.009,.013,.024),vec3(.041,.067,.115),shade)+light*vec3(.074,.014,.009);
        high_color=vec3(.067,.073,.111);
        sun_color=vec3(.226,.217,.32);
        direct=.003;
        disk=0.;
        dirt=vec3(.007,.008,.014);
    }
    if(desert){
        density*=.36;
        veil*=.68;
        if(period==0){
            sky_color=mix(sky_color,vec3(.984,.881,.764),.54*exp(-8.94*altitude));
            sky_color*=vec3(.89,.987,.983);
            dirt=vec3(.116,.066,.039);
        }else if(period==1){
            sky_color+=vec3(.286,.08,.009)*earth;
            dirt=vec3(.13,.042,.027);
        }
    }
    if(wet){
        density=clamp(density*.736+.273*thin.r+.149,.0,1.);
        vec3 gray=vec3(dot(sky_color,vec3(.227,.662,.111)));
        sky_color=mix(sky_color,gray*vec3(.936,.982,1.044),period==0?.549:.26);
        cloud_color*=.729;
        direct*=.52;
    }
    // The bank atlas stores optical coverage and two sun transmittance
    // integrals in sun-relative coordinates. Sample the same vault in probes.
    float bearing=atan(s.y,s.x+.000001)/TAU+.5;
    vec2 dome_uv=vec2(bearing,clamp(asin(altitude)*2./PI,.028,.999));
    vec3 volume=textureLod(cumulus,dome_uv,AT_CUBEMAP_PASS?1.65:.35).rgb;
    float alpha=volume.r*smoothstep(.046,.195,altitude);
    float sunlit=clamp((period==0?volume.g:volume.b)/max(.01,volume.r),0.,1.);
    float fringe=pow(1.-volume.r,2.)*scatter(forward,11.);
    vec3 scatter_color=period==0?vec3(.25,.351,.528):vec3(.215,.173,.271);
    vec3 key=period==0?vec3(1.32,1.38,1.45):vec3(2.1,.817,.38);
    if(period==2){scatter_color=vec3(.024,.034,.076);key=vec3(.113,.118,.206);}
    vec3 mass=scatter_color+key*(sunlit*(.92+.54*light)+fringe*2.7);
    if(wet)mass*=vec3(.56,.607,.692);
    if(period==0)sky_color*=mix(vec3(1.),vec3(.38,.66,1.02),smoothstep(.025,.52,altitude));
    if(!wet)density*=.34;
    vec3 radiance=mix(sky_color,high_color,veil*fade);
    radiance=mix(radiance,cloud_color,density*fade);
    radiance=mix(radiance,mass,alpha*.96);
    float opening=clamp(1.-density*.722*fade-alpha*.86,.075,1.);
    float sun_energy=AT_CUBEMAP_PASS?min(.843,light*.127+halo*1.071+halo2*.19):(halo2*.684+halo*3.745+disk*15.6);
    radiance+=sun_color*sun_energy*direct*opening;
    radiance=mix(radiance,dirt,low);
    COLOR=radiance*(AT_CUBEMAP_PASS?.847:.97);
}
