shader_type canvas_item;
render_mode unshaded;

// 《终焉的莉莉》暗黑童话深邃「黑红」水墨弯月挥砍弧光 Shader
// UV.x: 0 = 挥砍起端(尾), 1 = 挥砍锋尖(头)
// UV.y: 0 = 弧线内侧(厚重漆黑水墨飞白), 1 = 弧线外侧(深猩红 + 极细一线亮红锋刃)
uniform float sweep : hint_range(0.0, 1.0) = 1.0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float intensity : hint_range(0.4, 2.2) = 1.05;
uniform float opacity_scale : hint_range(0.15, 1.2) = 1.0;
uniform float center_hollow : hint_range(0.0, 0.85) = 0.0;
uniform float white_blade_mix : hint_range(0.0, 1.0) = 0.0;
uniform int layer_mode = 1; // 0 = 厚重漆黑血雾底弧, 1 = 深邃黑红弯月主刃弧
uniform int style_mode = 0; // 0=原版, 1=赛璐璐硬切, 2=水墨干笔, 3=像素硬边, 4=绯月冷银红, 5=漫画黑白血刃
uniform float sweep_dir = 1.0;
uniform vec4 core_color : source_color = vec4(1.62, 0.36, 0.40, 1.0);  // 克制亮红锐锋（绝不泛白粉！）
uniform vec4 mid_color : source_color = vec4(1.12, 0.035, 0.065, 1.0); // 浓稠深绯红/暗猩红
uniform vec4 deep_color : source_color = vec4(0.34, 0.008, 0.025, 1.0);// 暗血红阴影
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
	v += noise(p) * 0.56;
	v += noise(p * vec2(2.3, 2.6) + vec2(3.7, 1.9)) * 0.29;
	v += noise(p * vec2(5.1, 5.4) + vec2(1.3, 4.1)) * 0.15;
	return v;
}

void fragment() {
	vec2 work_uv = UV;
	// 复古像素模式：将刀光 UV 离散化，呈现出《死亡细胞》/《亵渎》般的凌厉像素锯齿刃痕！
	if (style_mode == 3) {
		work_uv = floor(work_uv * vec2(44.0, 14.0)) / vec2(44.0, 14.0);
	}
	float s = sweep_dir >= 0.0 ? work_uv.x : (1.0 - work_uv.x);
	float y = work_uv.y;

	// 沿挥砍弧线高速拉出的漆黑干笔与暗红血丝纹理
	float brush_main = fbm(vec2(s * 5.8 - progress * 3.8, y * 11.5));
	float brush_fine = noise(vec2(s * 17.0 - progress * 7.5, y * 32.0));
	float streak = brush_main * 0.62 + brush_fine * 0.38;

	// 瞬发沿弧扫出，尾部带着干笔丝纹顺弧收束
	float head_reach = clamp(mix(progress * 5.8, 0.75 * sweep + progress * 0.96, white_blade_mix), 0.0, 1.08);
	float tail_start = layer_mode == 0 ? 0.10 : 0.16;
	float tail_pow = layer_mode == 0 ? 1.02 : 1.24;
	float tail_sweep = pow(clamp((progress - tail_start) / (1.0 - tail_start), 0.0, 1.0), tail_pow);

	float head_mask = 1.0 - smoothstep(head_reach - 0.10, head_reach + 0.02, s);
	float tail_edge = tail_sweep * 1.16 - (1.0 - streak) * (layer_mode == 0 ? 0.38 : 0.24) * (0.35 + 0.65 * progress);
	float tail_mask = smoothstep(tail_edge - 0.08, tail_edge + 0.06, s);

	// 弯月宽度包络：前端 0.66 处饱满，首尾自然收成锐利弯月针尖
	float tip_taper = 1.0 - smoothstep(0.60, 1.0, s);
	float tail_taper = smoothstep(0.0, 0.42, s);
	float crescent_width = clamp(mix(0.04, 1.0, pow(tail_taper, 0.85)) * pow(max(tip_taper, 0.001), 0.52), 0.01, 1.0);
	float end_alpha_mask = smoothstep(0.0, 0.11, s) * (1.0 - smoothstep(0.90, 1.0, s));

	// 正在展开的弧线也保留尖锋，避免出现平直的截断面。
	float opening = 1.0 - smoothstep(head_reach - 0.19, head_reach + 0.01, s);
	crescent_width *= mix(1.0, opening, white_blade_mix);
	float inner_bound = 1.0 - crescent_width;
	float outer_cut = 1.0 - smoothstep(0.96, 0.998, y);

	if (layer_mode == 0) {
		// Layer 0：厚重漆黑夜墨 + 深血红暗雾底弧（压住整体明度，烘托高级黑红反差！）
		float ragged_inner = inner_bound + (1.0 - streak) * 0.36 + progress * 0.16;
		float body = smoothstep(ragged_inner - 0.12, ragged_inner + 0.16, y) * outer_cut;
		float smoke_holes = smoothstep(0.24 + progress * 0.36, 0.70 + progress * 0.22, streak);
		float crimson_vein = smoothstep(0.58, 0.94, y) * smoothstep(0.38, 0.78, brush_main);

		vec3 col = mix(ink_color.rgb, deep_color.rgb, crimson_vein * 0.85);
		col = mix(col, mid_color.rgb * 0.58, smoothstep(0.84, 0.97, y) * (1.0 - progress * 0.65));
		col *= intensity;

		float fade = 1.0 - smoothstep(0.56, 1.0, progress);
		float alpha = clamp(body * head_mask * tail_mask * end_alpha_mask * mix(0.55, 1.0, smoke_holes) * fade * 0.96, 0.0, 1.0);
		if (style_mode == 1) {
			// 赛璐璐：完全硬切干脆黑底（像《九日》/《苍翼》手绘动画黑边底影，零模糊渐变！）
			alpha = step(0.28, alpha) * (1.0 - smoothstep(0.70, 1.0, progress)) * 0.95;
			col = vec3(0.015, 0.005, 0.015);
		} else if (style_mode == 2) {
			// 水墨克制刀影：收紧黑墨底弧，只保留干净利落的飞白收尾，绝不糊屏显花
			float dry = smoothstep(0.24 + progress * 0.36, 0.56 + progress * 0.28, brush_main * 0.75 + brush_fine * 0.25);
			alpha = smoothstep(0.22, 0.42, alpha) * mix(dry, 1.0, smoothstep(0.68, 0.94, y)) * (1.0 - smoothstep(0.58, 1.0, progress)) * 0.88;
			col = vec3(0.015, 0.012, 0.016);
		} else if (style_mode == 3) {
			alpha = step(0.34, alpha);
			col = vec3(0.05, 0.01, 0.03);
		} else if (style_mode == 5) {
			alpha = step(0.26, alpha) * (1.0 - smoothstep(0.65, 1.0, progress));
			col = vec3(0.01, 0.01, 0.012);
		}
		float local_y0 = clamp((y - inner_bound) / max(crescent_width, 0.01), 0.0, 1.0);
		if (white_blade_mix > 0.001) {
			vec3 wb0 = mix(vec3(0.20, 0.11, 0.19), vec3(0.57, 0.65, 0.76), smoothstep(0.25, 0.92, local_y0));
			col = mix(col, wb0, white_blade_mix);
		}
		float hollow0 = 1.0 - center_hollow * sin(local_y0 * 3.14159265);
		COLOR = vec4(col, clamp(alpha * opacity_scale * hollow0, 0.0, 1.0));
	} else {
		// Layer 1：深邃黑红主弯月（内半漆黑飞白 -> 中段浓稠暗猩红 -> 最外沿极细一线炽红锐锋）
		float inner_erosion = inner_bound + (1.0 - streak) * 0.34 + progress * 0.22;
		float body_mask = smoothstep(inner_erosion - 0.05, inner_erosion + 0.10, y) * outer_cut;

		// 黑墨飞白裂丝（内侧与中段穿插暗黑撕裂纹路，凸显黑红质感！）
		float inner_weight = 1.0 - smoothstep(0.68, 0.92, y);
		float ink_slit = smoothstep(0.42, 0.76, brush_fine) * inner_weight;
		float alpha_slit = smoothstep(0.52 - progress * 0.14, 0.82 - progress * 0.08, brush_fine) * (1.0 - smoothstep(0.54, 0.82, y));
		float alpha_body = body_mask * (1.0 - alpha_slit * (0.45 + 0.45 * progress));

		// 黑红分层：内侧大面积漆黑与深血红 -> 外三分之一浓稠绯红 -> 最外缘极细锐锋
		float dark_to_red = smoothstep(inner_bound + 0.26, 0.80, y);
		float core_width = mix(0.055, 0.018, smoothstep(0.14, 0.78, progress));
		float core_dist = abs(y - 0.945) / max(core_width * (0.50 + 0.50 * crescent_width), 0.01);
		float core_band = (1.0 - smoothstep(0.45, 1.10, core_dist)) * smoothstep(0.12, 0.40, s) * (1.0 - smoothstep(0.84, 1.0, s)) * (1.0 - smoothstep(0.58, 1.0, progress));
		float tip_flash = exp(-pow((s - min(head_reach, 0.88)) * 7.2, 2.0)) * smoothstep(0.76, 0.97, y) * (1.0 - smoothstep(0.42, 0.92, progress));

		vec3 col = mix(ink_color.rgb, deep_color.rgb, smoothstep(0.22, 0.66, y));
		col = mix(col, mid_color.rgb, clamp(dark_to_red * (0.85 + 0.30 * brush_main), 0.0, 1.0));
		// 用漆黑裂丝压暗内侧红光，强化手绘黑红水墨对比
		col = mix(col, ink_color.rgb, ink_slit * 0.62);
		col = mix(col, core_color.rgb, clamp(core_band * 0.92 + tip_flash * 0.68, 0.0, 1.0));
		col *= intensity;

		float fade = 1.0 - smoothstep(0.60, 1.0, progress);
		float alpha = clamp(alpha_body * head_mask * tail_mask * end_alpha_mask * fade, 0.0, 1.0);

		if (style_mode == 1) {
			// 1. 赛璐璐动画刀光（九日 / 苍翼核心风格）：彻底消灭高斯糊边！纯硬阶 3 色块：深暗红 + 鲜猩红 + 炽白外锋！
			float hard_a = step(0.24, alpha);
			vec3 c_band = vec3(0.42, 0.02, 0.06);
			c_band = mix(c_band, vec3(1.38, 0.09, 0.14), step(0.46, y + brush_main * 0.14));
			c_band = mix(c_band, vec3(2.15, 0.86, 0.82), step(0.86, y) * step(0.15, s) * (1.0 - step(0.92, s)) * (1.0 - step(0.52, progress)));
			col = c_band;
			alpha = hard_a * (1.0 - smoothstep(0.72, 1.0, progress));
		} else if (style_mode == 2) {
			// 2. 克制水墨刀光（《九日》×《空洞》手绘感）：外刃笔锋不断裂、内侧清爽飞白收尾，利落高级不显花！
			float brush_keep = mix(smoothstep(0.22 + progress * 0.30, 0.52 + progress * 0.26, brush_main * 0.75 + brush_fine * 0.25), 1.0, smoothstep(0.66, 0.92, y));
			float hard_a = smoothstep(0.18, 0.34, alpha) * brush_keep;
			vec3 ink_slash = mix(vec3(0.025, 0.018, 0.022), vec3(1.18, 0.12, 0.11), smoothstep(0.48, 0.64, y));
			ink_slash = mix(ink_slash, vec3(1.88, 0.86, 0.76), smoothstep(0.86, 0.94, y) * (1.0 - smoothstep(0.36, 0.65, progress)));
			col = ink_slash;
			alpha = hard_a * (1.0 - smoothstep(0.64, 1.0, progress));
		} else if (style_mode == 3) {
			// 3. 复古像素刀光：纯硬像素阶梯 + 高亮血红刃口
			float hard_a = step(0.26, alpha);
			vec3 px_col = mix(vec3(0.32, 0.02, 0.06), vec3(1.45, 0.10, 0.16), step(0.50, y));
			px_col = mix(px_col, vec3(2.20, 0.88, 0.78), step(0.84, y) * (1.0 - step(0.55, progress)));
			col = px_col;
			alpha = hard_a;
		} else if (style_mode == 4) {
			// 4. 绯月哥特油画：深酒红丝绸底 + 冷银月白锐锋（优雅高贵！）
			vec3 silver_edge = vec3(1.55, 1.68, 2.05);
			col = mix(col * vec3(0.92, 0.85, 1.08), silver_edge, clamp(core_band * 0.88 + tip_flash * 0.72, 0.0, 1.0));
		} else if (style_mode == 5) {
			// 5. 黑白血刃漫画：超锐利纯黑 + 极饱和荧光血红 + 漫画速度白线！
			float hard_a = step(0.22, alpha);
			vec3 comic = mix(vec3(0.015, 0.01, 0.015), vec3(1.58, 0.03, 0.08), step(0.38, y + (brush_main - 0.5) * 0.25));
			comic = mix(comic, vec3(2.1, 0.95, 0.95), step(0.90, y) * (1.0 - step(0.48, progress)));
			col = comic;
			alpha = hard_a * (1.0 - smoothstep(0.70, 1.0, progress));
		}

		float local_y1 = clamp((y - inner_bound) / max(crescent_width, 0.01), 0.0, 1.0);
		if (white_blade_mix > 0.001) {
			// 压低亮度的清雅白带灰剑光：绝不触发过曝刺眼白，与暗黑哥特场景完美融为一体！
			vec3 wb1 = mix(vec3(0.33, 0.32, 0.39), vec3(0.73, 0.81, 0.89), smoothstep(0.15, 0.78, local_y1));
			alpha *= mix(0.56, 1.0, smoothstep(0.42, 0.9, local_y1));
			alpha *= 1.0 - smoothstep(0.55, 0.98, progress);
			float fiber = sin(94.0 * local_y1 + 3.0 * brush_main + s * 6.0);
			alpha *= 1.0 - 0.46 * smoothstep(0.5, 0.95, fiber) * (1.0 - smoothstep(0.64,0.88,local_y1));
			float hairs = smoothstep(0.42, 0.78, brush_fine) * (1.0 - smoothstep(0.60, 0.94, local_y1));
			alpha *= 1.0 - 0.78 * hairs;
			wb1 = mix(wb1, vec3(1.14, 1.12, 1.04), smoothstep(0.84, 0.96, local_y1) * (1.0 - smoothstep(0.32, 0.82, progress)));
			col = mix(col, wb1, white_blade_mix);
		}
		// 弧线中腹降低透明度（保留外刃清晰锋芒 + 轻薄内沿，空灵透底不糊屏！）
		float center_dip = sin(clamp(local_y1 * 1.12, 0.0, 1.0) * 3.14159265) * (1.0 - smoothstep(0.76, 0.94, local_y1));
		float hollow1 = 1.0 - center_hollow * center_dip;
		COLOR = vec4(col, clamp(alpha * opacity_scale * hollow1, 0.0, 1.0));
	}
}
