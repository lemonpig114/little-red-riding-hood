shader_type canvas_item;
render_mode unshaded;

// 全屏风格化后处理滤镜（一键实时对比 6 种美术方向：画面色调 + 纸纹/颗粒/网点 + 局部保红 + 电影暗角）
// 0 = 原版暗黑童话
// 1 = 赛璐璐硬边（九日/苍翼动画风）
// 2 = 水墨版画（赤墨绘卷风）
// 3 = 复古高清像素（亵渎/死亡细胞风）
// 4 = 绯月哥特油画（终焉的莉莉深沉电影风）
// 5 = 黑白血刃（罪恶之城·仅留猩红漫画风）
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform int style_mode = 0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash12(i + vec2(0.0, 0.0)), hash12(i + vec2(1.0, 0.0)), u.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	vec2 uv = SCREEN_UV;

	if (style_mode == 0) {
		COLOR = texture(screen_texture, uv);
	} else if (style_mode == 1) {
		// 1. 赛璐璐硬边（九日/苍翼动画风）：清爽高对比 + 柔和亮部提纯 + 极克制锐化 + 暗角
		vec2 px = SCREEN_PIXEL_SIZE * 1.1;
		vec3 c = texture(screen_texture, uv).rgb;
		vec3 blur = (
			texture(screen_texture, uv + vec2(px.x, 0.0)).rgb +
			texture(screen_texture, uv - vec2(px.x, 0.0)).rgb +
			texture(screen_texture, uv + vec2(0.0, px.y)).rgb +
			texture(screen_texture, uv - vec2(0.0, px.y)).rgb
		) * 0.25;
		// 轻微 Unsharp Mask 让线条与刀光边缘极其干脆利落
		vec3 sharp = clamp(c + (c - blur) * 0.48, 0.0, 2.5);
		// 提升暗部纯净度与红/冷对比
		float lum = dot(sharp, vec3(0.299, 0.587, 0.114));
		vec3 col = mix(vec3(lum), sharp, 1.14);
		col = pow(max(col, vec3(0.0)), vec3(1.04)) * 1.06;
		float vig = smoothstep(0.95, 0.35, length((uv - 0.5) * vec2(1.25, 1.0)));
		COLOR = vec4(col * mix(0.84, 1.0, vig), 1.0);
	} else if (style_mode == 2) {
		// 2. 水墨版画（赤墨绘卷）：宣纸纤维颗粒 + 边缘水墨重勾 + 温润暗褐墨调 + 朱红保留
		vec2 px = SCREEN_PIXEL_SIZE * 1.35;
		vec3 c = texture(screen_texture, uv).rgb;
		vec3 c_r = texture(screen_texture, uv + vec2(px.x, 0.0)).rgb;
		vec3 c_l = texture(screen_texture, uv - vec2(px.x, 0.0)).rgb;
		vec3 c_d = texture(screen_texture, uv + vec2(0.0, px.y)).rgb;
		vec3 c_u = texture(screen_texture, uv - vec2(0.0, px.y)).rgb;
		float gx = length(c_r - c_l);
		float gy = length(c_d - c_u);
		float edge = smoothstep(0.11, 0.32, sqrt(gx * gx + gy * gy));

		float lum = dot(c, vec3(0.299, 0.587, 0.114));
		float redness = clamp((c.r - max(c.g, c.b)) * 2.2, 0.0, 1.0);

		// 轻微水墨色阶收拢 + 宣纸细纹理
		vec2 paper_uv = uv * vec2(320.0, 180.0);
		float grain = value_noise(paper_uv) * 0.65 + value_noise(paper_uv * 2.7 + 11.3) * 0.35;
		vec3 ink_tint = mix(vec3(0.055, 0.048, 0.052), vec3(0.92, 0.86, 0.78), smoothstep(0.04, 0.92, lum));
		vec3 col = mix(ink_tint, c * vec3(1.06, 0.96, 0.90), clamp(0.45 + redness * 0.55, 0.0, 1.0));
		// 叠加宣纸颗粒与黑墨边缘强化
		col *= mix(0.91, 1.07, grain);
		col = mix(col, vec3(0.02, 0.015, 0.018), edge * (0.58 - redness * 0.35));
		float vig = smoothstep(1.0, 0.32, length((uv - 0.5) * vec2(1.3, 1.05)));
		COLOR = vec4(col * mix(0.72, 1.0, vig), 1.0);
	} else if (style_mode == 3) {
		// 3. 复古高清像素（亵渎/死亡细胞风）：3px 颗粒像素化网格 + 16色阶量化 + 微弱扫描线质感
		vec2 grid = vec2(640.0, 360.0);
		vec2 puv = (floor(uv * grid) + 0.5) / grid;
		vec3 c = texture(screen_texture, puv).rgb;
		// 保留红色高光不被量化拍死
		float redness = clamp((c.r - max(c.g, c.b)) * 2.0, 0.0, 1.0);
		vec3 quant = floor(c * 14.0 + 0.5) / 14.0;
		vec3 col = mix(quant, c, redness * 0.45);
		// 高对比哥特调色（压暗深蓝阴影，提亮猩红锋芒）
		col = pow(max(col, vec3(0.0)), vec3(1.08)) * 1.12;
		float scan = 0.965 + 0.035 * sin(uv.y * 360.0 * 3.14159);
		COLOR = vec4(col * scan, 1.0);
	} else if (style_mode == 4) {
		// 4. 绯月哥特油画（终焉的莉莉深沉电影风）：冷银月光暗调 + 丝滑电影级暗角 + 猩红提纯 + 细微胶片颗粒
		vec3 c = texture(screen_texture, uv).rgb;
		float lum = dot(c, vec3(0.299, 0.587, 0.114));
		float redness = clamp((c.r - max(c.g, c.b)) * 2.0, 0.0, 1.0);
		// 阴影偏冷青紫，高光偏银白月光
		vec3 shadow_col = c * vec3(0.84, 0.90, 1.08);
		vec3 hi_col = c * vec3(1.04, 1.03, 1.08);
		vec3 col = mix(shadow_col, hi_col, smoothstep(0.12, 0.72, lum));
		// 压低中灰饱和度，只让猩红披风与血红刀光高贵突出
		float new_lum = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(vec3(new_lum), col, mix(0.72, 1.32, redness));
		// 电影胶片微粒 + 柔暗角
		float film = (hash12(floor(uv * vec2(960.0, 540.0))) - 0.5) * 0.035;
		float vig = smoothstep(1.05, 0.28, length((uv - 0.5) * vec2(1.28, 1.05)));
		COLOR = vec4(max(col * mix(0.68, 1.04, vig) + film, vec3(0.0)), 1.0);
	} else {
		// 5. 黑白血刃（罪恶之城 / 极简暗黑漫画风）：高对比纯黑白漫画网点 + 100% 留红（红帽+红披风+猩红刀光）！
		vec2 px = SCREEN_PIXEL_SIZE * 1.4;
		vec3 c = texture(screen_texture, uv).rgb;
		vec3 c_r = texture(screen_texture, uv + vec2(px.x, 0.0)).rgb;
		vec3 c_d = texture(screen_texture, uv + vec2(0.0, px.y)).rgb;
		float edge = smoothstep(0.10, 0.28, length(c - c_r) + length(c - c_d));

		float lum = dot(c, vec3(0.299, 0.587, 0.114));
		float redness = smoothstep(0.06, 0.24, c.r - max(c.g, c.b) * 1.08);

		// 漫画斜向网点（Halftone Dots）只出现在中灰阴影区，极具视觉冲击！
		vec2 rot_p = mat2(vec2(0.707, -0.707), vec2(0.707, 0.707)) * (uv * vec2(420.0, 236.0));
		float dot_pat = sin(rot_p.x) * sin(rot_p.y);
		float bw = smoothstep(0.08, 0.66, lum);
		float halftone = step(0.18, bw + dot_pat * 0.16);
		vec3 manga_bw = mix(vec3(0.035, 0.038, 0.048), vec3(0.90, 0.91, 0.94), mix(bw, halftone, 0.34));
		manga_bw = mix(manga_bw, vec3(0.01, 0.01, 0.015), edge * 0.65);

		// 猩红部分高饱和度炸裂保留！
		vec3 pure_red = vec3(max(c.r * 1.28, 0.12), c.g * 0.42, c.b * 0.46);
		vec3 col = mix(manga_bw, pure_red, redness);
		float vig = smoothstep(1.02, 0.32, length((uv - 0.5) * vec2(1.25, 1.0)));
		COLOR = vec4(col * mix(0.72, 1.0, vig), 1.0);
	}
}
