shader_type spatial;
render_mode unshaded, cull_disabled;
#include "canopy.gdshaderinc"
uniform vec3 origin;
uniform vec3 sun;
uniform float power;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 local;
varying vec3 world;
varying vec3 n;
void vertex() {
	local=VERTEX;
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	n=MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment() {
	vec3 N=normalize(n);
	float night=smoothstep(.45,.75,day_loss);
	vec3 gap=morning(origin+world*.01,TIME);
	float direct=max(dot(N,sun),0.)*(.28+gap.x*gap.y);
	float wash=texture(grain,(local.xy+local.z*vec2(.42,.76))*.022).r;
	vec3 tint=pow(COLOR.rgb,vec3(2.2));
	vec3 sky=mix(vec3(.68,.68,.81),vec3(.22,.29,.51),night);
	vec3 light=sky*(.68+.32*N.y)+mix(vec3(1.42,1.15,.88),vec3(.55,.72,1.),night)*direct;
	vec3 to_fire=vec3(0.,-108.,0.)-local;
	float heat=exp(-dot(to_fire,to_fire)*.00034)*power;
	float bevel=pow(1.-abs(dot(N,vec3(0.,-.105,.994))),3.);
	float spec=pow(max(dot(N,normalize(vec3(-.46,.59,.68))),0.),16.);
	ALBEDO=tint*light*(.72+wash*.78)+vec3(.38,.13,.026)*heat*(.45+bevel)
		+vec3(.24,.15,.075)*spec*(1.-night*.8)+vec3(.032,.021,.022)*bevel;
}
