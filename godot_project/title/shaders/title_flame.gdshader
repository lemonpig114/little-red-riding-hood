shader_type canvas_item;
// Physical curved-spine watercolor candle flame + soft ambient halo + serene floating motes +
// lighter flint spark burst + violent wind-whipped blowout flutter + ember-lit smoke.
// - Root is strictly pinned to the wick tip (0, 0).
// - Idle dust motes float lazily and independently upward (ZERO coupling to jittery idle wind_force!).
// - Blowout engages blow_turbulence & blow_sweep so both the flame ribbon and motes whip fiercely rightward!
// - Smoke visibility is STRICTLY gated by residual flame/ember light so it never glows white in pitch black.

render_mode blend_add;

global uniform bool low_quality;
uniform sampler2D paper_tex : repeat_enable, filter_linear_mipmap;
uniform vec2 quad_size = vec2(560.0, 560.0);
uniform vec2 wick_uv = vec2(0.46, 0.62); // Wick root anchor inside this quad
uniform vec2 wick_stage_pos = vec2(1294.0, 602.0);

uniform float clock = 0.0;
uniform float wind_force = 0.0;
uniform vec2 mid_offset = vec2(0.0, 0.0);
uniform vec2 tip_offset = vec2(0.0, 0.0);
uniform float flame_height = 92.0;
uniform float flame_width = 16.5;
uniform float flame_detach = 0.0;
uniform float flame_strength = 1.0;

uniform vec2 light_pos = vec2(1294.0, 566.0);
uniform float light_intensity = 1.0;
uniform float light_radius_scale = 1.0;
uniform float ember_glow = 0.0;
uniform float smoke_amount = 0.0;
uniform float smoke_drift = 0.0;

uniform float spark_flash = 0.0;
uniform float spark_age = 0.0;
uniform float blow_turbulence = 0.0;
uniform float blow_sweep = 0.0;

// Quadratic Bezier point B(t) with P0=(0,0) nailed at wick root
vec2 bezier(vec2 p1, vec2 p2, float t) {
	float u = 1.0 - t;
	return 2.0 * u * t * p1 + t * t * p2;
}

vec2 bezier_deriv(vec2 p1, vec2 p2, float t) {
	return 2.0 * (1.0 - t) * p1 + 2.0 * t * (p2 - p1);
}

// Fast smooth closest-parameter search along quadratic spine
float closest_t_on_spine(vec2 p, vec2 p1, vec2 p2) {
	float best_t = 0.0;
	float best_d2 = 1e9;
	for (int i = 0; i <= 6; i++) {
		float ti = float(i) / 6.0;
		vec2 diff = p - bezier(p1, p2, ti);
		float d2 = dot(diff, diff);
		if (d2 < best_d2) {
			best_d2 = d2;
			best_t = ti;
		}
	}
	float t = best_t;
	for (int k = 0; k < 3; k++) {
		vec2 q = bezier(p1, p2, t) - p;
		vec2 dq = bezier_deriv(p1, p2, t);
		vec2 ddq = 2.0 * (p2 - 2.0 * p1);
		float num = dot(q, dq);
		float den = dot(dq, dq) + dot(q, ddq);
		if (abs(den) > 1e-4) {
			t = clamp(t - num / den, 0.0, 1.0);
		}
	}
	return t;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	// Local pixel coords relative to wick root (screen space: +x right, +y down, so flame rises toward -y)
	vec2 p = (UV - wick_uv) * quad_size;
	vec2 stage_px = wick_stage_pos + p;
	vec3 paper = texture(paper_tex, stage_px / 512.0).rgb;

	vec3 accum = vec3(0.0);

	// 1. Broad soft watercolor halo centered on live emitting light_pos (NO harsh lens flare!)
	if (light_intensity > 0.001) {
		vec2 lp = stage_px - light_pos;
		float rad = max(light_radius_scale, 0.22);
		float r_inner = length(lp / vec2(44.0 * rad, 54.0 * rad));
		float r_mid = length(lp / vec2(108.0 * rad, 120.0 * rad));
		float r_outer = length(lp / vec2(215.0 * rad, 195.0 * rad));

		float gran = 1.0 + (paper.g - 0.5) * 0.22;
		float halo_inner = exp(-r_inner * r_inner * 1.45) * 0.34;
		float halo_mid = exp(-r_mid * r_mid * 1.35) * 0.16;
		float halo_outer = exp(-r_outer * r_outer * 1.25) * 0.055;
		float edge_guard = 1.0 - smoothstep(0.36, 0.49, length(UV - vec2(0.5)));

		vec3 halo_col = (
			vec3(1.00, 0.78, 0.42) * halo_inner
			+ vec3(0.92, 0.52, 0.20) * halo_mid
			+ vec3(0.68, 0.34, 0.14) * halo_outer
		) * light_intensity * gran * edge_guard;
		accum += halo_col;
	}

	// 2. Curved-Spine Watercolor Flame Body (serene in idle, fiercely whipped during blowout!)
	if (flame_strength > 0.002 && flame_height > 2.0 && flame_width > 0.5) {
		vec2 p1 = vec2(mid_offset.x, -flame_height * 0.44 + mid_offset.y);
		vec2 p2 = vec2(tip_offset.x, -flame_height + tip_offset.y);

		float t = closest_t_on_spine(p, p1, p2);
		vec2 spine_pt = bezier(p1, p2, t);
		vec2 tang = normalize(bezier_deriv(p1, p2, t) + vec2(0.0, -0.001));
		vec2 nrm = vec2(-tang.y, tang.x);

		// During blow-out: aerodynamic wind-whipped ripple along the flame tongue (ZERO at t=0, natural 1-curl wave!)
		float whip_mask = smoothstep(0.14, 0.94, t) * blow_turbulence;
		float ribbon_disp = (
			sin(t * 5.6 - clock * 25.0) * 3.4
			+ sin(t * 10.4 - clock * 39.0 + 1.2) * 1.4
		) * whip_mask;
		vec2 whipped_spine = spine_pt + nrm * ribbon_disp;
		float d_perp = length(p - whipped_spine);

		// Organic width flutter (very quiet in idle, lively ragged whipping when blown!)
		float wave_w = sin(t * 5.2 - clock * (6.0 + blow_turbulence * 21.0)) * (0.045 + blow_turbulence * 0.22) * smoothstep(0.20, 0.95, t);
		float teardrop = sin(pow(clamp(t, 0.001, 0.999), 0.66) * PI);
		float tip_taper = mix(1.08, 0.36, pow(t, 1.35));
		float half_w = max(flame_width * teardrop * tip_taper * (1.0 + wave_w), 0.4);

		// Pinch-off & detachment during final blowout break (1.16 -> 1.38s)
		float detach_mask = 1.0;
		if (flame_detach > 0.001) {
			float pinch_cut = flame_detach * 0.62;
			detach_mask = smoothstep(pinch_cut - 0.10, pinch_cut + 0.16, t);
			half_w *= mix(1.0, 0.46, flame_detach * (1.0 - t * 0.4));
		}

		float edge_soft = mix(2.2, 5.5 + blow_turbulence * 3.0, t) + (paper.r - 0.5) * 1.8;
		float outer_shape = (1.0 - smoothstep(half_w - edge_soft * 0.45, half_w + edge_soft, d_perp)) * detach_mask;
		float end_fade = smoothstep(-0.02, 0.05, t) * (1.0 - smoothstep(0.92, 1.02, t));
		outer_shape *= end_fade;

		// Inner incandescent warm-white core
		float core_t = clamp((t - 0.08) / 0.62, 0.0, 1.0);
		float core_profile = sin(pow(clamp(core_t, 0.001, 0.999), 0.72) * PI);
		float core_w = max(half_w * 0.46 * core_profile, 0.25);
		float core_shape = (1.0 - smoothstep(core_w * 0.4, core_w + 2.8, d_perp))
			* smoothstep(0.06, 0.18, t)
			* (1.0 - smoothstep(0.56, 0.74, t))
			* detach_mask
			* (1.0 - flame_detach * 0.75);

		// Subtle warm-violet/blue oxygen cup right at the wick base
		float base_cup = (1.0 - smoothstep(half_w * 0.35, half_w * 0.95 + 2.0, d_perp))
			* smoothstep(0.0, 0.04, t)
			* (1.0 - smoothstep(0.11, 0.21, t))
			* detach_mask;

		// Soft translucent heat plume just above the flame tip
		float plume_t = clamp((t - 0.55) / 0.45, 0.0, 1.0);
		vec2 tip_dir = normalize(p2 - p1 + vec2(0.0, -1.0));
		vec2 plume_p = p - (p2 + tip_dir * (22.0 + blow_turbulence * 12.0));
		float plume = exp(-dot(plume_p / vec2(18.0 + blow_turbulence * 12.0, 32.0), plume_p / vec2(18.0 + blow_turbulence * 12.0, 32.0)) * 1.4)
			* (0.14 + 0.06 * paper.g) * (1.0 - flame_detach * 0.8);

		// Torn wind-lick tongue ripping forward off the tip during strong gusts!
		float wind_lick = 0.0;
		if (blow_turbulence > 0.25) {
			float lick_pulse = 0.5 + 0.5 * sin(clock * 38.0 + 0.7);
			vec2 lick_c = p2 + tip_dir * (14.0 + lick_pulse * 18.0) + nrm * sin(clock * 29.0) * 6.5;
			vec2 ld = p - lick_c;
			float along = dot(ld, tip_dir) / (15.0 + lick_pulse * 10.0);
			float across = dot(ld, nrm) / 5.5;
			wind_lick = exp(-(along * along + across * across) * 1.8) * smoothstep(0.25, 0.75, blow_turbulence) * (0.28 + 0.22 * lick_pulse) * (1.0 - flame_detach * 0.5);
		}

		vec3 outer_col = mix(vec3(0.92, 0.44, 0.12), vec3(1.00, 0.76, 0.34), smoothstep(0.95, 0.18, t));
		vec3 mid_col = vec3(1.00, 0.90, 0.64);
		vec3 core_col = vec3(1.00, 0.98, 0.90);
		vec3 cup_col = vec3(0.32, 0.42, 0.82);

		float mid_env = (1.0 - smoothstep(half_w * 0.45, half_w * 0.90 + 1.5, d_perp)) * detach_mask * end_fade;
		vec3 flame_rgb = outer_col * outer_shape * 0.88
			+ mid_col * mid_env * 0.46
			+ core_col * core_shape * 0.85
			+ cup_col * base_cup * 0.22
			+ vec3(0.88, 0.48, 0.20) * plume * (1.0 - smoothstep(0.0, 1.0, plume_t) * 0.2)
			+ vec3(1.00, 0.62, 0.22) * wind_lick;

		accum += flame_rgb * flame_strength;
	}

	// 3. Serene warm painterly dust motes in idle (ZERO jitter!) -> swept & swirled violently on blowout!
	if (light_intensity > 0.05) {
		int mote_count = low_quality ? 4 : 9;
		for (int i = 0; i < mote_count; i++) {
			float fi = float(i);
			float seed = hash21(vec2(fi * 3.17, 17.4));
			float seed2 = hash21(vec2(fi * 7.83, 3.19));
			// Slow, tranquil upward thermal drift in idle (~2.3x calmer than before)
			float cycle = fract(clock * (0.042 + seed * 0.028) + seed * 7.13);
			float base_x = (seed2 - 0.5) * 140.0;
			// Smooth, independent lazy drift (NEVER driven by jittery idle wind_force!)
			float lazy_sway = sin(clock * (0.26 + seed * 0.16) + fi * 2.41) * (6.5 + seed2 * 5.0);
			float idle_y = -18.0 - cycle * 92.0 - seed2 * 24.0;

			// During blowout: motes are dramatically whipped & swept rightward in the draft!
			float gust_x = blow_sweep * (120.0 + seed * 155.0) + sin(clock * (14.5 + fi * 1.7) + fi * 2.3) * blow_turbulence * 12.0;
			float gust_y = (sin(clock * (18.2 + fi * 2.1) + seed * 6.0) * 16.0 + blow_sweep * (12.0 - seed * 28.0)) * min(blow_turbulence, 1.0);
			vec2 mote_pos = vec2(base_x + lazy_sway + gust_x, idle_y + gust_y);

			vec2 dp = p - mote_pos;
			// Slight horizontal motion streak only while being blown hard
			dp.x /= (1.0 + blow_turbulence * 2.3);
			float d_m = length(dp);
			float size_k = mix(0.42, 0.72, seed);
			float breathe = 0.80 + 0.20 * sin(clock * (0.65 + seed * 0.45) + fi * 1.7);
			float fade = pow(sin(cycle * PI), 1.3) * breathe * light_intensity;
			float speck = exp(-d_m * d_m * size_k) * fade * 0.36;
			accum += vec3(1.0, 0.83, 0.48) * speck;
		}
	}

	// 3.5 Crisp localized flint wheel sparks during startup lighter strike!
	if (spark_flash > 0.002) {
		float d_s0 = length(p - vec2(1.0, 1.0));
		float s_core = exp(-d_s0 * d_s0 * 0.055) * 0.95;
		float s_glow = exp(-d_s0 * d_s0 * 0.004) * 0.28;
		accum += (vec3(1.0, 0.94, 0.76) * s_core + vec3(1.0, 0.64, 0.24) * s_glow) * spark_flash;

		for (int j = 0; j < 7; j++) {
			float fj = float(j);
			float ang = -0.35 + (fj - 3.0) * 0.38 + sin(fj * 5.7) * 0.14;
			float spd = 115.0 + hash21(vec2(fj, 4.2)) * 165.0;
			vec2 vel = vec2(cos(ang), sin(ang) - 0.55) * spd;
			vec2 sp = vel * spark_age + vec2(0.0, 340.0 * spark_age * spark_age);
			vec2 sdp = p - sp;
			float d_sp = length(sdp);
			float spark_dot = exp(-d_sp * d_sp * 0.55) * spark_flash * (0.65 + 0.35 * hash21(vec2(fj, 11.0)));
			accum += vec3(1.0, 0.82, 0.38) * spark_dot;
		}
	}

	// 4. Tiny brief ember spark glow right at wick tip (additive soft red-orange dot)
	if (ember_glow > 0.002) {
		float d_e = length(p - vec2(0.0, 2.0));
		float e_core = exp(-d_e * d_e * 0.14) * 0.68;
		float e_halo = exp(-d_e * d_e * 0.008) * 0.14;
		accum += (vec3(1.0, 0.28, 0.06) * e_core + vec3(0.75, 0.16, 0.04) * e_halo) * ember_glow;
	}

	// 5. Subtle smoke wisp ONLY illuminated by residual flame/ember light!
	float smoke_light = clamp(light_intensity * 0.45 + ember_glow * 0.82, 0.0, 1.0);
	if (smoke_amount > 0.002 && smoke_light > 0.002) {
		float sy = clamp(-p.y / 115.0, 0.0, 1.0);
		float s_center_x = 12.0 + sy * (42.0 + smoke_drift * 95.0) + sin(sy * 6.5 - smoke_drift * 5.0) * (5.0 + sy * 8.0);
		float s_width = mix(3.5, 19.0, sy);
		float d_s = abs(p.x - s_center_x);
		float vertical_env = smoothstep(0.0, 0.12, sy) * (1.0 - smoothstep(0.45, 1.0, sy));
		float ribbon = exp(-pow(d_s / s_width, 2.0) * 1.4) * vertical_env;
		float wisp_tex = 0.65 + 0.35 * paper.b;
		vec3 smoke_col = vec3(0.44, 0.31, 0.24) * ribbon * wisp_tex * smoke_amount * smoke_light * 0.34;
		accum += smoke_col;
	}

	COLOR = vec4(accum, 1.0);
}
