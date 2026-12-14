shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2D texture_road : repeat_enable,filter_linear_mipmap;
void fragment(){
	float x=UV.x;
	float width=1.-smoothstep(.36,.50,abs(x-.5));
	float ribs=1.-.24*(1.-smoothstep(.0,.114,abs(fract(x*4.)-.5)));
	float rough=texture(texture_road,UV*.246).r;
	ALBEDO=vec3(.007,.008,.009);
	ALPHA=COLOR.a*width*ribs*clamp(1.51-rough*1.29,.434,1.);
}
