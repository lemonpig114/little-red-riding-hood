shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha, fog_disabled;
#include "res://courtyard/sun.gdshaderinc"
uniform sampler2D linen : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D silhouette : filter_linear,repeat_disable;
uniform sampler2D grandma : filter_linear,repeat_disable;
uniform vec2 origin;
uniform vec2 old_feet;
uniform vec2 hand;
uniform vec2 axis;
uniform float prop;
uniform float gust;
uniform float gather;
uniform float sign_side;
uniform float strength;
uniform float witness;
varying vec3 paper;
varying float crease;
void vertex(){
	float side=sign_side;
	float inner=side<0.?UV.x:1.-UV.x;
	float phase=clock_time*2.1+UV.x*6.3+side-3.95*UV.y;
	float f=UV.y;
	float pleat=.65*sin(29.*UV.x+phase*.46)+.35*cos(58.*UV.x+phase*.33);
	crease=pleat;
	float billow=gust*f*f*(.78+.22*sin(phase));
	VERTEX.z+=f*(.096*sin(phase)+.051*pleat)+billow+.12*gather*pleat;
	VERTEX.x+=f*(.038*sin(phase*.77)+.2*billow);
	VERTEX.x+=side*gather*inner*(.81+.92*pow(f,.82))*(side<0.?1.:.75);
	VERTEX.y+=.062*(.5-UV.x)*(.5-UV.x)*4.+f*(.029*pleat+.46*billow*billow+.28*inner*gather);
	paper=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
float sample_ink(sampler2D tex,vec2 p,float w){
	vec2 q=vec2(w,.0);
	return texture(tex,p).a*.32+.17*(texture(tex,p+q).a+texture(tex,p-q).a+texture(tex,p+q.yx).a+texture(tex,p-q.yx).a);
}
float segment(vec2 p,vec2 a,vec2 b){
	vec2 v=b-a;
	vec2 d=p-a;
	return length(d-v*clamp(dot(d,v)/max(.001,dot(v,v)),0.,1.));
}
float long_shadow(vec2 p){
	vec2 coord=vec2(dot(p,vec2(axis.y,-axis.x)),dot(p,axis));
	float y=coord.y;
	float edge=mix(.033,.014,smoothstep(.08,.94,y));
	edge*=1.-smoothstep(1.04,1.17,y);
	float body=max(abs(coord.x)-edge,max(.083-y,y-1.17));
	float hilt=segment(coord,vec2(0.,-.08),vec2(0.,.10))-.017;
	float grip=segment(coord,vec2(-.127,.068),vec2(0.,.1))-.016;
	grip=min(grip,segment(coord,vec2(.127,.068),vec2(0.,.1))-.016);
	return 1.-smoothstep(-.009,.014,min(body,min(hilt,grip)));
}
void fragment(){
	vec4 fabric=texture(linen,UV);
	if(fabric.a<.045)discard;
	vec2 pt=paper.xy+vec2(.23,-.08)*(paper.z+1.);
	vec2 q=pt-origin;
	vec2 local=(vec2(1024.,1200.)+q*vec2(1.,-1.)*2.32/(.0070125*1.055))/vec2(2048.,1664.);
	float kid=sample_ink(silhouette,local,.0021);
	kid=max(kid,prop*long_shadow(pt-hand));
	vec2 g=(vec2(1120.,1580.)+(pt-old_feet)*vec2(1.,-1.)/.001675)/vec2(2112.,1728.);
	float elder=sample_ink(grandma,g,.003);
	float shadow=max(kid*.77*strength,elder*.7*witness);
	float wrinkle=clamp(normalize(cross(dFdx(paper),dFdy(paper))).x,-.68,.68);
	float sun=fleck(paper)*smoothstep(.22,.94,1.-UV.y)*smoothstep(.36,.94,abs(UV.x-.5)*2.);
	vec3 c=fabric.rgb*vec3(1.04,1.,.966);
	c*=1.-.25*sun-.16*wrinkle-.046*crease-.067*smoothstep(.52,1.,UV.y);
	vec3 pigment=vec3(.283,.185,.25)+fabric.rgb*.13;
	c=mix(c,pigment,shadow);
	ALBEDO=pow(max(c,vec3(.0)),vec3(2.2));
	ALPHA=fabric.a;
}
