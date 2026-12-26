shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "canopy.gdshaderinc"

uniform sampler2D bark_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 world_origin = vec3(15.60, 0.0, 0.0);
uniform float unit_to_metre = 0.01;
uniform bool is_hoist = false;

varying vec3 v_valley_wp;
varying vec3 v_local;
varying vec3 v_wn;
varying float v_ao;
varying float v_mat;

void vertex() {
	v_local = VERTEX;
	v_ao = clamp(COLOR.a, 0.18, 1.0);
	v_mat = UV2.x;
	float flex = UV2.y;
	vec3 wp_m = world_origin + (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz * unit_to_metre;
	if (flex > 0.005) {
		float gust = sin(wp_m.x * 1.15 + wp_m.z * 0.55 - GROVE_TIME * 1.68)
			+ 0.36 * sin(wp_m.y * 3.1 - GROVE_TIME * 4.15 + wp_m.x * 0.7);
		float amp = is_hoist ? 2.4 : 4.2;
		VERTEX.x += gust * amp * flex;
		VERTEX.y += gust * amp * 0.28 * flex;
		VERTEX.z += cos(GROVE_TIME * 2.1 + wp_m.x * 1.4) * amp * 0.38 * flex;
	}
	v_valley_wp = world_origin + (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz * unit_to_metre;
	v_wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 albedo = COLOR.rgb;
	vec3 bark_s = texture(bark_tex, UV * vec2(1.4, 0.9)).rgb;
	vec3 grain_s = texture(grain_tex, v_valley_wp.xy * 0.42 + v_valley_wp.z * vec2(0.18, -0.22)).rgb;

	if (v_mat < 0.20) {
		// Gnarled briar bark, curved thorns, or weathered timber hoist posts
		float bark_val = dot(bark_s, vec3(0.29, 0.58, 0.13));
		float fissure = clamp(0.46 + 1.08 * bark_val, 0.34, 1.24);
		albedo *= fissure;
		// Subtle cool mossy dampness close to ground
		float damp = (1.0 - smoothstep(-0.08, 0.36, v_valley_wp.y - world_origin.y)) * smoothstep(0.32, 0.64, grain_s.g);
		albedo = mix(albedo, vec3(0.055, 0.075, 0.036), damp * 0.46);
	} else if (v_mat < 0.50) {
		if (is_hoist) {
			// Braided weathered hemp rope fibers
			float fiber = 0.68 + 0.64 * texture(grain_tex, UV * vec2(2.2, 1.8)).r;
			albedo *= clamp(fiber, 0.55, 1.22);
		} else {
			// Splintered diagonal sword-cut heartwood with concentric growth rings
			float r = length(UV - vec2(0.5)) * 2.0;
			float rings = 0.5 + 0.5 * sin(r * 24.0 + grain_s.r * 3.8);
			float splinters = grain_s.g;
			float damp_edge = smoothstep(0.58, 0.96, r);
			albedo *= mix(0.76, 1.06, rings * 0.62 + splinters * 0.38);
			albedo = mix(albedo, albedo * vec3(0.62, 0.54, 0.46), damp_edge * 0.55);
		}
	} else if (v_mat < 0.75) {
		// Velvety woodland moss cushion
		float tuft = smoothstep(0.20, 0.78, grain_s.g * 0.65 + grain_s.r * 0.35);
		albedo *= mix(0.64, 1.26, tuft);
	} else if (v_mat < 0.93) {
		// Sculpted serrated dog-rose leaflet with subtle midrib & vein texture
		float mid_d = abs(UV.x - 0.5) * 2.0;
		float midrib = 1.0 - smoothstep(0.0, 0.14, mid_d);
		float veins = 0.5 + 0.5 * sin((UV.y * 14.0 - mid_d * 5.2) * 3.14159);
		albedo *= mix(0.84, 1.14, veins * 0.45 + grain_s.g * 0.55);
		albedo = mix(albedo, albedo * vec3(1.12, 1.16, 0.92), midrib * 0.24);
	} else {
		// Wild dog-rose hip: smooth waxy garnet skin with slight apex shading
		float blush = smoothstep(0.18, 0.72, UV.y);
		albedo *= mix(0.82, 1.12, blush) * mix(0.92, 1.08, grain_s.r);
	}

	ALBEDO = max(albedo, vec3(0.006));
	ROUGHNESS = (v_mat > 0.93) ? 0.38 : 0.90;
}

void light() {
	vec3 n = normalize(NORMAL);
	float ao = v_ao;
	bool is_leaf = (v_mat >= 0.75 && v_mat < 0.93);
	bool is_hip = (v_mat >= 0.93);

	// Exact same Whiteflower Valley canopy & time-of-day lighting curve as riverwood.gdshader!
	vec3 sun = morning(v_valley_wp, TIME);
	float gaps = sun.y;
	float hemi = 0.52 + 0.48 * smoothstep(-0.65, 0.95, n.y);
	float wrap = is_leaf ? 0.32 : 0.16;
	float ndl = max(0.0, (dot(n, LIGHT) + wrap) / (1.0 + wrap));
	float lit = ndl * (0.20 + 0.80 * ATTENUATION);
	if (is_leaf) {
		// Translucent sunlit rose leaflets glow softly when backlit
		lit += 0.34 * abs(dot(n, LIGHT)) * (0.30 + 0.70 * ATTENUATION);
	}

	// Morning -> Midday daylight
	vec3 day_ambient = vec3(0.24, 0.30, 0.36) * hemi * ao;
	vec3 day_key = vec3(1.26, 1.08, 0.72) * lit * (0.30 + 0.70 * gaps) * (0.78 + 0.48 * sun.x) * (0.45 + 0.55 * ao);
	vec3 result = ALBEDO * (day_ambient + day_key);
	if (is_hip) {
		vec3 h = normalize(LIGHT + VIEW);
		float spec = pow(max(dot(n, h), 0.0), 26.0) * ATTENUATION;
		result += vec3(0.42, 0.28, 0.22) * spec * ao;
	}

	// Sunset/Dusk (day_loss 0.25 -> 0.50) & Twilight/Night (0.50 -> 0.75) & Death (0.75 -> 1.0)
	if (day_loss > 0.25) {
		float dusk_t = smoothstep(0.25, 0.50, day_loss);
		float twilight = smoothstep(0.49, 0.75, day_loss);
		float west = 1.0 - twilight;
		float opening = 0.32 + 0.68 * sun.x;
		float direct = max(0.0, dot(n, LIGHT)) * (0.18 + 0.82 * ATTENUATION) * opening * (0.28 + 0.72 * gaps);
		if (is_leaf) {
			direct += 0.30 * abs(dot(n, LIGHT)) * (0.25 + 0.75 * ATTENUATION) * gaps;
		}
		// Cool nocturnal skylight matching riverwood.gdshader + crisp moonlit key & rim for hero-plane readability
		vec3 skylight = mix(vec3(0.072, 0.086, 0.142), vec3(0.032, 0.058, 0.112), twilight);
		vec3 sunset_beam = vec3(1.92, 0.60, 0.14) * direct * west;
		// Cool silver-blue moonlight key so sculpted 3D bark, sword-cuts, leaves & ropes hold crisp form at night
		vec3 moon_dir = LIGHT;
		float moon_lit = max(0.0, (dot(n, moon_dir) + 0.25) / 1.25) * (0.38 + 0.62 * ATTENUATION);
		vec3 moon_key = vec3(.34,.39,.46) * moon_lit * twilight * (.55+.45*gaps);
		// Restrained cool edge rim separating curved 3D silhouettes from the dark forest backdrop
		float rim = pow(1.0 - max(dot(n, VIEW), 0.0), 2.8) * smoothstep(-0.35, 0.85, n.y);
		vec3 moon_rim = vec3(0.044, 0.074, 0.136) * rim * twilight * ao;

		vec3 late = ALBEDO * (skylight * hemi * ao + (sunset_beam + moon_key) * (0.44 + 0.56 * ao)) + moon_rim * (0.35 + 0.65 * ALBEDO);
		if (is_hip) {
			// Keep a restrained dark-garnet whisper on wild rosehips at night (echoing Red's cloak without glowing!)
			float hip_red = max(0.0, ALBEDO.r - max(ALBEDO.g, ALBEDO.b));
			late += vec3(0.058, 0.010, 0.013) * hip_red * twilight * hemi * ao;
			vec3 hm = normalize(moon_dir + VIEW);
			late += vec3(0.062, 0.080, 0.115) * pow(max(dot(n, hm), 0.0), 24.0) * twilight * ao;
		}
		result = mix(result, late, dusk_t);
	}

	// Smoothly sink into darkness during death nightfall (day_loss 0.75 -> 1.0)
	result *= 1.0 - 0.88 * smoothstep(0.75, 1.0, day_loss);
	DIFFUSE_LIGHT += result / max(ALBEDO, vec3(0.006));
}
