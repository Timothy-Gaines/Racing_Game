shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D spruce : source_color,filter_linear_mipmap,repeat_disable;
varying vec3 canopy_pos;
void vertex(){
    canopy_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    // Three planes per crown. Variation follows the parent instance.
    float variant=floor(fract(MODEL_MATRIX[3].x*.193+MODEL_MATRIX[3].z*.83)*3.);
    UV.x=(variant+UV.x)/3.;
    VERTEX.x+=sin(TIME*1.73+MODEL_MATRIX[3].z*.15)*.035*(1.-UV.y);
}
#include "res://skylight.gdshaderinc"
void fragment() {
    vec4 branch=texture(spruce,UV,-.29);
    vec3 up=mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
    vec3 n=normalize(NORMAL*.49+up*.93);
    NORMAL=n;
    ALBEDO=sky_filter(canopy_pos)*branch.rgb*COLOR.rgb*.853*(.639+.45*(1.-UV.y));
    ROUGHNESS=.91;
    SPECULAR=.093;
    BACKLIGHT=ALBEDO*.18;
    ALPHA=branch.a;
    ALPHA_SCISSOR_THRESHOLD=.29;
}
