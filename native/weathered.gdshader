shader_type spatial;
render_mode cull_disabled;
uniform sampler2D structure : filter_linear_mipmap,repeat_enable;
uniform vec4 tint:source_color;
uniform float gloss=.6;
uniform float alloy=.1;
varying vec3 p;
varying vec3 proj;
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	proj=abs(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec2 uv=proj.y>.71?p.xz:vec2(proj.x>proj.z?p.z:p.x,p.y);
	vec3 n=texture(structure,uv*.243).rgb;
	float a=texture(structure,uv*vec2(.527,.039)).r;
	float weather=clamp(.985+.412*(n.r-.5)+.388*(n.g-.59)+.197*(a-.5)+.133*(n.b-.5),.574,1.29);
	float seam=1.-smoothstep(.005,.016,min(abs(fract(uv.x/4.)-.5)*4.,abs(fract(uv.y/1.42)-.5)*1.42));
	ALBEDO=tint.rgb*weather*(1.-seam*.24*(1.-alloy));
	ROUGHNESS=clamp(gloss+(n.r-.43)*.347,.19,.94);
	METALLIC=alloy;
}
