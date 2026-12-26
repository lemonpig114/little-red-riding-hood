shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
uniform float power;
varying vec3 local;
void vertex(){ local=VERTEX; }
void fragment(){
	float pane=fract(atan(local.x,local.z)*.95493+.5);
	float h=(-local.y-65.)/86.;
	float border=smoothstep(.0,.10,min(pane,1.-pane))*smoothstep(.0,.18,min(h,1.-h));
	float facing=clamp(dot(NORMAL,VIEW),0.,1.);
	float streak=1.-smoothstep(.012,.043,abs(pane-.23+h*.18));
	streak*=1.-smoothstep(.08,.31,abs(h-.34));
	float glow=exp(-pow(abs(h-.52)*2.7,2.))*power;
	vec3 honey=mix(vec3(.31,.068,.009),vec3(1.,.53,.095),border);
	ALBEDO=honey*(.52+.74*glow)+vec3(.45,.35,.19)*streak+.1*(1.-facing);
	ALPHA=clamp(.85-.44*facing*border+.16*streak,.35,.94);
}
