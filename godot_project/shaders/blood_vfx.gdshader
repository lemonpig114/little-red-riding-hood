shader_type canvas_item;
render_mode unshaded;

// 暗黑童话 2D 血迹 Shader（内置新/旧两套模式实时切换对比）：
// - use_legacy_shader = 0（新版）：保留手绘水彩原生层次与暗墨笔触，收紧外缘锐度、提纯鲜绯红
// - use_legacy_shader = 1（旧版复原）：100% 复原之前的「炭黑 × 深绯红」三阶扁平水墨重映射
uniform int style_mode = 2;
uniform float is_floor_decal = 0.0;
uniform int use_legacy_shader = 0;
uniform float clip_below = 1000000.0;
varying float world_y;
varying vec4 v_modulate;

float ink_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float ink_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = ink_hash(i);
	float b = ink_hash(i + vec2(1.0, 0.0));
	float c = ink_hash(i + vec2(0.0, 1.0));
	float d = ink_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
	v_modulate = COLOR;
}

void fragment() {
	vec2 uv = UV;
	vec4 tex = texture(TEXTURE, uv);
	if (world_y > clip_below || tex.a <= 0.025) {
		discard;
	}

	vec3 col = tex.rgb;
	float a = tex.a;
	float raw_lum = dot(col, vec3(0.299, 0.587, 0.114));
	float grain = ink_noise(uv * 28.0) * 0.65 + ink_noise(uv * 64.0) * 0.35;

	// ==================== 旧版 Shader 原汁原味复原 ====================
	if (use_legacy_shader == 1) {
		if (is_floor_decal > 0.5) {
			float flat_l = clamp(raw_lum * 1.15 + (grain - 0.5) * 0.16, 0.0, 0.72);
			vec3 abyss_umber = vec3(0.045, 0.014, 0.010);
			vec3 dried_rust = vec3(0.30, 0.056, 0.032);
			vec3 edge_ochre = vec3(0.45, 0.092, 0.050);
			col = mix(abyss_umber, dried_rust, smoothstep(0.05, 0.24, flat_l));
			col = mix(col, edge_ochre, smoothstep(0.24, 0.52, flat_l) * 0.55);
			float edge_a = smoothstep(0.05, 0.32, a + (grain - 0.45) * 0.14);
			COLOR = vec4(col * v_modulate.rgb, a * mix(0.78, 1.0, edge_a) * v_modulate.a);
		} else {
			vec3 charcoal_ink = vec3(0.024, 0.005, 0.009);
			vec3 mid_crimson = vec3(0.62, 0.026, 0.040);
			vec3 ender_crimson = vec3(0.86, 0.048, 0.062);
			col = mix(charcoal_ink, mid_crimson, smoothstep(0.04, 0.22, raw_lum));
			col = mix(col, ender_crimson, smoothstep(0.22, 0.50, raw_lum) * 0.78);
			COLOR = vec4(col, a) * v_modulate;
		}
	} else {
		// ==================== 新版沉郁暗红水彩保真 Shader ====================
		float pale = min(col.r, min(col.g, col.b));
		col.g *= mix(1.0, 0.52, smoothstep(0.06, 0.42, pale));
		col.b *= mix(1.0, 0.58, smoothstep(0.06, 0.42, pale));

		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		// 温和压低饱和度，避免发荧光猩红，更贴合《终焉的莉莉》沉郁暗黑童话色调
		col = mix(vec3(lum), col, 1.02);

		if (is_floor_decal > 0.5) {
			col = pow(max(col, vec3(0.0)), vec3(1.04, 1.14, 1.16)) * vec3(0.84, 0.78, 0.80);
			vec3 rust_col = vec3(
				col.r * 0.90 + 0.018,
				col.g * 0.62 + col.r * 0.050,
				col.b * 0.48 + col.r * 0.022
			);
			col = mix(col, rust_col, 0.55);
			col *= (0.92 + 0.14 * grain);
			float edge_a = smoothstep(0.04, 0.28, a + (grain - 0.48) * 0.10);
			COLOR = vec4(col * v_modulate.rgb, a * mix(0.84, 1.0, edge_a) * v_modulate.a);
		} else {
			// 终焉的莉莉式三色限定调色 + 墨线描边 + 噪声侵蚀消散
			// 约定：modulate.g = 1 - 侵蚀度，modulate.b = 核心高光强度，modulate.a = 透明度
			float erode = clamp(1.0 - v_modulate.g, 0.0, 1.0);
			float hot = clamp(v_modulate.b, 0.0, 1.0);

			// 1. 噪声侵蚀：像墨水在纸上被吸干，从稀薄边缘向内蚀穿
			float e_noise = ink_noise(uv * 18.0) * 0.6 + ink_noise(uv * 46.0) * 0.4;
			float density = smoothstep(0.04, 0.6, a);
			float thresh = erode * 1.15;
			float cut = density - thresh * (0.55 + 0.45 * e_noise);
			if (cut <= 0.0) {
				discard;
			}
			float burn = 1.0 - smoothstep(0.0, 0.10, cut); // 侵蚀前沿发暗

			// 2. 墨线描边：检测邻近像素的透明度，轮廓内缘压成近黑暗红
			vec2 px = TEXTURE_PIXEL_SIZE * 2.5;
			float na = min(min(texture(TEXTURE, uv + vec2(px.x, 0.0)).a, texture(TEXTURE, uv - vec2(px.x, 0.0)).a),
				min(texture(TEXTURE, uv + vec2(0.0, px.y)).a, texture(TEXTURE, uv - vec2(0.0, px.y)).a));
			float rim = 1.0 - smoothstep(0.05, 0.35, na);

			// 3. 三色调色：暗红 #2A0408 → 猩红 #C8102E → 粉白高光
			vec3 c_dark = vec3(0.235, 0.009, 0.045);
			vec3 c_crimson = vec3(0.81, 0.039, 0.12);
			vec3 c_hot = vec3(0.92, 0.42, 0.46);
			// 用原图明暗做体积：亮处猩红、暗处与笔触沉入暗红，避免大面积平涂亮色
			float body = smoothstep(0.035, 0.45, raw_lum) * (0.85 + 0.25 * grain);
			col = mix(c_dark, c_crimson, clamp(body, 0.0, 1.0));
			col = mix(col, c_dark, (1.0 - density) * 0.45);
			// 高光只留在最亮的小块核心
			float core = smoothstep(0.92, 1.0, density) * smoothstep(0.26, 0.66, raw_lum);
			col = mix(col, c_hot, core * hot * 0.45);
			col = mix(col, c_dark, max(rim * 0.85, burn * 0.7));

			float out_a = smoothstep(0.0, 0.08, cut) * smoothstep(0.06, 0.48, a) * mix(0.66, 1.0, a);
			COLOR = vec4(col, out_a * v_modulate.a);
		}
	}
}
