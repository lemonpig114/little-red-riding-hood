shader_type canvas_item;
render_mode unshaded;

// 克制通透暗红快速消散月牙剑光 Shader
// 特性：中心透明度明显降低（空灵透底不糊画面）、外刃精致暗红锋线、快速干脆收锋消散！
// UV.x: 0 = 挥砍起端(尾), 1 = 挥砍锋尖(头)
// UV.y: 0 = 弧线内侧, 1 = 弧线外侧(锋刃)
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float sweep_dir = 1.0;
uniform vec4 edge_color : source_color = vec4(0.95, 0.22, 0.28, 1.0);   // 精致外锋淡亮绯红（克制不过曝）
uniform vec4 body_color : source_color = vec4(0.56, 0.045, 0.085, 1.0); // 优雅冷暗红主弧
uniform vec4 inner_color : source_color = vec4(0.24, 0.015, 0.04, 1.0); // 内缘暗酒红薄影
uniform float opacity_scale : hint_range(0.2, 1.2) = 0.78;

void fragment() {
	float s = sweep_dir >= 0.0 ? UV.x : (1.0 - UV.x);
	float y = UV.y;

	// 快速扫出 + 迅速收尾（绝不拖泥带水）
	float head_reach = clamp(0.74 + progress * 1.95, 0.0, 1.05);
	float tail_sweep = pow(clamp((progress - 0.08) / 0.92, 0.0, 1.0), 1.02);

	float head_mask = 1.0 - smoothstep(head_reach - 0.05, head_reach + 0.015, s);
	float tail_mask = smoothstep(tail_sweep - 0.05, tail_sweep + 0.03, s);

	// 利落弯月宽度包络：随着 progress 快速从内向外削薄消散
	float tip_taper = pow(max(1.0 - smoothstep(0.54, 1.0, s), 0.0001), 0.58);
	float tail_taper = pow(smoothstep(0.0, 0.42, s), 0.80);
	float base_width = clamp(tail_taper * tip_taper, 0.0, 1.0);
	float shrink = mix(1.0, 0.18, smoothstep(0.12, 0.95, progress));
	float crescent_w = base_width * shrink;

	float inner_edge = 1.0 - crescent_w;
	float body = smoothstep(inner_edge - 0.04, inner_edge + 0.05, y) * (1.0 - smoothstep(0.955, 0.998, y));

	// 关键美学：沿宽度方向在弧线「中心区域」大幅降低透明度（空心薄纱质感，绝不浓厚糊屏！）
	float local_y = clamp((y - inner_edge) / max(crescent_w, 0.001), 0.0, 1.0);
	// 外刃(0.80~1.0)最清晰锐利；中腹(0.20~0.72)轻透淡雅；内沿(0.05~0.20)留一丝极淡薄雾边
	float outer_rim_w = smoothstep(0.72, 0.94, local_y);
	float inner_rim_w = smoothstep(0.0, 0.14, local_y) * (1.0 - smoothstep(0.14, 0.36, local_y)) * 0.42;
	float hollow_center = mix(0.16, 0.34, pow(local_y, 1.6));
	float profile_alpha = max(max(hollow_center, inner_rim_w), outer_rim_w * 0.92);

	// 1 道极细的优雅速度切丝，让通透感更灵动
	float fine_cut = (1.0 - smoothstep(0.0, 0.035, abs(local_y - 0.56))) * smoothstep(0.16, 0.35, s) * (1.0 - smoothstep(0.78, 0.94, s));
	profile_alpha *= (1.0 - fine_cut * 0.55);

	float end_mask = smoothstep(0.0, 0.07, s) * (1.0 - smoothstep(0.92, 1.0, s));
	// 更早开始淡出，确保快速消散极其清爽
	float fade = pow(1.0 - smoothstep(0.24, 1.0, progress), 1.25);

	float final_alpha = clamp(body * profile_alpha * head_mask * tail_mask * end_mask * fade * opacity_scale, 0.0, 0.88);

	// 克制暗红配色：内侧极淡暗酒红 -> 外侧沉稳暗猩红 -> 最外刃一线淡亮绯红锋芒
	vec3 col = mix(inner_color.rgb, body_color.rgb, smoothstep(0.12, 0.78, local_y));
	float razor_edge = smoothstep(0.84, 0.96, local_y) * (1.0 - smoothstep(0.25, 0.85, progress));
	col = mix(col, edge_color.rgb, razor_edge * 0.88);

	COLOR = vec4(col, final_alpha);
}
