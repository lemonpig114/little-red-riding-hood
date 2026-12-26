// Shared bridge survey in metres, increasing p.y flows downstream.
uniform float seconds=0.;
const vec2 EAST_COBBLE = vec2(5.14,-6.12);
const vec2 WEST_STONE = vec2(-4.92,-4.94);
vec3 wave(vec2 p) {
	// The middle threads advance faster. A pair of wakes refract the packet
	// past the ledges, so the same crest reaches different slabs at different times.
	float lateral=abs(p.x-.07*cos(.21*p.y));
	float bank=smoothstep(3.0,5.7,lateral);
	float v=mix(.94,.57,bank);
	vec2 east=p-EAST_COBBLE, west=p-WEST_STONE;
	float r2e=dot(east,east), r2w=dot(west,west);
	float ee=1./(1.+r2e*2.9), we=1./(1.+r2w*2.25);
	float lee=.17*ee*sin(1.78*east.y-1.93*east.x)+.18*we*cos(1.61*west.y+1.57*west.x);
	float t=seconds;
	float a=2.9*(p.y-v*t)+.9*sin(.83*p.x+.52*p.y)+lee;
	float b=1.57*(p.y-.51*t)-1.18*p.x+.71*cos(.95*p.y-.7*p.x);
	float c=4.1*p.y+.91*p.x-2.53*t+.43*cos(1.7*p.x-.63*p.y);
	float focus=.78+.23*bank;
	float h=focus*(.049*sin(a)+.032*sin(b)+.019*sin(c));
	float sx=focus*(.034*cos(a)*cos(.83*p.x+.52*p.y)-.037*cos(b)+.020*cos(c));
	float sy=focus*(.144*cos(a)+.050*cos(b)+.078*cos(c));
	return vec3(sx,sy,h);
}
