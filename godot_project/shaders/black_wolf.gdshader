shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform float recoil = 0.0;
uniform float compression = 0.0;
uniform float flash = 0.0;
uniform float ember = 0.0;
uniform vec2 impact = vec2(0.0, 2.0);
varying vec3 rest;

void vertex() {
	rest = VERTEX;
	// Bend from the ankles. The feet stay planted through the impact.
	float bend = smoothstep(0.10, 2.6, rest.y);
	float front = 1.0 - smoothstep(-2.0, 1.0, rest.x);
	VERTEX.x += recoil * bend * (0.68 + 0.50 * front);
	VERTEX.y += bend * compression * (0.24 * front - 0.11);
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.11369, 0.13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
}

float wash(vec2 p) {
	vec2 i = floor(p);
	vec2 u = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1,0)), u.x),
	           mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), u.x), u.y);
}

// Warm black, charcoal, ash, pitch, ink, ivory, horn, madder, soil, iris, glint.
const vec3 pigments[11] = {
	vec3(0.30,0.27,0.26), vec3(0.23,0.21,0.215), vec3(0.41,0.36,0.33),
	vec3(0.165,0.14,0.15), vec3(0.092,0.065,0.069), vec3(0.86,0.72,0.60),
	vec3(0.49,0.38,0.29), vec3(0.37,0.15,0.145), vec3(0.34,0.21,0.16),
	vec3(0.94,0.115,0.058), vec3(1.0,0.86,0.67)
};

void fragment() {
	int slot = clamp(int(floor(UV.x * 11.0)), 0, 10);
	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec2 p = rest.xy + rest.z * vec2(0.43, 0.16);
	float stain = wash(p * 4.3) * 0.59 + wash(p * 12.3) * 0.28 + wash(p * 51.0) * 0.13;
	float light = dot(n, normalize(vec3(-0.43, 0.88, 0.20))) + (stain - 0.5) * 1.58;
	float tone = 0.41 + 0.29 * smoothstep(-0.10, 0.07, light)
		+ 0.35 * smoothstep(0.54, 0.66, light) + 0.26 * smoothstep(0.94, 1.08, light);
	vec3 paint = pigments[slot] * tone;
	float edge = 1.0 - smoothstep(0.04, 0.26, dot(NORMAL, VIEW));
	paint *= mix(vec3(1.0), vec3(0.97,0.74,0.61), smoothstep(0.48,0.84,stain - rest.y*0.065));
	paint *= 1.0 - 0.45 * edge;
	// Cold backlight separates the fur from the dark training stage.
	float moon = smoothstep(0.48,0.97,n.y + 0.24*n.x - 0.33*n.z + stain*0.24);
	paint += vec3(0.17,0.21,0.26) * moon;
	paint += vec3(0.07,0.095,0.12) * smoothstep(1.0,3.4,rest.y) * (0.4 + stain);
	if (slot >= 9) {
		paint = pigments[slot];
	}
	float focus = 1.0 - smoothstep(0.08, 2.35, distance(rest.xy, impact));
	paint = mix(paint, vec3(0.77,0.09,0.075), ember * (0.12 + focus * 0.59));
	paint = mix(paint, vec3(1.0,0.94,0.86), flash * (0.54 + focus * 0.46));
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(max(paint, vec3(0.0)),vec3(2.2));
}
