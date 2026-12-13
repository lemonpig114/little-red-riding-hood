shader_type spatial;
render_mode unshaded,cull_disabled;
#include "res://courtyard/sun.gdshaderinc"
uniform vec3 dye=vec3(.41,.26,.18);
uniform bool path=false;
varying vec3 p;
varying vec3 n;
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec3 c=dye;
	if(path){
		vec2 v=p.xz;
		float on_top=smoothstep(.62,.9,n.y);
		float d=wash(v*vec2(3.,7.)+p.y*9.)*.26+wash(v*vec2(19.,33.))*.27+wash(v*vec2(85.,137.))*.27+.2*hash21(floor(v*305.));
		float verge=smoothstep(.24,.78,abs(v.y+.11)+.45*(d-.5));
		c=mix(vec3(.66,.558,.483),vec3(.293,.347,.236),verge);
		c+=vec3(.7,.6,.5)*(d-.48);
		c=mix(vec3(.125,.095,.135),c,on_top);
		c*=1.-.21*smoothstep(.36,.7,v.y);
	}else{
		vec2 st=vec2(p.x+p.z*.8,p.y);
		float fiber=wash(st*vec2(97.,5.)+3.*wash(st*4.));
		float light=dot(n,normalize(vec3(-.63,.68,.4)));
		c*=.83+.39*light+.46*(fiber-.5)+.19*wash(st*31.);
	}
	ALBEDO=pow(max(glaze(c,p,1.),vec3(0)),vec3(2.2));
}
