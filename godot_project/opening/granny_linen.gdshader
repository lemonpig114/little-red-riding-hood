shader_type canvas_item;
#include "res://opening/breeze.gdshaderinc"
uniform vec2 span;
uniform sampler2D linen : filter_linear_mipmap,repeat_disable;
uniform float left;
uniform float kind;
uniform float gust;
varying vec3 fabric;
void vertex(){
	float v=UV.y;
	float u=UV.x;
	float x=left+VERTEX.x;
	float y=-363.+24.*sin(PI*x/834.)-7.*x/834.;
	float arch=sin(PI*clamp((VERTEX.x-8.)/(span.x-16.),0.,1.));
	float hang=sin(PI*v);
	float luff=sin(3.85*seconds+u*5.-v*4.+kind);
	float wind=breeze(vec2(x,y),.25+.32*v);
	float draw=gust*(kind>1.5?1.:.29);
	float angle=draw*(1.04+.23*u+.035*luff)+(.05+.24*wind+.04*luff)*(1.-draw);
	float a=VERTEX.x+v*(7.*sin(8.*u)+6.*wind*luff)+6.*hang*sin(6.*u+kind);
	float drape=sin(.073*a+kind+.87*sin(.029*a+2.*v));
	float tuck=sin(.137*a+v*2.+kind);
	float depth=(.22+.78*smoothstep(0.,.38,v))*(10.*drape+2.5*tuck+5.*sin(.046*a+v));
	depth+=hang*arch*(17.+26.*wind)+v*(4.*wind+6.*draw)*sin(.056*a+3.*seconds-v*5.);
	float hem=4.*sin(9.*u+kind+v*2.)+3.*drape+1.4*tuck;
	float length_px=span.y*v;
	VERTEX.x+=-length_px*sin(angle)+hang*(.5-u)*18.+v*hem*.68;
	VERTEX.y=y+length_px*cos(angle)+arch*(11.-v*5.)-2.+hem*v+depth*.13;
	VERTEX.y+=v*v*(draw*8.+wind*4.)*luff;
	fabric=vec3(VERTEX,depth);
}
float thread(float d,float r){
	return 1.-smoothstep(r-.58,r+.58,abs(d));
}
void fragment(){
	vec2 p=UV*span;
	float bottom=span.y-p.y;
	float edge=min(p.x,span.x-p.x);
	vec3 N=normalize(cross(dFdx(fabric),dFdy(fabric)));
	N*=sign(N.z);
	vec3 base=kind==1.?vec3(.79,.81,.71):vec3(.98,.90,.785);
	vec3 silk=kind==1.?vec3(.41,.49,.42):vec3(.63,.28,.20);
	float repeat_x=abs(mod(p.x-5.,20.)-10.);
	float jacquard=thread(repeat_x+abs(bottom-17.)-4.,.9);
	float pattern=thread(bottom-8.,1.1)+thread(bottom-11.,.6)+thread(bottom-23.,.75);
	pattern+=.82*jacquard+.86*thread(repeat_x+abs(bottom-17.),1.3);
	pattern+=.72*thread(edge-8.,.8);
	base=mix(base,silk,clamp(pattern,0.,1.)*.82);
	float flap=p.y-13.-2.*sin(UV.x*PI);
	float seam=min(bottom,edge);
	float light=.82+.28*dot(N,normalize(vec3(-.8,-.42,.65)));
	light+=.035*sin(.29*p.x+.5*sin(.06*p.y)+3.*UV.y)+.016*sin(.47*p.x+7.*UV.y);
	light-=.23*exp(-abs(flap-2.)*.33)+.14*exp(-p.y*.19);
	light+=.12*thread(flap+1.,1.)-.11*thread(seam-3.,.65)+.055*thread(seam-4.,.6);
	light-=.26*exp(-length(vec2(edge-8.,p.y-6.))*.14);
	float tooth=fract(52.982*fract(dot(floor(p),vec2(.06711,.005837))));
	light+=.054*(tooth-.5);
	vec4 flax=texture(linen,UV);
	base*=mix(vec3(1.),flax.rgb*vec3(1.09,1.17,1.29),.46);
	COLOR=vec4(base*light+vec3(.03,.016,.016),flax.a);
}
