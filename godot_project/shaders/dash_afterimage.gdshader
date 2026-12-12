shader_type canvas_item;
render_mode unshaded;

// 冲刺血红残影 Shader（配合 CanvasGroup 整身无接缝渲染）
// 深暗墨红主体剪影 + 鲜红锐利外轮廓边缘光 + 沿冲刺反方向撕裂溶解
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float facing = 1.0;
uniform float opacity = 0.82;
uniform vec4 dark_body_color : source_color = vec4(0.16, 0.012, 0.028, 1.0);
uniform vec4 crimson_rim_color : source_color = vec4(1.35, 0.07, 0.14, 1.0);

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

void fragment() {
	vec4 src = textureLod(screen_texture, SCREEN_UV, 0.0);
	float a = src.a;
	if (a <= 0.008) {
		discard;
	}

	// 采样周围 4 邻域检测人物剪影边缘（生成帅气的鲜红边缘轮廓光！）
	vec2 px = SCREEN_PIXEL_SIZE * 2.6;
	float a_l = textureLod(screen_texture, SCREEN_UV + vec2(-px.x, 0.0), 0.0).a;
	float a_r = textureLod(screen_texture, SCREEN_UV + vec2( px.x, 0.0), 0.0).a;
	float a_u = textureLod(screen_texture, SCREEN_UV + vec2(0.0, -px.y), 0.0).a;
	float a_d = textureLod(screen_texture, SCREEN_UV + vec2(0.0,  px.y), 0.0).a;
	float edge = clamp(a - min(min(a_l, a_r), min(a_u, a_d)), 0.0, 1.0);
	float rim = smoothstep(0.08, 0.55, edge);

	// 保留一丝原画明暗结构（让红披风/裙摆褶皱在黑红残影中隐约可见，更有高级感！）
	float lum = dot(src.rgb, vec3(0.299, 0.587, 0.114));
	vec3 body_col = mix(dark_body_color.rgb, crimson_rim_color.rgb * 0.58, clamp(lum * 0.85, 0.0, 1.0));
	vec3 final_col = mix(body_col, crimson_rim_color.rgb, rim * 0.92);

	// 随 progress 沿着冲刺后方风丝断墨溶解
	float streak = noise(vec2(SCREEN_UV.x * 48.0 - progress * 5.0 * facing, SCREEN_UV.y * 95.0));
	float dissolve = smoothstep(progress * 1.12 - 0.16, progress * 1.12 + 0.12, streak + rim * 0.28);
	float fade = pow(1.0 - progress, 1.25) * opacity;

	COLOR = vec4(final_col, a * fade * mix(0.35, 1.0, dissolve));
}
