shader_type spatial;
render_mode unshaded,cull_disabled,depth_prepass_alpha;
#include "res://opening/river_projection.gdshaderinc"
uniform sampler2D soil : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D shore : source_color, filter_linear_mipmap, repeat_disable;
varying vec2 p;
void vertex(){
	p=vec2(VERTEX.x-216.,-VERTEX.z);
	VERTEX=river_view(VERTEX);
}
void fragment(){
	vec4 bank=texture(shore,gravel_uv(p));
	float dry=smoothstep(-.03,.53,-UV.x);
	vec3 brush=texture(soil,p*vec2(.28,.53)).rgb;
	vec3 silt=mix(vec3(.27,.159,.084),vec3(.47,.251,.114),dry);
	silt*=clamp(.61+brush.g, .65,1.34);
	float grain=fract(52.982*fract(dot(floor(p*29.),vec2(.06711,.005837))))-.5;
	float contact=1.-smoothstep(.04,.48,abs(UV.x));
	ALBEDO=mix(silt,bank.rgb,bank.a*(.23+.43*contact))+grain*.048;
	ALPHA=bend_visibility(p)*(1.-smoothstep(.26,1.41,-UV.y+grain*.13))*(1.-smoothstep(.02,.95,UV.x)*.8);
}
