shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
void vertex(){
	float phase=INSTANCE_CUSTOM.a*28.;
	VERTEX.z+=UV.y*sin(TIME*3.27+phase)*.119;
	VERTEX.x+=smoothstep(.21,.97,VERTEX.y)*sin(TIME*1.439+phase)*.015;
	COLOR.rgb*=mix(vec3(1.),INSTANCE_CUSTOM.rgb,UV.x)*(.89+.21*INSTANCE_CUSTOM.a);
}
void fragment(){
	ALBEDO=COLOR.rgb;
	ROUGHNESS=.84;
	SPECULAR=.21;
}
