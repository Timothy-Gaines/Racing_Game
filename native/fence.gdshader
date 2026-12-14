shader_type spatial;
render_mode cull_disabled, depth_draw_never;
void fragment(){
	vec2 p=vec2(UV.y+UV.x,UV.y-UV.x)*6.7;
	vec2 deriv=max(fwidth(p),vec2(.001));
	vec2 wire=abs(fract(p+.5)-.5);
	vec2 mask=1.-smoothstep(vec2(.0),max(deriv,vec2(.044)),wire);
	float weave=max(mask.x,mask.y);
	float detail=1.-smoothstep(.49,1.49,max(deriv.x,deriv.y));
	ALBEDO=vec3(.192,.206,.219);
	METALLIC=.62;
	ROUGHNESS=.56;
	ALPHA=mix(.037,weave*.57*min(1.,.067/max(deriv.x,deriv.y)),detail);
}
