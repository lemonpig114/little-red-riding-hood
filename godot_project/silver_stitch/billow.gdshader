shader_type canvas_item;
uniform float travel;
void fragment(){
	vec2 p=UV;
	float v=travel*2.7-.35-p.x+.13*sin(p.y*3.3+travel*4.)+.09*p.y;
	float fold=sin(24.*v+3.*p.y)+.6*sin(52.*v-1.9*p.y)+.38*cos(12.*v+6.*p.y);
	float grain=fract(sin(dot(floor(FRAGCOORD.xy),vec2(12.9898,78.233)))*43758.);
	vec3 c=mix(vec3(.79,.71,.65),vec3(1.,.974,.874),.66+.23*fold+.075*grain);
	c-=.07*(1.-smoothstep(.001,.004,abs(v-.032)));
	COLOR=vec4(c,smoothstep(.0,.009,v)*(1.-smoothstep(.99,1.,v)));
}
