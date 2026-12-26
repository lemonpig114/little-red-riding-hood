shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "canopy.gdshaderinc"

uniform sampler2D bark_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 pigment : source_color;
uniform vec3 world_origin = vec3(7.23, 0.0, 0.0);
uniform bool plank = false;
uniform bool upright = false;
uniform bool worn = false;
uniform bool iron = false;
uniform bool brass = false;
uniform bool tail = false;
uniform bool ribbon_hem = false;
uniform bool moss = false;

varying vec3 v_local;
varying vec3 v_wn;
varying vec3 v_valley_wp;
varying float v_ao;

float hash(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.125, 0.124, 0.077));
	h += dot(h, h.yzx + 33.3);
	return fract((h.x + h.y) * h.z);
}

float grain(vec2 p) {
	vec2 v = floor(p);
	vec2 u = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(v), hash(v + vec2(1.0, 0.0)), u.x),
			mix(hash(v + vec2(0.0, 1.0)), hash(v + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	v_local = VERTEX;
	v_ao = clamp(COLOR.r, 0.24, 1.0);
	if (tail || ribbon_hem) {
		// Sway ONLY the hanging front swallowtail pennants, keeping the post-wrap sash & bow knot anchored!
		float t = smoothstep(0.035, 0.30, 0.82 - VERTEX.y) * smoothstep(-0.225, -0.17, VERTEX.z);
		VERTEX.x -= t * (0.048 + 0.032 * sin(GROVE_TIME * 2.3 + VERTEX.y * 11.0) + 0.015 * sin(GROVE_TIME * 4.4));
		VERTEX.y += t * t * 0.018 * sin(GROVE_TIME * 2.3 + 0.35);
		VERTEX.z += t * 0.036 * cos(GROVE_TIME * 3.5 + VERTEX.y * 7.0);
	}
	v_valley_wp = world_origin + (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 paint = pigment.rgb;
	vec2 p = vec2(v_local.x + 0.24 * v_local.z, v_local.y + 0.12 * v_local.z);
	vec3 bark_s = texture(bark_tex, UV * vec2(0.65, 1.15)).rgb;
	vec3 gr_s = texture(grain_tex, UV * 1.4).rgb;

	if (plank || upright || worn) {
		vec2 q = upright ? vec2(v_local.y, v_local.x + v_local.z) : vec2(v_local.x, v_local.y + v_local.z);
		q.y += 0.008 * sin(q.x * 9.0 + q.y * 13.0) + 0.004 * sin(q.x * 29.0 - q.y * 37.0);
		float rings = grain(q * vec2(6.5, 240.0)) * 0.45 + grain(q * vec2(4.8, 96.0)) * 0.55;
		float bark_val = dot(bark_s, vec3(0.29, 0.58, 0.13));
		paint *= mix(0.62, 1.26, rings * 0.65 + bark_val * 0.35);
		// Damp earthy mossy staining near the feet of the legs
		float damp = (1.0 - smoothstep(0.0, 0.16, v_local.y)) * (0.55 + 0.45 * gr_s.g);
		paint = mix(paint, vec3(0.065, 0.082, 0.038), 0.52 * damp);
	} else if (iron) {
		// Hand-forged matte wrought iron with subtle hammered patina
		float hammer = grain(p * 42.0) * 0.6 + gr_s.r * 0.4;
		paint *= mix(0.76, 1.22, hammer);
	} else if (brass) {
		// Tarnished antique brass hardware (no fake emission!)
		float patina = grain(p * 34.0);
		paint *= mix(0.78, 1.18, patina);
	} else if (tail || ribbon_hem) {
		// Fine woven linen/silk sash texture
		float weave = 0.5 + 0.5 * sin(v_local.x * 260.0) * sin(v_local.y * 260.0);
		paint *= mix(0.88, 1.08, weave * 0.5 + gr_s.g * 0.5);
	} else if (moss) {
		// Velvety forest moss & creeping ivy
		float tuft = smoothstep(0.18, 0.80, gr_s.g * 0.65 + grain(p * 28.0) * 0.35);
		paint *= mix(0.62, 1.24, tuft);
	}

	float macro = smoothstep(0.20, 0.74, grain(p * 3.0) * 0.55 + grain(p * 6.5) * 0.45);
	paint *= mix(0.78, 1.18, macro) * mix(0.92, 1.08, grain(p * 195.0));

	ALBEDO = max(paint, vec3(0.006));
	ROUGHNESS = brass ? 0.38 : (iron ? 0.54 : 0.90);
}

void light() {
	vec3 n = normalize(NORMAL);
	float ao = v_ao;

	// Exact same Whiteflower Valley canopy & time-of-day curve as riverwood.gdshader!
	vec3 sun = morning(v_valley_wp, TIME);
	float gaps = sun.y;
	float hemi = 0.50 + 0.50 * smoothstep(-0.60, 0.95, n.y);
	float ndl = max(0.0, (dot(n, LIGHT) + 0.16) / 1.16);
	float lit = ndl * (0.18 + 0.82 * ATTENUATION);

	// Morning -> Midday daylight
	vec3 day_ambient = vec3(0.25, 0.31, 0.38) * hemi * ao;
	vec3 day_key = vec3(1.28, 1.10, 0.74) * lit * (0.34 + 0.66 * gaps) * (0.78 + 0.45 * sun.x) * (0.42 + 0.58 * ao);
	vec3 result = ALBEDO * (day_ambient + day_key);

	// Subtle forged metal & antique brass specular sheen (daylight)
	if (iron || brass || worn) {
		vec3 h = normalize(LIGHT + VIEW);
		float exp_p = brass ? 28.0 : (iron ? 18.0 : 12.0);
		float s_str = brass ? 0.55 : (iron ? 0.24 : 0.10);
		float spec = pow(max(dot(n, h), 0.0), exp_p) * ATTENUATION * ao;
		result += mix(vec3(0.85, 0.82, 0.78), ALBEDO * 1.6, brass ? 0.7 : 0.3) * spec * s_str;
	}

	// Sunset/Dusk (0.25 -> 0.50) & Twilight/Night (0.50 -> 0.75)
	if (day_loss > 0.25) {
		float dusk_t = smoothstep(0.25, 0.50, day_loss);
		float twilight = smoothstep(0.49, 0.75, day_loss);
		float west = 1.0 - twilight;
		float opening = 0.35 + 0.65 * sun.x;
		float direct = max(0.0, dot(n, LIGHT)) * (0.16 + 0.84 * ATTENUATION) * opening * (0.32 + 0.68 * gaps);

		vec3 skylight = mix(vec3(0.072, 0.086, 0.142), vec3(0.028, 0.051, 0.102), twilight);
		vec3 sunset_beam = vec3(1.94, 0.61, 0.14) * direct * west;

		// Soft cool moonlight key + grazing edge rim for sculptural 3D readability at night
		vec3 moon_dir = LIGHT;
		float moon_lit = max(0.0, (dot(n, moon_dir) + 0.22) / 1.22) * (0.34 + 0.66 * ATTENUATION);
		vec3 moon_key = vec3(.34,.39,.46) * moon_lit * twilight * (.55+.45*gaps);

		float rim = pow(1.0 - max(dot(n, VIEW), 0.0), 2.8) * smoothstep(-0.30, 0.85, n.y);
		vec3 moon_rim = vec3(0.040, 0.068, 0.118) * rim * twilight * ao;

		vec3 late = ALBEDO * (skylight * hemi * ao + (sunset_beam + moon_key) * (0.40 + 0.60 * ao))
			+ moon_rim * (iron ? vec3(1.05) : (vec3(0.32) + 0.68 * ALBEDO));

		// Subtle moonlit metallic gleam on iron scrolls & antique brass studs
		if (iron || brass) {
			vec3 hm = normalize(moon_dir + VIEW);
			float m_spec = pow(max(dot(n, hm), 0.0), brass ? 28.0 : 18.0) * (0.35 + 0.65 * ATTENUATION) * ao;
			late += vec3(0.11, 0.16, 0.26) * m_spec * twilight * (brass ? 0.90 : 0.60);
		}
		// Keep a subtle moody wine-garnet tone on the landmark ribbon at night (matches Red's cloak, never glows!)
		if (tail) {
			float red_ch = max(0.0, ALBEDO.r - max(ALBEDO.g, ALBEDO.b));
			late += vec3(0.054, 0.008, 0.011) * red_ch * twilight * hemi * ao;
		}
		result = mix(result, late, dusk_t);
	}

	// Smoothly darken into death nightfall (0.75 -> 1.0)
	result *= 1.0 - 0.88 * smoothstep(0.75, 1.0, day_loss);
	DIFFUSE_LIGHT += result / max(ALBEDO, vec3(0.006));
}
