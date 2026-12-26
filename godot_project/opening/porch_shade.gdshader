shader_type canvas_item;
varying vec2 p;
void vertex(){p=VERTEX;}
float strip(vec2 pos, vec2 a, vec2 b, float width){
	vec2 v=b-a;
	float t=clamp(dot(pos-a,v)/dot(v,v),0.,1.);
	return 1.-smoothstep(.08,1.,length(pos-a-v*t)/width);
}
void fragment(){
	vec2 q=vec2(p.x,p.y*2.4);
	float base=strip(q,vec2(-413.,-50.),vec2(680.,-34.),98.);
	float sill=strip(q,vec2(-157.,-12.),vec2(123.,-12.),36.);
	float hedge=strip(q,vec2(-1060.,-134.),vec2(-395.,-119.),97.);
	float chair=strip(q,vec2(740.,-12.),vec2(906.,-2.),68.);
	float density=.48*chair+.43*base+.22*sill+.24*hedge;
	COLOR=vec4(.145,.095,.168,min(.74,density));
}
