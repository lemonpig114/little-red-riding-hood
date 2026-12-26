shader_type canvas_item;
uniform float age;
uniform float rush;
uniform float ghost;
void fragment(){
	vec2 p=(UV*1254.-vec2(624.,746.))/339.;
	float r=length(p);
	float shine=exp(-abs(p.x+.35*p.y+.94-.42*age)*10.);
	float moon=.5+.5*dot(normalize(p+vec2(.0001)),vec2(-.74,-.67));
	float light=.31+.42*moon+.10*sin(age*1.72)+.13*shine;
	light*=1.-.32*smoothstep(1.1,2.,r);
	vec3 patina=mix(COLOR.rgb,vec3(dot(COLOR.rgb,vec3(.32,.58,.10))),.27);
	vec3 ink=patina*light*vec3(.88,.89,1.03);
	ink+=vec3(.06,.079,.105)*shine*(1.-smoothstep(.94,1.,r));
	ink+=vec3(.13,.019,.011)*rush*smoothstep(.62,1.22,r);
	COLOR.rgb=mix(ink,ink*vec3(.65,.41,.43),ghost);
}
