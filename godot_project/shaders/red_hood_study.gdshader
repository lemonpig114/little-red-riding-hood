shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
#include "red_hood_idle.gdshaderinc"
uniform bool posed = false;
uniform sampler2D painting : source_color, filter_linear_mipmap, repeat_disable;
uniform float phase = 0.0;
// V1, face and curls use 0. V2 separates red cloth, skirt, leather and bodice.
uniform int fabric = 0;
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
	if (posed) {
		VERTEX = idle_posture(VERTEX, phase);
		if (fabric == 4 || fabric == 6) {
			float wrist = smoothstep(.45,.58,local_point.y)*(1.-smoothstep(.62,.88,local_point.y));
			VERTEX.z += wrist*.006*sin(phase-.75+local_point.x*4.);
			VERTEX.x -= wrist*local_point.x*.015*cos(phase);
		}
	}
	float upper = smoothstep(0.42, 0.95, VERTEX.y);
	float cloth = smoothstep(0.15, 0.395, -VERTEX.z) * smoothstep(0.27,0.46,VERTEX.y);
	float wave = sin(phase * 1.69 + VERTEX.z * 10.0 + VERTEX.x * 3.0);
	VERTEX.y += upper * sin(phase) * .004 + cloth * wave * .015;
	VERTEX.z += upper * cos(phase) * .003 + cloth * sin(phase * 1.69 + VERTEX.y * 6.0) * .013;
	if (fabric == 2) {
		float flare = 1.0 - smoothstep(.30,.78,local_point.y);
		VERTEX.z += flare * .006 * sin(phase * 1.69 + local_point.x * 12.0);
		VERTEX.x += flare * .004 * cos(phase * 1.69 + local_point.z * 13.0);
	}
	if (fabric == 5) {
		float loose = smoothstep(.09,.23,abs(local_point.x)) * smoothstep(.25,.93,COLOR.b);
		VERTEX.y += loose * .011 * sin(phase * 1.82 + local_point.z * 19.0 + local_point.y * 14.0);
		VERTEX.z += loose * .008 * sin(phase * 1.82 + local_point.x * 9.0);
	}
}

float hash(vec2 p) {
	vec3 t = fract(p.xyx * vec3(0.121,0.137,0.197));
	t += dot(t, t.zxy + 14.7);
	return fract((t.x + t.y) * t.z);
}
float noise2(vec2 p) {
	vec2 f = smoothstep(vec2(0.),vec2(1.),fract(p));
	vec2 i = floor(p);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void fragment() {
	// Integer UV tiles separate fabric, skin and the dark backing.
	float tile = floor(UV.x);
	vec2 st = vec2(fract(UV.x),UV.y);
	vec3 base = texture(painting,st).rgb;
	vec3 paint = OUTPUT_IS_SRGB ? base : pow(base,vec3(1./2.2));
	vec3 n = faceforward(NORMAL,-VIEW,NORMAL);
	vec2 p = local_point.xy + local_point.z*vec2(0.53,0.24);
	float wash = noise2(p*39.)*.46 + noise2(p*103.)*.34 + noise2(p*278.)*.20 - .5;
	float key = dot(n, normalize(vec3(-0.36,0.81,0.46))) + wash*.7;
	float tone = .79 + .12*smoothstep(-.06,.075,key) + .125*smoothstep(.45,.51,key)
		+ .08*smoothstep(.81,.88,key) + wash*.25;
	float edge = 1.-smoothstep(.035,.22,dot(n,VIEW));
	if (tile == 1.) {
		tone = .94 + .08*smoothstep(-.18,.12,key);
		edge *= .7;
		if (local_point.y > 0.99) {
			float cheek = smoothstep(.046,.053,abs(local_point.x));
			paint = mix(paint, vec3(.92,.79,.735),cheek);
			tone *= 1.0 - 0.11*cheek;
		}
	} else if (tile == 2.) {
		tone *= .64;
	}
	if (fabric == 5) {
		float w = COLOR.g;
		float t = COLOR.b;
		float curl = w + .036*sin(t*11. + w*4.);
		float depth = COLOR.r*1.15;
		float brush = noise2(vec2(curl*33.,t*4.))-.5;
		float gloss = 1.-smoothstep(.015,.12,abs(t-.55+.12*w+.04*brush));
		float streak = 1.-smoothstep(.009,.031,abs(curl-.32));
		paint = mix(vec3(.43,.33,.30),vec3(.955,.902,.845),smoothstep(.52,1.09,depth));
		paint += .076*brush + .085*wash + gloss*(.051+brush*.06) + streak*.056;
		tone = .75 + .115*smoothstep(-.2,.06,key)+.096*smoothstep(.25,.45,key);
		tone -= .21*smoothstep(.37,.5,abs(w-.5));
		tone -= .085*smoothstep(.125,.225,abs(local_point.x))*(1.-smoothstep(.57,.86,t));
		edge *= .72;
	} else if (fabric == 6) {
		float shade = smoothstep(.54,1.018,COLOR.r*1.15);
		paint = mix(vec3(.6,.394,.333),vec3(.987,.89,.842),shade);
		paint.g -= .036*smoothstep(.62,.9,COLOR.b);
		tone = .855+.135*smoothstep(-.37,.36,key);
		edge *= 1.19;
	} else if (fabric != 0) {
		// Fold shadows are authored on the pattern, so they move with the cloth.
		float dye = COLOR.r * 1.15;
		vec2 grain = p * mat2(vec2(1.1,.53),vec2(-.64,1.0));
		float daub = noise2(grain*82.0+noise2(p*29.)*.87);
		float scuff = smoothstep(.69,.81,daub) * smoothstep(.48,.75,noise2(p*51.));
		float fleck = smoothstep(.73,.87,noise2(p*339.)) * smoothstep(.53,.81,daub);
		float broken = (floor(daub*5.)*.2-.4);
		if (fabric == 1) {
			paint = mix(paint,vec3(.465,.20,.192),tile == 2. ? .06 : .29);
			paint *= vec3(1.05,1.02,.99);
			paint += vec3(.069,.044,.026)*(scuff+fleck*1.6);
			tone += .17*broken + .065;
		} else if (fabric == 2) {
			paint = mix(paint,vec3(.28,.233,.207),.105);
			paint += vec3(.059,.05,.043)*(scuff+fleck);
			tone += .091*broken + .053;
		} else if (fabric == 3) {
			paint = mix(paint,vec3(.28,.241,.218),.29);
			paint += .072*smoothstep(.87,.96,key);
			tone += .05;
		} else if (tile == 1.) {
			paint *= vec3(.98,.88,.83);
			tone *= .89+.15*smoothstep(-.3,.57,key);
		}
		tone *= clamp(dye,.22,1.15);
		edge *= .85;
	}
	paint *= tone;
	paint = mix(paint,vec3(.13,.074,.066),edge*.75);
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(max(paint,vec3(0.0)),vec3(2.2));
}
