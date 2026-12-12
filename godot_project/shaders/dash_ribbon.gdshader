shader_type canvas_item;
render_mode unshaded;

// 黑红高亮水墨丝绸冲刺拖尾 Shader（深邃墨黑干笔边缘 + 炽亮绯红丝绸 + 极细高亮炙白红芯）
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float scroll_speed : hint_range(0.0, 10.0) = 4.5;
uniform float intensity : hint_range(0.5, 2.5) = 1.30;
uniform vec4 ink_color : source_color = vec4(0.02, 0.006, 0.014, 0.96);
uniform vec4 crimson_color : source_color = vec4(1.65, 0.10, 0.18, 1.0);
uniform vec4 core_color : source_color = vec4(2.70, 1.65, 1.75, 1.0);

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
	v += noise(p) * 0.55;
	v += noise(p * vec2(2.4, 2.6) + vec2(3.1, 1.7)) * 0.30;
	v += noise(p * vec2(5.2, 5.5) + vec2(1.4, 4.3)) * 0.15;
	return v;
}

void fragment() {
	// UV.x: 0 = 拖尾最远端(起点), 1 = 紧贴小红帽的冲刺前沿
	// UV.y: 0..1 = 丝带横向截面
	float x = UV.x;
	float y = UV.y;

	float flow = fbm(vec2(x * 5.0 - TIME * scroll_speed, y * 10.0));
	float fine = noise(vec2(x * 14.0 - TIME * (scroll_speed * 1.6), y * 28.0));
	float bristle = flow * 0.65 + fine * 0.35;

	// 随 progress 从尾端向前断墨飞白消散
	float dissolve_edge = progress * 1.18 - (1.0 - flow) * 0.36;
	float tail_mask = smoothstep(dissolve_edge - 0.12, dissolve_edge + 0.10, x);
	// 首尾自然收尖
	float ends = smoothstep(0.0, 0.14, x) * (1.0 - smoothstep(0.88, 1.0, x));

	// 丝绸波纹边缘
	float center_dist = abs(y - 0.5) * 2.0;
	float width_var = mix(0.45, 1.0, smoothstep(0.0, 0.35, x)) * mix(0.75, 1.05, flow);
	float body = 1.0 - smoothstep(0.48 * width_var, 1.02 * width_var, center_dist + (1.0 - bristle) * 0.32);

	// 极细高亮炙红白能量丝芯 + 伴生飞白红丝
	float hot_core = exp(-pow((y - 0.5 + (flow - 0.5) * 0.12) * 14.0, 2.0)) * smoothstep(0.12, 0.92, x);
	float mid_crimson = exp(-pow((y - 0.5) * 5.2, 2.0)) * smoothstep(0.20, 0.85, bristle);

	// 黑红高亮分层：墨黑干笔外缘 -> 炽亮绯红丝绸 -> 炙白红能量核心
	vec3 col = mix(ink_color.rgb, crimson_color.rgb, clamp(mid_crimson * 1.35, 0.0, 1.0));
	col = mix(col, core_color.rgb, clamp(hot_core * 1.15, 0.0, 1.0));
	col *= intensity;

	float fade = 1.0 - smoothstep(0.55, 1.0, progress);
	float alpha = clamp(body * tail_mask * ends * fade, 0.0, 1.0);
	COLOR = vec4(col, alpha);
}
