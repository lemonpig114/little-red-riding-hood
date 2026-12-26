shader_type canvas_item;
#include "res://opening/breeze.gdshaderinc"
#include "res://opening/linen_shape.gdshaderinc"
varying vec3 surface;
void vertex(){
	surface=drape_sheet(VERTEX,UV,MODEL_MATRIX[3].x);
	VERTEX=surface.xy;
}
float band(float d,float radius){
	return 1.-smoothstep(radius-.5,radius+.5,abs(d));
}
void fragment(){
	vec2 p=UV*size_px;
	float bottom=size_px.y-p.y;
	float edge=min(p.x,size_px.x-p.x);
	vec3 n=normalize(cross(dFdx(surface),dFdy(surface)));
	n*=sign(n.z);
	vec3 cloth=style==1.?vec3(.59,.74,.73):vec3(.99,.925,.81);
	vec3 thread=style==1.?vec3(.82,.86,.77):vec3(.64,.32,.25);
	float stripe=band(bottom-10.,1.1)+band(bottom-15.,.6);
	if(style==2.)stripe+=band(edge-9.,.85);
	if(style==1.)stripe+=band(bottom-20.,2.)+.15*band(mod(p.x,17.)-8.,1.3);
	cloth=mix(cloth,thread,clamp(stripe,0.,1.)*.83);
	// Turned selvage and an overlapping flap casting a soft contact shadow.
	float flap=p.y-13.-2.*sin(UV.x*3.14159);
	float seam=min(bottom,edge);
	float shade=.84+.28*dot(n,normalize(vec3(-.8,-.38,.62)));
	shade+=.045*sin(p.x*.29+.5*sin(p.y*.06)+UV.y*3.)+.023*sin(p.x*.47+UV.y*9.);
	shade-=.21*exp(-abs(flap-2.)*.33)+.13*exp(-p.y*.19);
	shade+=.09*band(flap+1.,1.)-.09*band(seam-3.,.65)+.055*band(seam-4.,.6);
	shade-=.22*exp(-length(vec2(edge-8.,p.y-4.))*.15);
	float grain=fract(52.982*fract(dot(floor(p*1.65),vec2(.06711,.005837))));
	shade+=.037*(grain-.5);
	COLOR=vec4(cloth*shade+vec3(.025,.015,.008),1.);
}
