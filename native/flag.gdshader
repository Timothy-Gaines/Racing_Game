shader_type spatial;
render_mode cull_disabled,diffuse_lambert_wrap;
uniform vec4 cloth : source_color=vec4(.88,.12,.055,1.);
uniform vec4 logo : source_color=vec4(.96,.95,.92,1.);
void vertex(){
	float t=TIME*4.12+MODEL_MATRIX[3].z*.292;
	float wave=sin(t-UV.x*7.+UV.y*.7)*.139+sin(t*1.34-UV.x*11.4-UV.y*1.77)*.055;
	VERTEX.z+=wave*UV.x;
	VERTEX.y+=UV.x*(wave*.19+.066*sin(t*.72)-.16);
	NORMAL=normalize(vec3(wave*.3*UV.x,.024,NORMAL.z));
}
void fragment(){
	float x=UV.x+UV.y*.14-.07;
	float mark=smoothstep(.323,.329,x)*(1.-smoothstep(.698,.704,x))*step(.26,UV.y)*step(UV.y,.733);
	float strip=step(.023,mod(x-.32,.129))*step(mod(x-.32,.129),.107);
	float folds=.876+.123*sin(UV.x*19.-TIME*4.12)-.043*sin(UV.y*8.);
	ALBEDO=mix(cloth.rgb,logo.rgb,strip*mark)*folds;
	ROUGHNESS=.88;
	BACKLIGHT=ALBEDO*.28;
}
