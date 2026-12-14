shader_type spatial;
render_mode unshaded,depth_draw_never,fog_disabled;
float rounded_rect(vec2 p,vec2 bounds,float radius){
	vec2 delta=abs(p)-bounds+vec2(radius);
	return length(max(delta,vec2(0.)))+min(max(delta.x,delta.y),0.)-radius;
}
void fragment(){
	vec2 p=(UV-.5)*vec2(3.1,6.15);
	float hull=rounded_rect(p-vec2(0.,.02),vec2(.848,2.191),.333);
	float contact=rounded_rect(vec2(abs(p.x),abs(p.y-.11))-vec2(.78,1.33),vec2(.13,.16),.056);
	float alpha=.72*(1.-smoothstep(-.3,.39,hull))+.19*(1.-smoothstep(-.28,.03,hull));
	alpha=max(alpha,.99*(1.-smoothstep(-.05,.14,contact)));
	ALBEDO=vec3(.0008,.0009,.0017);
	ALPHA=alpha;
}
