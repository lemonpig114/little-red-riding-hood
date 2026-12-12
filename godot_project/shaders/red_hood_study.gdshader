shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D painting : source_color, filter_linear_mipmap, repeat_disable;
uniform float phase = 0.0;
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
	float upper = smoothstep(0.42, 0.95, VERTEX.y);
	float cloth = smoothstep(0.15, 0.395, -VERTEX.z) * smoothstep(0.27,0.46,VERTEX.y);
	float wave = sin(phase * 1.69 + VERTEX.z * 10.0 + VERTEX.x * 3.0);
	VERTEX.y += upper * sin(phase) * .004 + cloth * wave * .015;
	VERTEX.z += upper * cos(phase) * .003 + cloth * sin(phase * 1.69 + VERTEX.y * 6.0) * .013;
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
	paint *= tone;
	paint = mix(paint,vec3(.13,.074,.066),edge*.75);
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(max(paint,vec3(0.0)),vec3(2.2));
}
