shader_type canvas_item;
uniform vec3 sky_fill=vec3(1.);
uniform float seconds;
uniform vec2 feet;
uniform vec2 root_line;
uniform float bend;
uniform vec4 gust0 = vec4(-9999.0, 0.0, 0.0, 9.0);
uniform vec4 gust1 = vec4(-9999.0, 0.0, 0.0, 9.0);
uniform vec4 gust2 = vec4(-9999.0, 0.0, 0.0, 9.0);
uniform vec4 gust3 = vec4(-9999.0, 0.0, 0.0, 9.0);
varying vec2 world;
varying vec4 tint;

float meadow_gust(vec4 g, vec2 p) {
	if (g.w < 0.0 || g.w > 1.35 || abs(g.z) < 0.01) return 0.0;
	vec2 dp = p - g.xy;
	float dist = length(dp);
	float reach = 360.0 + abs(g.z) * 110.0;
	float prox = 1.0 - smoothstep(45.0, reach, dist);
	if (prox <= 0.001) return 0.0;
	float local_t = g.w - dist * 0.00038;
	if (local_t <= 0.0) return 0.0;
	float env = smoothstep(0.0, 0.05, local_t) * exp(-local_t * 3.1);
	float osc = 0.65 + 0.45 * cos(local_t * 14.0 - dist * 0.015);
	float radial = step(2.0, abs(g.z));
	float mag = (radial > 0.5 ? (abs(g.z) - 2.0) : abs(g.z)) * 22.0;
	float dir_x = radial > 0.5 ? (abs(dp.x) < 6.0 ? 1.0 : sign(dp.x)) : sign(g.z);
	return dir_x * mag * env * osc * prox;
}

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
	float airwave=meadow_gust(gust0,world)+meadow_gust(gust1,world)+meadow_gust(gust2,world)+meadow_gust(gust3,world);
	vec2 shift=vec2(0.);
	if(root_line.x<0.){
		float sway=sin(seconds*1.63-x*.006+world.y*.008);
		shift=vec2(3.8*sway+1.45*wave+1.15*flick+airwave*.55,1.55*wave+.7*flick);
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
		shift.x=(3.+4.*wave+1.8*flick+brush+airwave)*blade+(9.*pendulum+1.6*flick+airwave*.65)*vine;
		shift.y=1.1*vine*wave+abs(airwave)*.18*blade;
	}
	shift.x*=dx;
	COLOR=texture(TEXTURE,UV-shift*TEXTURE_PIXEL_SIZE)*tint;
	COLOR.rgb*=sky_fill;
}
