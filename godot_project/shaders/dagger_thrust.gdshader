shader_type canvas_item;
render_mode unshaded;

// 匕首高速刺击（Thrust / Pierce）深邃「黑红」锥形破空气浪刃 Shader
// UV.x: 0 = 手部发力起点, 1 = 最前方锋锐刺尖
// UV.y: 0 = 锥面下缘, 0.5 = 穿刺中轴, 1 = 锥面上缘
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float intensity : hint_range(0.4, 2.2) = 1.12;
uniform int layer_mode = 1; // 0 = 外层漆黑血雾破空气浪锥, 1 = 主黑红螺旋穿刺矛尖
uniform int style_mode = 0; // 0=原版, 1=赛璐璐硬切, 2=水墨干笔, 3=像素硬边, 4=绯月冷银红, 5=漫画黑白血刃
uniform vec4 core_color : source_color = vec4(1.72, 0.40, 0.44, 1.0);   // 极细炽红亮锋针芯
uniform vec4 mid_color : source_color = vec4(1.18, 0.04, 0.075, 1.0);   // 浓稠暗猩红
uniform vec4 deep_color : source_color = vec4(0.36, 0.01, 0.028, 1.0);  // 深血红暗晕
uniform vec4 ink_color : source_color = vec4(0.015, 0.002, 0.006, 0.98);// 漆黑夜墨

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i + vec2(0.0, 0.0)), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	v += noise(p) * 0.58;
	v += noise(p * vec2(2.4, 2.4) + vec2(2.7, 1.3)) * 0.28;
	v += noise(p * vec2(5.0, 5.2) + vec2(1.1, 3.9)) * 0.14;
	return v;
}

void fragment() {
	vec2 work_uv = UV;
	if (style_mode == 3) {
		work_uv = floor(work_uv * vec2(42.0, 16.0)) / vec2(42.0, 16.0);
	}
	float x = work_uv.x;
	float y = work_uv.y;
	float dy = y - 0.5;
	float ady = abs(dy) * 2.0;

	// 高速螺旋撕裂气旋（黑红交错涡流）
	float swirl_u = x * 6.8 - progress * 8.8 + dy * 3.0;
	float swirl_v = y * 14.5 + x * 3.4;
	float flow = fbm(vec2(swirl_u, swirl_v));
	float fine = noise(vec2(x * 18.0 - progress * 12.0, y * 28.0 - dy * 6.0));
	float air_streak = flow * 0.62 + fine * 0.38;

	float head = clamp(progress * 6.5, 0.0, 1.06);
	float tail = pow(clamp((progress - 0.14) / 0.86, 0.0, 1.0), 1.15);
	float head_mask = 1.0 - smoothstep(head - 0.10, head + 0.02, x);
	float tail_cut = tail * 1.18 - (1.0 - air_streak) * 0.32 * (0.3 + 0.7 * progress);
	float tail_mask = smoothstep(tail_cut - 0.08, tail_cut + 0.06, x);

	float front_cone = pow(max(1.0 - x, 0.0001), 0.62);
	float back_flare = smoothstep(0.0, 0.20, x);
	float cone_w = clamp(mix(0.45, 1.0, back_flare) * front_cone, 0.02, 1.0);
	float norm_r = ady / max(cone_w, 0.02);

	if (layer_mode == 0) {
		// Layer 0：外层厚重漆黑破空气浪锥 + 暗血红螺旋纹
		float outer_mask = 1.0 - smoothstep(0.46, 1.04, norm_r + (1.0 - air_streak) * 0.28 + progress * 0.18);
		float spiral_wave = 0.5 + 0.5 * sin(x * 18.0 - progress * 22.0 + dy * 10.0);
		float swirl_rib = smoothstep(0.32, 0.82, air_streak * 0.70 + spiral_wave * 0.30);
		vec3 col = mix(ink_color.rgb, deep_color.rgb, swirl_rib * 0.85);
		col = mix(col, mid_color.rgb * 0.65, (1.0 - smoothstep(0.16, 0.64, norm_r)) * swirl_rib * (1.0 - progress * 0.45));
		col *= intensity;
		float fade = 1.0 - smoothstep(0.58, 1.0, progress);
		float alpha = clamp(outer_mask * head_mask * tail_mask * fade * 0.96, 0.0, 1.0);
		if (style_mode == 1) {
			alpha = step(0.30, alpha) * (1.0 - smoothstep(0.68, 1.0, progress)) * 0.95;
			col = vec3(0.015, 0.005, 0.015);
		} else if (style_mode == 2) {
			alpha = step(0.24, alpha) * step(0.32 + progress * 0.30, air_streak) * (1.0 - smoothstep(0.65, 1.0, progress));
			col = vec3(0.01, 0.008, 0.01);
		} else if (style_mode == 3) {
			alpha = step(0.34, alpha);
			col = vec3(0.05, 0.01, 0.03);
		} else if (style_mode == 5) {
			alpha = step(0.28, alpha) * (1.0 - smoothstep(0.65, 1.0, progress));
			col = vec3(0.01, 0.01, 0.012);
		}
		COLOR = vec4(col, alpha);
	} else {
		// Layer 1：主黑红螺旋穿刺矛尖（外漆黑墨丝 -> 中浓稠暗猩红 -> 极细一线炽红穿刺针芯）
		float body_mask = 1.0 - smoothstep(0.52, 0.98, norm_r + (1.0 - air_streak) * 0.24 + progress * 0.16);
		float mid_band = 1.0 - smoothstep(0.20, 0.80, norm_r);
		float spiral_rib = 0.5 + 0.5 * sin(x * 22.0 - progress * 26.0 - dy * 12.0);

		float core_w = mix(0.14, 0.07, x) * mix(1.0, 0.38, progress);
		float core_band = (1.0 - smoothstep(core_w * 0.35, core_w * 1.05, norm_r)) * smoothstep(0.06, 0.24, x);
		float tip_glow = exp(-pow((x - min(head, 0.92)) * 6.0, 2.0)) * (1.0 - smoothstep(0.0, 0.48, norm_r)) * (1.0 - smoothstep(0.42, 0.92, progress));
		float ink_vein = smoothstep(0.46, 0.78, fine) * smoothstep(0.18, 0.82, norm_r);

		vec3 col = mix(ink_color.rgb, deep_color.rgb, clamp(mid_band * 1.15, 0.0, 1.0));
		col = mix(col, mid_color.rgb, clamp(mid_band * (0.72 + 0.32 * flow + 0.22 * spiral_rib), 0.0, 1.0));
		col = mix(col, ink_color.rgb, ink_vein * 0.58);
		col = mix(col, core_color.rgb, clamp(core_band * 0.92 + tip_glow * 0.68, 0.0, 1.0));
		col *= intensity;

		float fade = 1.0 - smoothstep(0.60, 1.0, progress);
		float alpha = clamp(body_mask * head_mask * tail_mask * fade, 0.0, 1.0);

		if (style_mode == 1) {
			float hard_a = step(0.24, alpha);
			vec3 c_band = mix(vec3(0.44, 0.02, 0.06), vec3(1.42, 0.09, 0.14), step(0.42, mid_band + flow * 0.12));
			c_band = mix(c_band, vec3(2.20, 0.88, 0.82), step(0.45, core_band + tip_glow));
			col = c_band;
			alpha = hard_a * (1.0 - smoothstep(0.72, 1.0, progress));
		} else if (style_mode == 2) {
			float hard_a = step(0.20, alpha) * step(0.26 + progress * 0.28, air_streak);
			vec3 ink_c = mix(vec3(0.02, 0.015, 0.018), vec3(1.28, 0.14, 0.10), step(0.38, mid_band));
			ink_c = mix(ink_c, vec3(1.90, 0.74, 0.56), step(0.50, core_band + tip_glow));
			col = ink_c;
			alpha = hard_a * (1.0 - smoothstep(0.68, 1.0, progress));
		} else if (style_mode == 3) {
			float hard_a = step(0.26, alpha);
			vec3 px_c = mix(vec3(0.32, 0.02, 0.06), vec3(1.48, 0.10, 0.16), step(0.38, mid_band));
			px_c = mix(px_c, vec3(2.20, 0.90, 0.80), step(0.46, core_band + tip_glow));
			col = px_c;
			alpha = hard_a;
		} else if (style_mode == 4) {
			vec3 silver_edge = vec3(1.60, 1.72, 2.10);
			col = mix(col * vec3(0.92, 0.85, 1.08), silver_edge, clamp(core_band * 0.88 + tip_glow * 0.72, 0.0, 1.0));
		} else if (style_mode == 5) {
			float hard_a = step(0.22, alpha);
			vec3 comic = mix(vec3(0.015, 0.01, 0.015), vec3(1.62, 0.03, 0.08), step(0.32, mid_band));
			comic = mix(comic, vec3(2.15, 0.96, 0.96), step(0.48, core_band + tip_glow));
			col = comic;
			alpha = hard_a * (1.0 - smoothstep(0.70, 1.0, progress));
		}

		COLOR = vec4(col, alpha);
	}
}
