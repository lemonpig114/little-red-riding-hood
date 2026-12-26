shader_type canvas_item;
render_mode unshaded;

uniform int mode;
uniform vec2 push;
uniform float phase;
uniform float clock;
uniform float radius;
uniform float floor_offset;
varying vec4 fleck;
varying vec2 grain_seed;
varying float height;

float hash(vec2 xy){
	vec3 q=fract(xy.xyx*vec3(.1031,.1030,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float wash(vec2 p){
	vec2 cell=floor(p);
	vec2 u=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash(cell),hash(cell+vec2(1.,0.)),u.x),
		mix(hash(cell+vec2(0.,1.)),hash(cell+1.),u.x),u.y);
}

vec2 turn(vec2 p,float a){
	return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*p;
}

void vertex(){
	vec2 uv=UV-.5;
	vec2 disk=(VERTEX-uv)/240.;
	float r=length(disk);
	vec2 seeds=COLOR.rg;
	float layer=COLOR.b;
	bool stain=layer<.25;
	bool dust=layer>.75;
	bool ash=mode==2;
	bool kill=mode==1;
	float spin=seeds.x-.5;
	float roll=seeds.y;
	float delay=ash?.125+.16*roll:(kill?.054+.044*roll:.016+.028*roll);
	float t=max(0.,clock-delay);
	float life=ash?.40:(kill?.46+.29*seeds.x:.23+.09*seeds.x);
	float u=t/life;
	float open=1.-exp(-t*(ash?5.5:(kill?7.8:13.)));
	float fade=smoothstep(0.,.048,t)*(1.-smoothstep(stain?.12:.39,1.,u));
	// The body first moves with the cut. Then the cloud opens in all
	// directions while the outer grains slow, tumble and settle.
	vec2 d=turn(disk,phase+.32*open*(1.-r)+spin*.31*u);
	float fan=dust?1.11:(stain?.77:.95);
	vec2 spread=d*vec2(1.,.86)*fan;
	vec2 centre=vec2(.66,-.53+.25*push.y);
	if(!kill){
		centre=vec2(.97,-.31+.62*push.y);
		spread*=vec2(.96,.70);
	}
	if(ash){
		spread*=vec2(.93,.57);
		centre=vec2(.08,-.49);
	}
	vec2 p=(spread+centre)*open*radius;
	if(kill){
		// Taper the near side and fan out the far side. The quadratic
		// offset mostly affects the rim, keeping the core round and even.
		vec2 taper=vec2(d.y*d.y-d.x*d.x,2.*d.x*d.y);
		taper=turn(taper,-.39+.21*push.y);
		p+=.17*radius*open*fan*taper*vec2(1.,.86);
		float kick=1.-exp(-12.*t);
		p.x+=radius*kick*(.46+.16*spread.x);
	}
	if(ash)p.x+=d.x*72.*(1.-open);
	p.x*=push.x;
	p.y+=(ash?-56.:179.)*t*t;
	p+=vec2(sin(t*11.+roll*18.),cos(t*9.+spin*16.))*open*t*23.;
	float size=stain?mix(25.,56.,roll):(dust?mix(1.2,3.75,roll):mix(4.1,12.9,roll));
	size*=ash?.72:(kill?1.:.62);
	size*=smoothstep(0.,.060,t)*mix(1.,.28,smoothstep(.24,1.,u));
	float angle=atan(d.y,d.x*push.x)+spin*(.63+u*3.6)+.32*open;
	float width=stain?.74:(dust?.69:mix(.26,.60,fract(roll*15.3)));
	vec2 chip=turn(uv*2.*size*vec2(1.,width),angle);
	fade*=smoothstep(-3.,15.,floor_offset-p.y);
	VERTEX=p+chip;
	height=floor_offset-VERTEX.y;
	grain_seed=seeds;
	fleck=vec4(layer,fade,u,r);
}

void fragment(){
	vec2 local=UV*2.-1.;
	float u=fleck.z;
	float mix_seed=fract(grain_seed.y*8.4+grain_seed.x);
	vec3 root=vec3(.205,.014,.086);
	vec3 red=vec3(.77,.018,.138);
	vec3 pigment=mix(root,red,smoothstep(.04,.90,mix_seed));
	float alpha;
	if(fleck.x<.25){
		// Diffuse pools break apart in layers of dry granulation.
		vec2 p=local*2.7+grain_seed*37.;
		float flow=wash(p+u);
		float grain=wash(p*3.4+flow*1.67);
		float tooth=hash(floor(p*14.));
		float ink=.51*flow+.34*grain+.15*tooth;
		float density=ink-.42*dot(local,local)-u*.43;
		alpha=smoothstep(.19,.46,density)*.67;
		pigment=mix(root,red,mix_seed*.92+.1*ink);
	}else{
		// Short asymmetrical curved flecks. No trail connects two points.
		local.y+=.29*(local.x*local.x-.44)*sin(grain_seed.x*28.);
		local.y*=1.+local.x*.31;
		float d=length(local);
		if(fleck.x<.75){
			// The curled lip separates into tiny drops as the cloud opens.
			float fibre=wash(local*vec2(3.5,2.)+grain_seed*51.);
			float fray=wash(local*7.+grain_seed*21.4);
			d+=(fibre-.5)*.42+(fray-.5)*.31;
			d+=smoothstep(.20,.79,u)*smoothstep(.38,.76,fray)*.52;
			pigment*=.85+.25*fibre;
		}
		float aa=clamp(fwidth(d)*.60,.06,.48);
		alpha=(1.-smoothstep(.71-aa,.72+aa,d))*(1.-.19*smoothstep(.24,.93,fleck.w));
		pigment+=vec3(.18,.04,.03)*smoothstep(.22,.8,local.y)*grain_seed.y;
	}
	if(mode==2)pigment=mix(vec3(.075,.045,.096),pigment,.48);
	COLOR=vec4(pigment,alpha*fleck.y*smoothstep(0.,5.,height));
}
