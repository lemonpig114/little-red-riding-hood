shader_type canvas_item;
render_mode unshaded, blend_add;
#include "res://opening/sun_common.gdshaderinc"
void fragment(){
	vec2 p=UV;
	float x=p.x-p.y*cast_dir.x;
	float grove=smoothstep(17700.,18300.,x)*(1.-smoothstep(20200.,21140.,x));
	grove+=.48*smoothstep(6300.,7450.,x)*(1.-smoothstep(11500.,12600.,x));
	grove+=.32*smoothstep(1580.,2100.,x)*(1.-smoothstep(2700.,3240.,x));
	float fall=smoothstep(-1060.,-520.,p.y)*(1.-smoothstep(-440.,-45.,p.y));
	float gap=1.-leaf_shadow(vec2(x,20.),vec2(13.,4.));
	float shaft=1.-leaf_shadow(vec2(x,54.),vec2(8.,2.));
	float veil=.075+.925*gap*mix(.36,1.,shaft);
	COLOR=vec4(sun.rgb,grove*fall*power*.22*veil);
}
