shader_type canvas_item;
uniform float amount=1.;
void fragment(){
	vec2 q=(UV-.5)*2.;
	float v=smoothstep(.46,1.49,length(q))* .28+smoothstep(.65,1.,q.y)*.18;
	float n=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
	COLOR=vec4(vec3(.08,.047,.119)+.12*step(.5,n),amount*(v+.046*n));
}
