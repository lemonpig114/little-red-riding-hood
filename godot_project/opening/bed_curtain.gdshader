shader_type canvas_item;
global uniform bool low_quality;
uniform sampler2D sleeper : filter_linear,repeat_disable;
uniform sampler2D paw : filter_linear,repeat_disable;
uniform float eye;
uniform float light;
uniform float grip;
uniform float turn;
uniform float stir;
uniform vec2 drift;
uniform float clock;
uniform float tug;
uniform float surge;


float noise(vec2 p){
	vec3 q=fract(p.xyx*vec3(.106,.113,.097));
	q+=dot(q,q.yzx+33.3);
	return fract((q.x+q.y)*q.z);
}
void fragment(){
	vec2 p=UV*vec2(540.,360.);
	float y=p.y/320.;
	float sway=sin(1.87*clock+y*3.)*3.*y;
	float seam=218.+sway+7.*sin(y*6.2)+y*tug*13.;
	float gap=eye*(.8+5.*sin(3.14*y))+tug*2.;
	float d=abs(p.x-seam)-gap;
	float side=sign(p.x-seam);
	float u=d+7.*sin(y*3.8+p.x*.021)+sin(y*3.4)*tug*12.;
	float a=u*.153+sin(u*.036+y*1.83)+sin(u*.061)*.42;
	float fold=.44+.27*sin(a)+.16*sin(a*2.+.65)+.094*cos(3.*a+y);
	float thread=noise(floor(p*1.78));
	float stain=noise(floor(p*vec2(.26,.53)+thread*.54));
	float edge=sin(p.y*.52)+sin(p.y*1.04)*.48;
	float leaf=abs(sin(.142*p.y))*.79;
	float trim=1.-smoothstep(.48,1.,abs(d-15.-3.*sin(p.y*.108)));
	trim+=step(abs(d-14.-5.7*sin(p.y*.142)),1.7*leaf);
	trim+=1.-smoothstep(.45,1.2,abs(d-24.));
	trim+=1.-smoothstep(.45,1.2,abs(d-27.));
	float lace=step(d,5.+edge*1.81);
	float hem=smoothstep(291.,300.,p.y+sin(a)*8.);
	if(p.y<60. || hem>.8 || p.x<12. || p.x>527.)discard;
	vec3 dye=mix(vec3(.38,.27,.29),vec3(.93,.75,.54),fold);
	dye=mix(dye,vec3(.48,.175,.128),clamp(trim,0.,1.)*.84);
	dye+=lace*.15;
	float value=1.+.16*(thread-.5)+.11*(stain-.5)+.019*sin(p.y*2.);
	float warm=exp(-length((p-vec2(309.,166.))/vec2(285.,220.)));
	dye*=value*(.51+.50*warm)*(.59+.41*smoothstep(61.,106.,p.y));
	// The candle reveals a human profile first. Only the ear breaks its outline.
	vec2 q=(p-vec2(270.-82.*surge,180.+35.*surge)+drift+vec2(2.*sin(a),0.))/(vec2(354.,204.)*(1.+1.22*surge))+.5;
	float alpha=0.;
	float first=0.;
	float wrist=0.;
	vec2 hand=(p-vec2(224.,184.)+drift*.36)/vec2(430.,232.)+.5;
	int stride=low_quality?2:1;
	float weight=low_quality?1./9.:.04;
	for(int i=-2;i<=2;i+=stride){
		for(int j=-2;j<=2;j+=stride){
			vec2 off=vec2(float(i),float(j))*(.0026+.008*surge);
			alpha+=texture(TEXTURE,q+off).a;
			if(turn<1.)first+=texture(sleeper,q+off).a;
			if(grip>.0)wrist+=texture(paw,hand+off).a;
		}
	}
	float hood=mix(first,alpha,turn)*weight;
	// One pointed fold rises at the edge of the bonnet.
	vec2 tip=p+drift-vec2(246.,131.);
	float ear=1.-smoothstep(.3,4.,abs(tip.x-.51*tip.y)-.46*(tip.y+42.*stir));
	hood=max(hood,ear*stir*(1.-smoothstep(10.,39.,tip.y)));
	float cover=max(hood,wrist*weight*grip)*clamp(light,0.,1.);
	dye=mix(dye,dye*vec3(.18,.145,.24)+vec3(.029,.02,.043),cover*(.91-.08*fold));
	// A sliver of reflected fire in the dark seam. No direct view of the puppet.
	float opening=1.-smoothstep(-.4,1.5,d+edge);
	vec2 spot=vec2(p.x-seam,p.y-162.-sin(clock*1.5));
	float glint=exp(-dot(spot*vec2(.24,.45),spot*vec2(.24,.45)));
	dye=mix(dye,vec3(.047,.028,.058)+vec3(.98,.55,.16)*glint*eye,eye*opening);
	COLOR=vec4(dye,1.);
}
