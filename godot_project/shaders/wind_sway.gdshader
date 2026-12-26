shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/portrait.gdshaderinc"
#include "res://shaders/hood_light.gdshaderinc"

// 专为小红帽披风、发丝、多层裙摆设计的平滑柔体飘动 Shader（配合细分 Polygon2D 网格）
// 核心防抖原则：绝不使用 TIME * 可变速度！由 GDScript 连续积分推进 wind_phase，从根源消除任何颤抖/相位跳变。
uniform float wind_phase = 0.0;
uniform float strength : hint_range(0.0, 40.0) = 8.0;
uniform float wave_frequency : hint_range(0.5, 10.0) = 3.0;
uniform float phase_offset : hint_range(0.0, 6.28) = 0.0;

// 锚点控制：
// radial_weight = 0 -> 纵向垂挂模式（顶部锚定，向下渐变飘动，适合多层裙摆/刘海）
// radial_weight = 1 -> 辐射锚定模式（从领口/发根 (anchor_x, anchor_y) 固定，向尾端渐变飘动，适合斜飘披风/长发）
uniform float anchor_y : hint_range(0.0, 1.0) = 0.15;
uniform float anchor_x : hint_range(0.0, 1.0) = 0.72;
uniform float radial_weight : hint_range(0.0, 1.0) = 0.0;
uniform float radial_pin_radius : hint_range(0.0, 1.0) = 0.18;

// 统一纵向坐标映射（让多层裙摆共享腰部基准，既能做出分层参差又不脱离腰线）
uniform float v_min : hint_range(0.0, 1.0) = 0.0;
uniform float v_max : hint_range(0.0, 1.0) = 1.0;

// 裙摆专属高级布料质感参数（刘海等其他纵向部件保持 0.0 即可）：
// ruffle_strength: 沿裙摆横向 (UV.x) 传播的蕾丝/褶皱涟漪波幅
// lift_ratio: 受到强烈气流后掠 (drag_offset.x < 0) 时，裙摆顺弧线自然向上轻掀的比例，避免生硬拉长
uniform float ruffle_strength : hint_range(0.0, 24.0) = 0.0;
uniform float lift_ratio : hint_range(0.0, 1.0) = 0.0;

// 由 GDScript 二阶弹簧阻尼器驱动的平滑气流拖尾偏移（角色局部像素坐标）
uniform vec2 drag_offset = vec2(0.0, 0.0);
// 同步角色风格化模式（0=原版, 1=赛璐璐, 2=水墨版画, 3=复古像素, 4=绯月油画, 5=黑白血刃）
uniform int style_mode = 0;

// 进阶多节摆链 + 腿部撑开布料物理（仅四层裙摆由脚本开启，其余部件默认 0 保持兼容）
uniform float skirt_mode = 0.0;
uniform float skirt_length = 410.0;
uniform vec2 skirt_swing = vec2(0.0, 0.0);      // (上段摆角 theta1, 裙边摆角 theta2) 弧度
uniform vec2 skirt_leg_spread = vec2(0.0, 0.0); // (后腿后撑角, 前腿前撑角) 弧度
uniform float skirt_flare = 0.0;                // 下落气流鼓胀(+) / 起跳收束(-)
uniform float skirt_flutter = 1.0;              // 阵风与速度驱动的自然褶皱波幅倍率

float skirt_curve_angle(float s, float t1, float t2) {
	float root_ease = smoothstep(0.0, 0.28, s);
	return mix(t1 * root_ease, t2, s * s);
}

void vertex() {
	// Godot 4 的 Polygon2D 在 vertex() 中传入的 UV 已经是归一化的 0.0 ~ 1.0！
	// （之前乘 TEXTURE_PIXEL_SIZE 会把 UV 缩小到 0.001 级别，导致布料完全失去渐变与垂坠波浪）
	vec2 uv_clamped = clamp(UV, vec2(0.0), vec2(1.0));
	float u = uv_clamped.x;
	float v = mix(v_min, v_max, uv_clamped.y);

	// 1. 纵向垂挂模式（多层参差裙摆、刘海）：腰部/发际线纹丝不动，向下优雅展开飘动
	vec2 vert_disp;
	if (skirt_mode > 0.5) {
		// 进阶裙摆物理：等弧长 2 节摆链曲线积分 + 双腿真实撑开防穿模 + 沿布料法向传播的自然微风波浪
		float h = clamp((v - anchor_y) / max(1.0 - anchor_y, 0.001), 0.0, 1.0);
		float front_mask = smoothstep(0.28, 0.92, u);
		float back_mask = smoothstep(0.72, 0.08, u);
		float u_centered = (u - 0.5) * 2.0;

		float leg_f = skirt_leg_spread.y * front_mask;
		float leg_b = skirt_leg_spread.x * back_mask;

		// 结合双节摆角、双腿撑开与下落鼓胀，算出当前列 u 的上段/裙边倾角
		float theta1_u = skirt_swing.x * mix(1.08, 0.84, u) + leg_f - leg_b + skirt_flare * u_centered * 0.52;
		float theta2_u = skirt_swing.y * mix(1.14, 0.86, u) + leg_f * 0.88 - leg_b * 0.96 + skirt_flare * u_centered * 0.85;

		// 腿部柔体碰撞下界：前腿迈出时前摆顺势盖在大腿外侧不被强风扯穿；后腿蹬出时后摆顺势包覆
		if (leg_f > 0.005) {
			float front_floor = leg_f * 0.78 - 0.06;
			theta1_u = max(theta1_u, front_floor);
			theta2_u = max(theta2_u, front_floor - 0.14);
		}
		if (leg_b > 0.005) {
			float back_ceil = -leg_b * 0.74 + 0.06;
			theta1_u = min(theta1_u, back_ceil);
			theta2_u = min(theta2_u, back_ceil + 0.14);
		}
		theta1_u = clamp(theta1_u, -1.16, 0.92);
		theta2_u = clamp(theta2_u, -1.28, 1.02);

		// 4 点中点积分求等弧长位移：摆动时严格沿圆弧上抬，彻底杜绝橡皮泥拉长，同时自然呈现 S 形鞭梢残影
		float ds = h * 0.25;
		float a0 = skirt_curve_angle(h * 0.125, theta1_u, theta2_u);
		float a1 = skirt_curve_angle(h * 0.375, theta1_u, theta2_u);
		float a2 = skirt_curve_angle(h * 0.625, theta1_u, theta2_u);
		float a3 = skirt_curve_angle(h * 0.875, theta1_u, theta2_u);
		vec2 arc_disp = vec2(
			(sin(a0) + sin(a1) + sin(a2) + sin(a3)) * (skirt_length * ds),
			((cos(a0) - 1.0) + (cos(a1) - 1.0) + (cos(a2) - 1.0) + (cos(a3) - 1.0)) * (skirt_length * ds)
		);

		// 自然呼吸式行进波 + 裙边细腻蕾丝颤动（沿当前布料切线法向垂直鼓动，像真丝与细纱！）
		float a_cur = skirt_curve_angle(h, theta1_u, theta2_u);
		vec2 cloth_perp = vec2(cos(a_cur), -sin(a_cur));
		vec2 cloth_along = vec2(sin(a_cur), cos(a_cur));

		float w_wave = pow(h, 1.55);
		float w_lace = pow(h, 2.05);
		float billow1 = sin(wind_phase * 0.86 - v * (wave_frequency * 0.70) + u * 2.5 + phase_offset);
		float billow2 = sin(wind_phase * 1.43 - v * (wave_frequency * 1.22) - u * 1.8 + phase_offset * 1.37) * 0.36;
		float lace_f = sin(wind_phase * 2.25 + u * 7.2 - v * 4.0 + phase_offset * 1.65) * 0.65
			+ cos(wind_phase * 3.05 + u * 10.6 - v * 4.8 + phase_offset * 0.7) * 0.35;

		float wave_amp = (billow1 + billow2) * (strength * 0.56 * skirt_flutter) * w_wave * mix(1.16, 0.82, u);
		float lace_amp = lace_f * (ruffle_strength * 0.50 * skirt_flutter) * w_lace;
		float hem_breath = cos(wind_phase * 1.12 + u * 4.6 - v * 3.0 + phase_offset) * (ruffle_strength * 0.18 * skirt_flutter) * w_lace;

		vert_disp = arc_disp + cloth_perp * (wave_amp + lace_amp) + cloth_along * hem_breath;
	} else {
		float vert_lin = smoothstep(anchor_y, 1.0, v);
		float w_vert_wave = pow(vert_lin, 1.48);
		float w_vert_drag = pow(vert_lin, 1.82);

		// 主纵向微风摆动 + 二次谐波
		float v_w1 = sin(wind_phase - v * wave_frequency + phase_offset);
		float v_w2 = sin(wind_phase * 1.68 - v * (wave_frequency * 1.8) + phase_offset * 1.3) * 0.30;

		// 横向褶皱涟漪
		float ruffle_wave = sin(wind_phase * 1.42 + u * 5.6 - v * 3.4 + phase_offset * 1.25);
		float ruffle_wave2 = cos(wind_phase * 2.15 + u * 9.2 - v * 4.5 + phase_offset) * 0.35;
		float back_flare = mix(1.22, 0.84, u);

		float back_pull = max(-drag_offset.x, 0.0);
		float arc_lift = -back_pull * lift_ratio * mix(1.18, 0.55, u) * pow(vert_lin, 1.65);
		float fwd_pull = max(drag_offset.x, 0.0);
		float fwd_lift = -fwd_pull * (lift_ratio * 0.65) * mix(0.45, 1.15, u) * pow(vert_lin, 1.65);

		vert_disp = vec2(
			(v_w1 + v_w2) * strength * w_vert_wave * back_flare
				+ ruffle_wave * (ruffle_strength * 0.68) * w_vert_wave
				+ drag_offset.x * w_vert_drag * mix(1.14, 0.88, u),
			(cos(wind_phase * 0.92 - v * wave_frequency + phase_offset) * (strength * 0.18)
				+ (ruffle_wave + ruffle_wave2) * (ruffle_strength * 0.42)) * w_vert_wave
				+ drag_offset.y * w_vert_drag + arc_lift + fwd_lift
		);
	}

	// 2. 辐射丝绸传导模式（前后披风、长发）：领口/发根绝对锚死，波浪垂直于布料走向从根部传导至尾端
	vec2 rel = uv_clamped - vec2(anchor_x, anchor_y);
	float dist = length(rel * vec2(1.0, 1.04));
	vec2 flow_dir = dist > 0.001 ? normalize(rel) : vec2(-0.72, 0.69);
	vec2 perp_dir = vec2(-flow_dir.y, flow_dir.x);

	float rad_lin = smoothstep(radial_pin_radius, 0.96, dist);
	float w_rad_wave = pow(rad_lin, 1.30);
	float w_rad_drag = rad_lin * rad_lin;

	float r_w1 = sin(wind_phase - dist * wave_frequency + phase_offset);
	float r_w2 = sin(wind_phase * 1.72 - dist * (wave_frequency * 1.82) + phase_offset * 1.35) * 0.30;
	float r_w3 = sin(wind_phase * 0.64 - dist * (wave_frequency * 0.58) + phase_offset * 0.7) * 0.20;
	float wave_perp = r_w1 + r_w2 + r_w3;
	float wave_along = cos(wind_phase - dist * wave_frequency + phase_offset) * 0.20;

	vec2 rad_disp = (perp_dir * wave_perp + flow_dir * wave_along) * (strength * w_rad_wave)
		+ drag_offset * w_rad_drag;

	VERTEX += mix(vert_disp, rad_disp, radial_weight);
	relief_position = (MODEL_MATRIX * vec4(VERTEX,0.,1.)).xy;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (paint_layer != 0) {
		vec2 offset = 0.64 * dFdx(UV) + 0.97 * dFdy(UV);
		tex = portrait(texture(TEXTURE, UV, -0.34 * finish), UV,
			texture(TEXTURE, UV-offset).a, texture(TEXTURE, UV+offset).a);
		tex.rgb = sculpt(tex.rgb,UV,TEXTURE_PIXEL_SIZE);
	}
	if (tex.a <= 0.01) {
		discard;
	}
	vec3 col = tex.rgb;
	float a = tex.a;

	if (style_mode == 1) {
		vec2 px = TEXTURE_PIXEL_SIZE * 2.4;
		float min_a = min(
			min(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
			min(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a)
		);
		float outline = smoothstep(0.15, 0.65, a - min_a);
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		float stepped_lum = floor(lum * 5.0 + 0.35) / 5.0;
		vec3 cel = col * (max(stepped_lum, 0.06) / max(lum, 0.06));
		col = mix(col, cel, 0.62);
		col = mix(col, vec3(0.06, 0.04, 0.05), outline * 0.82);
	} else if (style_mode == 2) {
		vec2 px = TEXTURE_PIXEL_SIZE * 3.2;
		float min_a = min(
			min(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
			min(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a)
		);
		float outline = smoothstep(0.10, 0.55, a - min_a);
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		float redness = clamp((col.r - max(col.g, col.b)) * 2.4, 0.0, 1.0);
		vec3 mono = mix(vec3(0.07, 0.06, 0.06), vec3(0.95, 0.90, 0.82), smoothstep(0.08, 0.85, lum));
		col = mix(mono, col * vec3(1.12, 0.92, 0.88), clamp(0.30 + redness * 0.70, 0.0, 1.0));
		col = mix(col, vec3(0.02, 0.015, 0.018), outline * 0.92);
	} else if (style_mode == 3) {
		vec2 px = TEXTURE_PIXEL_SIZE * 2.2;
		float min_a = min(
			min(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
			min(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a)
		);
		float outline = step(0.35, a - min_a);
		col = floor(col * 9.0 + 0.5) / 9.0;
		col = mix(col * 1.08, vec3(0.04, 0.03, 0.05), outline * 0.85);
	} else if (style_mode == 4) {
		vec2 px = TEXTURE_PIXEL_SIZE * 4.8;
		float a_top_right = texture(TEXTURE, UV + vec2(px.x, -px.y)).a;
		float rim = smoothstep(0.12, 0.65, a - a_top_right);
		col *= vec3(0.92, 0.94, 1.04);
		col += vec3(0.42, 0.52, 0.78) * rim * 0.70;
	} else if (style_mode == 5) {
		vec2 px = TEXTURE_PIXEL_SIZE * 3.0;
		float min_a = min(
			min(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
			min(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a)
		);
		float outline = smoothstep(0.12, 0.55, a - min_a);
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		float redness = smoothstep(0.07, 0.22, col.r - max(col.g, col.b) * 1.08);
		vec3 bw = vec3(smoothstep(0.10, 0.78, lum));
		vec3 red_pop = vec3(col.r * 1.35, col.g * 0.35, col.b * 0.38);
		col = mix(bw, red_pop, redness);
		col = mix(col, vec3(0.015, 0.015, 0.02), outline * 0.90);
	}

	COLOR = vec4(col, a);
}
