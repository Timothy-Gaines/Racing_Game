shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grass : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 ground;
void vertex(){
	ground=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
#include "res://skylight.gdshaderinc"
void fragment(){
	vec2 p=ground.xz;
	vec3 tex=texture(grass,p*.139).rgb;
	vec3 mat=texture(grass,mat2(vec2(.78,.63),vec2(-.63,.78))*p*.0485).rgb;
	mat2 twist=mat2(vec2(.818,-.576),vec2(.576,.818));
	float wide=texture(grass,p*.0021).g;
	float patch=texture(grass,twist*p*.008+wide*.16).r;
	float valley=texture(grass,twist*p*.0039).r;
	float close_view=1.-smoothstep(90.,471.,length(ground-CAMERA_POSITION_WORLD));
	float mowing=.97+.047*sin(dot(p,vec2(.11,.96))*1.22);
	vec3 base=mix(mat,mix(mat,tex,.74),.48+.52*close_view);
	float g=dot(base,vec3(.3,.58,.12));
	vec3 tint=mix(vec3(.391,.652,.204),vec3(1.03,.968,.311),smoothstep(.03,.29,patch));
	ALBEDO=sky_filter(ground)*(base*.28+g*.72)*tint*1.173*mowing*mix(.73,1.24,smoothstep(.067,.37,.526*valley+.474*wide));
	ROUGHNESS=.91;
	SPECULAR=.24;
}
