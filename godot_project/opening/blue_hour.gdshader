shader_type canvas_item;
render_mode unshaded,blend_disabled;
uniform sampler2D scene : hint_screen_texture,filter_nearest,repeat_disable;
uniform float amount;
void fragment(){
	vec3 color=texture(scene,SCREEN_UV).rgb;
	float value=dot(color,vec3(.28,.58,.14));
	float edge=smoothstep(.21,.72,length(SCREEN_UV-vec2(.48,.59)));
	vec3 blue=vec3(.53,.69,1.06)*value;
	vec3 dusk=mix(color*vec3(.54,.68,.99),blue,.51);
	dusk+=vec3(.006,.014,.047)*smoothstep(.0,.17,value);
	float glow=smoothstep(.36,.84,value);
	dusk+=glow*color*vec3(.41,.24,.07);
	float crimson=smoothstep(.035,.19,color.r-max(color.b,color.g));
	dusk.r+=.31*crimson*color.r;
	float horizon=(1.-smoothstep(.32,.69,SCREEN_UV.y))*smoothstep(.25,.55,value);
	dusk+=vec3(.14,.047,.008)*horizon;
	dusk*=1.-edge*.19;
	COLOR=vec4(mix(color,dusk,amount),1.);
}
