shader_type canvas_item;

// 角色部件通用风格化 Shader（用于躯干/头/手臂/靴子/匕首等刚体 Sprite2D）
// 与 wind_sway.gdshader 共享同一套 0..5 风格模式，实现角色全身风格化 100% 同步！
uniform int style_mode = 0;
// 脸部贴片（眨眼/闭眼）关闭外描边，避免切到赛璐璐/水墨滤镜时在脸颊上描出补丁边框！
uniform float outline_strength : hint_range(0.0, 1.0) = 1.0;

varying vec4 v_modulate;

void vertex() {
	// 保存节点自身的 modulate（如双匕首蓄力红光），避免在 fragment 里误乘已含贴图颜色的内置 COLOR！
	v_modulate = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a <= 0.01) {
		discard;
	}
	vec3 col = tex.rgb;
	float a = tex.a;

	if (style_mode == 1) {
		// 1. 赛璐璐硬边（九日/苍翼风）：3~4阶清晰卡通色阶 + 干脆深棕黑轮廓描边
		vec2 px = TEXTURE_PIXEL_SIZE * 2.2;
		float min_a = min(
			min(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
			min(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a)
		);
		float outline = smoothstep(0.15, 0.65, a - min_a) * outline_strength;
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		float stepped_lum = floor(lum * 5.0 + 0.35) / 5.0;
		vec3 cel = col * (max(stepped_lum, 0.06) / max(lum, 0.06));
		col = mix(col, cel, 0.62);
		col = mix(col, vec3(0.06, 0.04, 0.05), outline * 0.82);
	} else if (style_mode == 2) {
		// 2. 水墨版画：加重黑墨粗描边 + 纸本暖灰高对比
		vec2 px = TEXTURE_PIXEL_SIZE * 3.0;
		float min_a = min(
			min(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
			min(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a)
		);
		float outline = smoothstep(0.10, 0.55, a - min_a) * outline_strength;
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		float redness = clamp((col.r - max(col.g, col.b)) * 2.4, 0.0, 1.0);
		vec3 mono = mix(vec3(0.07, 0.06, 0.06), vec3(0.95, 0.90, 0.82), smoothstep(0.08, 0.85, lum));
		col = mix(mono, col * vec3(1.12, 0.92, 0.88), clamp(0.30 + redness * 0.70, 0.0, 1.0));
		col = mix(col, vec3(0.02, 0.015, 0.018), outline * 0.92);
	} else if (style_mode == 3) {
		// 3. 复古像素风：硬切边缘 + 角色色板提亮反差
		vec2 px = TEXTURE_PIXEL_SIZE * 2.0;
		float min_a = min(
			min(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
			min(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a)
		);
		float outline = step(0.35, a - min_a) * outline_strength;
		col = floor(col * 9.0 + 0.5) / 9.0;
		col = mix(col * 1.08, vec3(0.04, 0.03, 0.05), outline * 0.85);
	} else if (style_mode == 4) {
		// 4. 绯月哥特油画：右上月光银蓝边缘受光（Rim Light）！让深色背景中的角色立体感瞬间拉满！
		vec2 px = TEXTURE_PIXEL_SIZE * 4.5;
		float a_top_right = texture(TEXTURE, UV + vec2(px.x, -px.y)).a;
		float rim = smoothstep(0.12, 0.65, a - a_top_right) * outline_strength;
		col *= vec3(0.92, 0.94, 1.04);
		col += vec3(0.42, 0.52, 0.78) * rim * 0.68;
	} else if (style_mode == 5) {
		// 5. 黑白血刃漫画：硬黑描边 + 高反差黑白 + 仅红兜帽/红饰物炸裂保红！
		vec2 px = TEXTURE_PIXEL_SIZE * 2.8;
		float min_a = min(
			min(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
			min(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a)
		);
		float outline = smoothstep(0.12, 0.55, a - min_a) * outline_strength;
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		float redness = smoothstep(0.07, 0.22, col.r - max(col.g, col.b) * 1.08);
		vec3 bw = vec3(smoothstep(0.10, 0.78, lum));
		vec3 red_pop = vec3(col.r * 1.35, col.g * 0.35, col.b * 0.38);
		col = mix(bw, red_pop, redness);
		col = mix(col, vec3(0.015, 0.015, 0.02), outline * 0.90);
	}

	COLOR = vec4(col, a) * v_modulate;
}
