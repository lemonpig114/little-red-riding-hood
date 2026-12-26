shader_type spatial;
render_mode unshaded,cull_disabled;
uniform vec3 sun;
uniform float seconds;
varying vec3 p;
varying float lit;
varying float leaf;
varying float up;
void vertex(){
	p=VERTEX;
	leaf=1.-step(.96,COLOR.a);
	up=NORMAL.y;
	lit=dot(NORMAL,sun);
	VERTEX.x+=leaf*.06*(sin(1.6*seconds+p.x+.63*p.y)+.4*sin(3.4*seconds+p.z*1.5));
}
float grain(vec2 uv){vec3 h=fract(uv.xyx*vec3(.1031,.1030,.0973)); h+=dot(h,h.yzx+33.33); return fract((h.x+h.y)*h.z)-.5;}
void fragment(){
	vec2 uv=vec2(p.x+p.z*.34,p.y);
	float tooth=grain(floor(uv*81.));
	float wash=grain(floor(uv*mix(vec2(19.,3.),vec2(12.,14.),leaf)+tooth*.4));
	float clump=grain(floor(uv*vec2(5.,8.)+wash*.42));
	float fleck=wash*.54+clump*.68;
	float band=smoothstep(.0,.46,lit*.69+leaf*(up*.66+.18+fleck));
	if(leaf>.5 && abs(NORMAL.z)<.39+fleck*.51)discard;
	vec3 pigment=COLOR.rgb*(vec3(.78,.70,.86)+vec3(.69,.54,.21)*band);
	pigment*=.84+.22*smoothstep(-.2,4.,p.y)+tooth*.10+wash*.14;
	float fog=smoothstep(4.,19.,-p.z);
	vec3 air=mix(vec3(.52,.31,.39),vec3(.93,.57,.49),fog);
	pigment=mix(pigment,air,.29+.51*fog);
	ALBEDO=pow(pigment,vec3(2.2));
}
