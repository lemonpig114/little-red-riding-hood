shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment(){
	vec2 p=UV*2.-1.;
	float d=dot(p,p);
	ALBEDO=vec3(.022,.009,.025);
	ALPHA=.74*max(0.,1.-d)*exp(-d*2.);
}
