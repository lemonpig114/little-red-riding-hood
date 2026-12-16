shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture,filter_linear;
void fragment(){
	vec2 uv=SCREEN_UV;
	vec3 rgb=texture(scene,uv).rgb;
	float h=fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.005837))));
	float v=smoothstep(.26,.74,length((uv-.5)*vec2(1.04,1.)));
	rgb*=1.-.44*v;
	rgb+=.042*(h-.5)*(.34+smoothstep(0.,.32,rgb.g));
	COLOR=vec4(rgb,1.);
}
