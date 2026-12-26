shader_type canvas_item;
render_mode unshaded;
#include "res://opening/sky_light.gdshaderinc"
varying float visibility;
void vertex(){
	visibility=COLOR.a;
}

// A small V formation. Individual strokes alternate flapping and gliding.
float flock(vec2 p,float t){
	vec2 a=p-vec2(mod(1.24+t*.038,3.4)-1.7,-.352+.032*sin(t*.31));
	if(abs(a.x)>.19 || abs(a.y)>.14)return 0.;
	float i=clamp(floor(a.x/.039+.5),-4.,4.);
	vec2 q=a-vec2(.039*i,.018*abs(i)+.009*sin(i*7.9+t*.6));
	float flap=sin(9.*t+2.7*i)*smoothstep(-.35,.62,sin(t*.87+i));
	float x=abs(q.x)/(.012+.003*cos(i*8.));
	float wing=q.y+x*(.006+.008*flap)+.003*sin(3.14*x);
	return (1.-smoothstep(.001,.0033,abs(wing)))*(1.-smoothstep(.65,1.,x));
}

void fragment(){
	// Both axes are measured in view heights. The disc never pans with trees
	// and only descends as the shared solar clock advances.
	vec2 p=(SCREEN_UV-.5)*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	vec3 sky=atmosphere_at(p);
	sky=mix(sky,vec3(.36,.236,.249),flock(p,sky_seconds)*.84);
	COLOR=vec4(sky,visibility);
}
