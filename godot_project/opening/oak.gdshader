shader_type spatial;
render_mode cull_disabled,ambient_light_disabled,specular_disabled;
uniform float seconds;
uniform float power=1.;
varying vec3 wood;
varying float leaf;
void vertex(){
	// Settle all roots and surface plants on the same bank as the yard.
	float slope=1.29*smoothstep(7.3,14.7,-VERTEX.x);
	float ground=.24+slope;
	float above=VERTEX.y-ground;
	if(above<.26 && VERTEX.y<2.){
		VERTEX.y=ground+max(-.018,above);
	}
	wood=VERTEX;
	leaf=1.-step(.96,COLOR.a);
	float gust=sin(1.6*seconds+wood.x+.63*wood.y)+.4*sin(3.4*seconds+wood.z*1.5);
	VERTEX.x+=leaf*gust*.036;
	VERTEX.y+=leaf*.021*sin(wood.x*3.+seconds*3.);
}
float paper(vec2 p){return fract(52.982*fract(dot(p,vec2(.06711,.005837))))-.5;}
void fragment(){
	if(wood.y<.223+1.29*smoothstep(7.3,14.7,-wood.x))discard;
	vec2 p=vec2(wood.x+.43*wood.z,wood.y);
	float tooth=paper(floor(p*117.));
	float wash=paper(floor(p*vec2(14.,23.)+tooth*.3));
	float ridges=paper(floor(vec2(p.x*24.+sin(p.y*2.+wood.x)*2.,p.y*2.)+tooth*.5));
	vec3 ink=pow(COLOR.rgb,vec3(2.2))*(1.+wash*.22+tooth*.19+.15*ridges*(1.-leaf));
	ALBEDO=ink;
	EMISSION=ink*vec3(.72,.72,.78)*mix(.46,1.,smoothstep(0.,1.9,p.y))+vec3(.012,.009,.02);
}
void light(){
	float d=dot(NORMAL,LIGHT);
	float k=mix(max(0.,d),.5+.47*d,leaf*.72);
	DIFFUSE_LIGHT+=power*vec3(1.32,.83,.41)*ATTENUATION*(.48*k+.52*floor(4.*k+.55)*.25);
}
