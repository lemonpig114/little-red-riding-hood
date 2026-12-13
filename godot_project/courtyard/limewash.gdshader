shader_type spatial;
render_mode unshaded,cull_disabled;
#include "res://courtyard/sun.gdshaderinc"
varying vec3 p;
varying vec3 ink;
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	ink=COLOR.rgb;
}
void fragment(){
	vec2 q=p.xy+p.z*vec2(.24,.53);
	float stroke=wash(q*vec2(8,4)+.7*wash(q*8.))*.52 + wash(q*vec2(27,14))*.28 + wash(q*vec2(146,48))*.20;
	float light=smoothstep(.24,.72,stroke);
	vec3 c=ink*(.76+.33*light+.14*stroke);
	c+=vec3(.041,.031,.029)*smoothstep(.62,.68,stroke);
	c*=1.-.13*smoothstep(2.8,3.5,p.y)*float(p.y<3.65);
	ALBEDO=pow(glaze(c,p,.88),vec3(2.2));
}
