shader_type spatial;
render_mode unshaded;
uniform float power;
uniform float clock;
uniform float lean;
varying float height;
void vertex(){
	height=(-VERTEX.y-85.)/44.;
	float tip=pow(1.-height,2.);
	VERTEX.x+=tip*(4.*sin(clock*7.)+2.*sin(clock*12.3)-lean*22.);
	VERTEX.y+=tip*3.*sin(clock*9.1);
}
void fragment(){
	float core=smoothstep(.1,.85,dot(NORMAL,VIEW))*smoothstep(.04,.54,height);
	ALBEDO=mix(vec3(1.,.53,.074),vec3(1.,1.,.81),core)*(.9+power*.39);
}
