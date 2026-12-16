shader_type canvas_item;
#include "res://opening/breeze.gdshaderinc"
void vertex(){
	vec2 p=VERTEX;
	float x=p.x;
	// Projected planting lines for the front facade and the receding east wall.
	float side=max(x-583.,0.);
	float foot=-41.+.045*min(x,583.)-.43*side;
	float sill=foot-163.;
	float box=max(1.-smoothstep(93.,123.,abs(x+359.)),1.-smoothstep(93.,123.,abs(x-335.)));
	box=max(box,1.-smoothstep(32.,46.,abs(x-662.)));
	float h=sill-p.y;
	float vine=(.9+.65*sin(.105*p.y+.019*x));
	float tip=smoothstep(3.,51.,abs(h))*(h>0.?8.:5.);
	float weight=mix(vine,tip,box);
	weight=mix(weight,8.*smoothstep(3.,65.,foot-p.y),smoothstep(-101.,-79.,p.y-foot));
	float flow=breeze(p,.10);
	VERTEX.x+=weight*flow*(1.+.1*sin(.086*x-6.*seconds));
	VERTEX.y+=.21*weight*flow*flow*sign(h+150.*step(-90.,p.y-foot));
}
