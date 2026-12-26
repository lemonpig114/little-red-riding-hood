shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled, fog_disabled;
#include "res://opening/gouache.gdshaderinc"
uniform sampler2D pigments : source_color,filter_linear,repeat_disable;
uniform float power=1.;
varying vec3 ink;
uniform bool foliage=false;
void vertex(){
	if(foliage){
		float gust=sin(1.6*TIME+VERTEX.x+.63*VERTEX.y)+.38*sin(3.4*TIME+VERTEX.z*1.5);
		VERTEX.x+=.035*gust*smoothstep(-.15,.32,VERTEX.y);
		VERTEX.y+=.014*sin(3.*TIME+VERTEX.x*2.);
	}
}
void fragment(){
	vec4 sample_ink=texture(pigments,UV);
	vec2 p=floor(UV*vec2(1392.,1056.));
	float tooth=paper(p);
	float wash=paper(floor(p/vec2(11.,5.)+tooth*.36));
	vec3 base=COLOR.rgb;
	// Suppress ink from occluders as the side wall comes into view.
	vec3 paint=clamp(sample_ink.rgb,base*.18,base*1.84+.02);
	ink=mix(base,paint,COLOR.a*sample_ink.a*.64);
	ink*=1.+wash*.12+tooth*.16;
	ALBEDO=vec3(1.);
}
void light(){
	vec3 n=normalize(NORMAL);
	float face=max(0.,dot(n,LIGHT));
	float sky=clamp(dot(n,VIEW_MATRIX[1].xyz),-1.,1.);
	float key=(.69*face+.31*smoothstep(-.03,.48,face))*ATTENUATION;
	vec3 fill=vec3(.71,.68,.79)*(.91+.25*sky);
	vec3 direct=vec3(1.36,.81,.38)*power*key;
	DIFFUSE_LIGHT+=ink*(fill+direct)+vec3(.004,.003,.008);
}
