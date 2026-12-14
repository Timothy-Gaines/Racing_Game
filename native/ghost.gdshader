shader_type spatial;
render_mode unshaded,depth_prepass_alpha,cull_back,shadows_disabled;
uniform float strength=1.0;
void fragment() {
	float edge=pow(1.0-max(0.,dot(NORMAL,VIEW)),2.5);
	ALBEDO=mix(vec3(.032,.33,.46),vec3(.43,.93,1.),edge);
	ALPHA=(.20+.45*edge)*strength;
}
