// Metres, +Y up. Both the painted path and the grove meet at z=0.
#include "grove_clock.gdshaderinc"
uniform sampler2D canopy : repeat_enable, filter_linear_mipmap;
uniform float day_loss=0.;

float opening_at(float d,float center,float width){
	float t=(d-center)/width;
	return exp(-t*t);
}

// x = open sky, y = moving leaf gaps, z = scattered light.
vec3 canopy_projection(vec3 p,float clock,vec2 slope,float evening){
	vec2 q=p.xz+p.y*slope;
	// Track the low sun across a clearing at the height of the footpath.
	// Limit the lateral drift of the large openings as the shadows lengthen.
	float road=2.1*smoothstep(28.,41.,p.x)+2.*smoothstep(76.,94.,p.x);
	float d=q.x+.1*p.z+evening*2.92*road;
	float sky=.65*opening_at(d,16.6,2.1)+opening_at(d,27.3,3.3)
		+opening_at(d,45.3,5.2)+.66*opening_at(d,62.1,2.6)
		+.42*opening_at(d,76.5,1.9)+opening_at(d,92.1,6.6);
	if (d>100.) {
		// Expanded sunlit Whiteflower Slope (124..186m) -> cool Giant Oak canopy shade (196..212m)
		// -> dappled combat glade & east woodland (226..302m) + bright highland crown openings
		sky+=.97*opening_at(d,124.,6.3)+.79*opening_at(d,139.,4.2)
			+.82*opening_at(d,154.,6.4)+1.02*opening_at(d,171.,8.2)
			+.76*opening_at(d,184.,4.4)+.32*opening_at(d,203.,3.2)
			+.74*opening_at(d,219.,4.5)+.96*opening_at(d,236.,7.2)
			+.68*opening_at(d,254.,4.6)+.52*opening_at(d,272.,4.2)
			+.84*opening_at(d,291.,5.8);
	}
	float wind=sin(q.x*.84+q.y*.37-clock*1.49);
	vec2 drift=vec2(.16*wind+.048*sin(2.8*d-clock*4.),.07*sin(clock*1.17+d));
	float broad=texture(canopy,(q+drift)*.044).r;
	float fine=texture(canopy,(q-drift*.62)*.146).r;
	float gaps=smoothstep(.39,.62,broad*.62+fine*.38);
	float veil=textureLod(canopy,vec2(d*.032,.38+.006*sin(clock*.61))+drift*.006,.84).r;
	float rays=sky*(.27+.73*smoothstep(.29,.69,veil));
	return vec3(sky,gaps,rays);
}

// Interpolate exposures, not projected UVs. A hit lasts less than a
// second, so sweeping a low sun through tall trees would strobe the leaves.
vec3 morning(vec3 p,float source_clock){
	float clock=source_clock-valley_phase_delay;
	if(day_loss<=0.)return canopy_projection(p,clock,vec2(.58,.42),0.);
	if(day_loss>=.75)return canopy_projection(p,clock,vec2(.46,.53),0.);
	if(day_loss>=.5){
		vec3 low=canopy_projection(p,clock,vec2(-2.92,1.90),1.);
		return mix(low,canopy_projection(p,clock,vec2(.46,.53),0.),smoothstep(.5,.75,day_loss));
	}
	vec3 overhead=canopy_projection(p,clock,vec2(0.,.25),0.);
	if(day_loss==.25)return overhead;
	if(day_loss<.25)return mix(canopy_projection(p,clock,vec2(.58,.42),0.),overhead,smoothstep(0.,.25,day_loss));
	return mix(overhead,canopy_projection(p,clock,vec2(-2.92,1.90),1.),smoothstep(.25,.5,day_loss));
}
