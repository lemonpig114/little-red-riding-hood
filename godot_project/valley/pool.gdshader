shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture,filter_linear,repeat_disable;
uniform float seconds;
varying vec2 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;}
void fragment(){
	float x=world.x;
	float t=seconds;
	float d=UV.y*800.;
	float w=sin(x*.009+t*1.55)*3.+sin(x*.032+t*2.)*1.6;
	float dist=d-7.-w;
	if(dist<0.) discard;
	float rip=sin(d*.27+t*2.+sin(x*.008+t)*2.)+sin(x*.034-d*.215+t*2.7);
	vec2 uv=SCREEN_UV;
	uv.y-=2.*dist*fwidth(SCREEN_UV.y)/max(.001,fwidth(d));
	uv.x+=.005*rip;
	vec3 reflection=texture(screen,uv).rgb;
	float a=clamp(dist/480.,0.,1.);
	vec3 base=mix(vec3(.085,.34,.37),vec3(.012,.042,.077),sqrt(a));
	base=mix(base,reflection*vec3(.68,.93,.99),.6*(1.-a));
	base+=vec3(.23,.47,.44)*pow(max(rip*.5,0.),10.)*(1.-a);
	base+=vec3(.4,.55,.51)*(1.-smoothstep(0.,4.,dist));
	COLOR=vec4(base,.87+.13*a);
}
