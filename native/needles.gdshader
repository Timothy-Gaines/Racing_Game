shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 canopy_pos;
void vertex(){
    canopy_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	// Rooted at the bough, strongest at the tips of the crown.
	float phase=TIME*1.73+dot(MODEL_MATRIX[3].xz,vec2(.413,.113))+VERTEX.y*.51;
	VERTEX.xz+=vec2(sin(phase),cos(phase*1.53))*(.012+.0026*VERTEX.y)*UV.x;
}
#include "res://skylight.gdshaderinc"
void fragment(){
	vec4 sprig=texture(atlas,UV,-.38);
	ALBEDO=sky_filter(canopy_pos)*sprig.rgb*COLOR.rgb*1.08;
	// Wrap indirect light around the branch, including the backs of needles.
	NORMAL=normalize(NORMAL*.76+mat3(VIEW_MATRIX)*vec3(0.,.52,0.));
	ROUGHNESS=.89;
	SPECULAR=.135;
	BACKLIGHT=ALBEDO*.39;
	ALPHA=sprig.a;
	ALPHA_SCISSOR_THRESHOLD=.26;
}
