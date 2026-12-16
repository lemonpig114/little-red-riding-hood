shader_type canvas_item;
#include "res://opening/breeze.gdshaderinc"
uniform vec2 size_px;
uniform float style;
varying vec3 surface;

void vertex(){
	float u=UV.x, v=UV.y;
	float x=MODEL_MATRIX[3].x+VERTEX.x;
	float line=-329.+42.*sin(3.141593*(x-930.)/820.);
	float a=clamp((VERTEX.x-7.)/(size_px.x-14.),0.,1.);
	float arc=sin(3.141593*a);
	float wind=breeze(vec2(x,line),.16+.38*v);
	float phase=seconds*3.9-.006*x-5.*v;
	float soft=sin(phase)+.32*sin(2.2*phase+u*6.);
	float gust=wind*(1.+.13*soft);
	float hang=sin(3.14159*v);
	float width=size_px.x;
	// Two pinned corners, gathering at the clips, deeper travelling folds at the free edge.
	float s=VERTEX.x+v*(7.*sin(u*7.+style)+6.*gust*soft)+hang*6.*sin(u*5.+style);
	float drape=sin(s*.081+style+.8*sin(s*.031+v*3.));
	float fold=sin(s*.144+v*2.+style);
	float depth=(.23+.77*smoothstep(0.,.38,v))*(9.*drape+3.*fold+5.*sin(s*.043+v));
	depth+=hang*arc*(13.+33.*wind)+4.*gust*v*sin(s*.06+phase);
	float edge=sin(u*8.+style+v*2.)*5.+4.*drape+2.*fold;
	float reach=size_px.y*v;
	VERTEX.x+=reach*(.24*gust+.04*hang)+hang*(.5-u)*17.+v*edge*.66;
	VERTEX.y=line+reach+arc*(10.+style*2.-v*5.)-2.+v*edge;
	VERTEX.y-=reach*(.042*gust*gust)+7.*gust*v*v*sin(phase+u*4.);
	VERTEX.y+=depth*.13;
	surface=vec3(VERTEX,depth);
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
