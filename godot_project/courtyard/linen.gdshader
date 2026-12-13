shader_type spatial;
render_mode unshaded,cull_disabled,depth_prepass_alpha,fog_disabled;
#include "res://courtyard/sun.gdshaderinc"
uniform sampler2D linen : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D silhouette : filter_linear, repeat_disable;
uniform vec4 crop = vec4(0.,0.,1.,1.);
uniform vec2 origin;
uniform float gust=0.;
uniform float pull=0.;
uniform vec2 stitch;
uniform float scale_shadow=1.15;
varying vec3 point;
void vertex(){
	float u=UV.x;
	float v=UV.y;
	float h=sin(u*3.14159);
	float w=clock_time*2.35+u*4.1-2.9*v;
	// Pin the head seam to the catenary. The hem trails the upper rows.
	float swell=gust*v*v*(.86+.14*sin(7.*u+clock_time));
	float folds=.032*sin(46.*u+2.*v+sin(w))+.06*sin(21.*u+v+w*.23);
	VERTEX.z+=v*(.085*sin(w)+folds)+swell;
	VERTEX.x+=v*(.065*sin(1.23*clock_time-v+u)+.29*swell);
	VERTEX.y+=.11*(u-.5)*(u-.5)*4.+v*(.029*cos(w+8.*u)+.42*swell*swell);
	point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec4 fabric=texture(linen,crop.xy+UV*crop.zw);
	if(fabric.a<.05) discard;
	// Back projection in world units. A billow moves through the light cone.
	float lift=point.z+1.;
	vec2 q=(point.xy-origin-vec2(-.35,.24)*lift)/scale_shadow;
	vec2 pos=vec2(860.,1210.)/vec2(1960.,1520.)+vec2(q.x,-q.y)/(vec2(1960.,1520.)*.00275);
	vec2 b=vec2(.0014,.0018);
	float shadow=texture(silhouette,pos).a*.36;
	shadow+=.16*(texture(silhouette,pos+b).a+texture(silhouette,pos-b).a+texture(silhouette,pos+vec2(b.x,-b.y)).a+texture(silhouette,pos+vec2(-b.x,b.y)).a);
	float wrinkles=clamp(normalize(cross(dFdx(point),dFdy(point))).x,-.7,.7);
	float shade=smoothstep(.52,1.,UV.y)*.1;
	float sun=fleck(point)*smoothstep(.25,.96,1.-UV.y)*smoothstep(.42,.97,abs(UV.x-.5)*2.);
	vec3 col=fabric.rgb*vec3(1.04,1.,.97);
	col*=1.-finish_amount*(shade+.25*sun+.20*wrinkles);
	vec3 ink=vec3(.315,.225,.31)+fabric.rgb*.12+vec3(.03,.02,.03)*pull;
	col=mix(col,ink,shadow*(.78-.13*UV.y));
	vec2 r=abs((pos-stitch)*vec2(5.39,4.18));
	float sparkle=1.-smoothstep(.219,.26,sqrt(r.x)+sqrt(r.y));
	col=mix(col,vec3(1.,.87,.57),sparkle*pull);
	ALBEDO=pow(col,vec3(2.2));
	ALPHA=fabric.a;
}
