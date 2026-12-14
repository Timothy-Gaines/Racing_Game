shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

// Small local volume attached to the exhaust. Draw only during a pulse.
// The phase comes from the saved run so pausing a replay freezes the gas.
uniform float phase;
uniform float power;
varying vec3 local_point;
varying flat vec3 eye;

float hash(vec3 p) {
	p = fract(p * vec3(0.1521,0.1727,0.1349));
	p += dot(p,p.zyx+23.81);
	return fract((p.x+p.y)*p.z);
}
float vortex(vec3 p) {
	vec3 a = floor(p);
	vec3 f = fract(p);
	f=f*f*(3.0-2.0*f);
	vec3 x=vec3(1,0,0);
	vec3 y=vec3(0,1,0);
	vec3 z=vec3(0,0,1);
	return mix(
		mix(mix(hash(a),hash(a+x),f.x),mix(hash(a+y),hash(a+x+y),f.x),f.y),
		mix(mix(hash(a+z),hash(a+x+z),f.x),mix(hash(a+y+z),hash(a+x+y+z),f.x),f.y),f.z);
}

void vertex() {
	local_point=VERTEX;
	eye=inverse(MODELVIEW_MATRIX)[3].xyz;
}

void fragment() {
	vec3 ray=normalize(local_point-eye);
	vec3 reach=(vec3(.5001)-sign(ray)*local_point)/max(abs(ray),vec3(.0001));
	float step_len=min(reach.x,min(reach.y,reach.z))*(1.0/16.0);
	vec3 total=vec3(0.0);
	float fire=phase*7.0;
	for(int i=0;i<16;i++) {
		vec3 p=local_point+ray*(float(i)+.5)*step_len;
		float z=p.z+.5;
		p.xy+=vec2(.21,-.079)*z;
		float n=vortex(vec3(p.xy*6.1,z*4.0-fire));
		float fizz=vortex(vec3(p.yx*13.2,z*8.-fire*1.7));
		float smoke=n*.87+fizz*.43-.65;
		float plume=length(p.xy)*3.32 + z*.75 - smoke*(.08+z*.82);
		float edge=1.0-smoothstep(.75,1.055,plume);
		float tail=1.0-smoothstep(.571,.984,z-smoke*.26);
		float base=smoothstep(.0,.147,z);
		float blue=1.0-smoothstep(.05,.359,z+.204*smoke);
		vec3 hot=mix(vec3(1.,.105,.014),vec3(1.2,.8,.316),1.0-smoothstep(.21,.958,plume));
		vec3 tint=mix(hot,vec3(.21,.46,1.77),blue);
		total+=tint*edge*tail*base*(.62+n*.566+fizz*.25);
	}
	ALBEDO=total*step_len*power*7.14;
	ALPHA=1.0;
}
