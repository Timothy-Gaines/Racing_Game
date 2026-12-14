shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2D noise_tex : filter_linear_mipmap;
varying vec2 random_offset;
void vertex(){
	random_offset=fract(INSTANCE_CUSTOM.xy);
	vec3 axes = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0]*axes.x,INV_VIEW_MATRIX[1]*axes.y,INV_VIEW_MATRIX[2]*axes.z,MODEL_MATRIX[3]);
}
void fragment(){
	vec2 uv=UV-.5;
	float n=texture(noise_tex,UV*.79+random_offset).r;
	float a=1.-smoothstep(.0,.465,length(uv)+(n-.45)*.153);
	ALBEDO=COLOR.rgb*(.84+.28*n);
	ALPHA=a*COLOR.a*clamp(n*1.65,.22,1.);
}
