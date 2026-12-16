shader_type canvas_item;
uniform float seconds;
uniform vec2 feet;
uniform vec2 root_line;
uniform float bend;
varying vec2 world;
varying vec4 tint;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;
	tint=COLOR;
}
void fragment(){
	vec2 p=UV/TEXTURE_PIXEL_SIZE;
	float dx=sign(dFdx(UV.x));
	float x=world.x;
	float wave=sin(seconds*2.4-x*.009);
	float flick=sin(seconds*4.1-x*.037+world.y*.019);
	vec2 shift=vec2(0.);
	if(root_line.x<0.){
		float sway=sin(seconds*1.63-x*.006+world.y*.008);
		shift=vec2(3.8*sway+1.45*wave+1.15*flick,1.55*wave+.7*flick);
		if(root_line.x< -1.5){
			shift*=.72;
			float u=p.x+980.;
			shift.y+=bend*smoothstep(1320.,1590.,u)*(1.+.38*smoothstep(2070.,2260.,u));
		}
	}else{
		float depth=p.y-root_line.x-root_line.y*p.x;
		vec2 d=world-feet;
		float brush=clamp(d.x*.32,-14.,14.)*(1.-smoothstep(40.,112.,abs(d.x)))*(1.-smoothstep(80.,190.,abs(d.y)));
		float blade=smoothstep(3.,92.,-depth);
		float vine=smoothstep(19.,235.,depth);
		float pendulum=sin(1.94*seconds-x*.013-depth*.005);
		shift.x=(3.+4.*wave+1.8*flick+brush)*blade+(9.*pendulum+1.6*flick)*vine;
		shift.y=1.1*vine*wave;
	}
	shift.x*=dx;
	COLOR=texture(TEXTURE,UV-shift*TEXTURE_PIXEL_SIZE)*tint;
}
