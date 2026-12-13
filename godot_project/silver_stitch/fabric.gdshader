shader_type canvas_item;
uniform float pull;
uniform vec2 grip;
void fragment(){
	vec2 q=(UV-grip)*vec2(1.77778,1.);
	float r=length(q);
	float spread=exp(-r*7.);
	float a=atan(q.y,q.x);
	float wrinkle=cos(a*6.+.3)*.7+cos(a*11.+.4)*.23;
	float seam=pull*spread*(.36*wrinkle+.55+.5*cos(a+1.));
	vec2 folded=UV+q*spread*pull*(.20+.105*wrinkle);
	vec3 c=texture(TEXTURE,folded).rgb*(1.+seam);
	COLOR=vec4(c,COLOR.a);
}
