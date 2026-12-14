shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
varying vec3 canopy_pos;
void vertex(){
    canopy_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 at=MODEL_MATRIX[3].xyz;
	float breeze=.077*sin(dot(at.xz,vec2(.29,.83))+TIME*2.14);
	VERTEX.x+=VERTEX.y*breeze*UV.y;
	float range_m=length(at-CAMERA_POSITION_WORLD);
	VERTEX.y*=1.-smoothstep(39.,60.,range_m);
}
#include "res://skylight.gdshaderinc"
void fragment(){
	NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(0.,1.,0.)+.36*NORMAL);
	ALBEDO=sky_filter(canopy_pos)*COLOR.rgb;
	ROUGHNESS=.95;
	SPECULAR=.11;
	BACKLIGHT=ALBEDO*.19;
}
