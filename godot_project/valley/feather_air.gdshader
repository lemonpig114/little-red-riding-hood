shader_type canvas_item;
render_mode unshaded;

// Roll and simulation age come from the projectile, so the wind also
// pauses on hit stop. Both projectiles travel along local +X.
uniform vec2 flight;
uniform float needle_speed=0.;
varying vec2 point;

void vertex(){
	point=VERTEX;
}

float bell(float d){
	return exp(-d*d);
}

void fragment(){
	float roll=flight.x;
	float age=flight.y;
	bool steel=needle_speed>0.;
	// The needle's origin is its tip. Stretch the same current along the
	// shaft and confine it to the distance actually flown since release.
	float s=steel ? -point.x*.48 : 64.-point.x;
	float wet;
	if(steel){
		float reach=age*needle_speed*.48;
		wet=smoothstep(0.,7.,s)*(1.-smoothstep(86.,199.,s));
		wet*=1.-smoothstep(reach-18.,reach,s);
	}else{
		wet=smoothstep(-6.,9.,s)*(1.-smoothstep(99.,199.,s));
		wet*=1.-smoothstep(69.+age*770.,117.+age*770.,s);
	}
	if(wet<.001)discard;
	float u=clamp(s/116.,0.,1.);
	float web=sin(3.141593*u);
	// The spread primary curves about five units off the flight axis. Match
	// its varying projected span, then let go near the feather's widest part.
	float twist=roll+.50*(.50-u);
	float span=16.*web*cos(twist);
	float center=web*5.*cos(roll)-sin(roll)*(1.9-1.6*u);
	float radius=sqrt(span*span+3.);
	float free_air=smoothstep(58.,129.,s);
	float past=roll-max(0.,s-54.)*.014;
	float stream=s-age*(steel ? 764. : 512.);
	float eddy=sin(stream*.062)+.33*sin(stream*.121+.75*sin(stream*.042));
	float wake=free_air*(5.*sin(past*1.8+s*.033)+1.75*eddy);
	center=mix(center,0.,free_air)+wake;
	radius=mix(radius,2.+7.*cos(past*2.),free_air);
	if(steel){
		// Follow the taper, then let the two narrow streams fold together
		// just behind the blunt end. The shaft itself never rolls.
		center=wake*.51;
		radius=mix(1.1+5.9*smoothstep(0.,49.,s),2.7*cos(past*2.),free_air);
	}
	float spread=smoothstep(-3.,36.,s);
	float vapor=0.;
	float streak=0.;
	float fleck=0.;
	for(int i=0;i<2;i++){
		float side=i==0 ? -1. : 1.;
		float wave=.052*stream+side*1.8+roll*.47;
		float fold=sin(wave+.73*sin(wave*.67))+.32*cos(.106*stream+side*2.8);
		float y=side*(point.y*(steel ? 1.94 : 1.)-center)-radius;
		float peel=spread*(1.58+(1.25+free_air*2.9)*fold+2.*free_air);
		float width=3.+spread*2.8+2.*free_air;
		float swirl=.5+.5*sin(wave*.94+side*roll);
		float ripple=sin(.097*stream+side*2.3+.52*fold);
		float h=y-peel;
		// Stretch the shear along the stream, breaking the edges into fibres.
		float wisps=sin(1.87*h+wave)+.56*sin(3.27*h-.069*stream+.51*fold);
		float density=.78+.18*wisps+.14*ripple;
		vapor+=bell(h/width)*(.36+.16*swirl)*density;
		float core=bell((h-.45*wisps)/1.21);
		float outer=spread*(5.4+2.15*ripple+free_air*2.9);
		float wisp=bell((h-outer)/.82);
		streak+=core*(.17+.66*swirl)*(.68+.32*ripple);
		streak+=wisp*(.07+.65*(1.-swirl))*spread;
		float edge=bell((h-outer*.6)/(.64+.34*swirl));
		streak+=edge*.39*smoothstep(-.37,.87,fold);
		fleck+=bell((h-outer-2.9*ripple)/.91)*pow(max(0.,sin(.119*stream+side*1.64)),6.);
	}
	float alpha=wet*min(.86,vapor+.7*streak+.71*fleck);
	vec3 ember=mix(vec3(.73,.056,.082),vec3(1.,.255,.126),smoothstep(.02,.62,streak));
	ember+=vec3(.2,.3,.16)*max(fleck,smoothstep(.57,.92,streak));
	COLOR=vec4(ember,alpha);
}
