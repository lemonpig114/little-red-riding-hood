shader_type canvas_item;
render_mode unshaded;

// 剑身显现 / 消散时的局部空间折射扭曲涟漪 Shader
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float is_summon : hint_range(0.0, 1.0) = 1.0; // 1 = 向内汇聚扭曲, 0 = 向外扩散消散扭曲
uniform float distort_strength : hint_range(0.0, 0.05) = 0.022;

void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	float dist = length(centered);
	if (dist >= 1.0) {
		discard;
	}

	// 显现时空间向内收缩凝结，消散时空间向外涟漪散开
	float radius = is_summon > 0.5 ? mix(0.86, 0.14, pow(progress, 0.65)) : mix(0.16, 0.90, pow(progress, 0.60));
	float ring = exp(-pow((dist - radius) * 4.2, 2.0));
	float ripple = sin((dist - radius) * 18.0) * ring;

	float edge_mask = smoothstep(1.0, 0.32, dist);
	float time_fade = pow(clamp(1.0 - progress, 0.0, 1.0), 1.45);
	float strength = edge_mask * time_fade;

	vec2 dir = dist > 0.001 ? (centered / dist) : vec2(1.0, 0.0);
	vec2 uv_off = dir * ripple * distort_strength * strength;
	vec2 sample_uv = clamp(SCREEN_UV + uv_off, vec2(0.002), vec2(0.998));
	vec3 warped = texture(screen_texture, sample_uv).rgb;

	// 极淡灰白空间折射微光（克制高级，绝不晃眼）
	warped += vec3(0.14, 0.15, 0.18) * ring * strength * 0.38;

	float out_alpha = clamp(strength * (0.45 + ring * 1.15), 0.0, 1.0);
	COLOR = vec4(warped, out_alpha);
}
