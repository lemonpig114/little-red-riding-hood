shader_type canvas_item;
render_mode unshaded;

// 随时间平滑减淡的《终焉的莉莉》式剑风空气折射/屏幕扭曲 Shader
// 搭配 COPY_MODE_VIEWPORT 的 BackBufferCopy：挥剑瞬间明显撕开空间涟漪，随后随时间柔和扩散减淡归零！
uniform sampler2D screen_texture : hint_screen_texture, filter_linear, repeat_disable;
uniform float sweep : hint_range(0.0, 1.0) = 1.0;
uniform float tip = -1.0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float sweep_dir = 1.0;
uniform float distort_strength : hint_range(0.0, 0.08) = 0.038;

void fragment() {
	float s = sweep_dir >= 0.0 ? UV.x : (1.0 - UV.x);
	float y = UV.y;

	// 波纹随时间向外缓缓扩散、频率略放缓，模拟空气震荡逐渐平息的余韵
	float spread_p = pow(progress, 0.62);
	float wave_pos = mix(0.22, 0.92, spread_p);
	float band = exp(-pow((y - wave_pos) * mix(4.2, 2.2, progress), 2.0));
	float ripple = sin((y - wave_pos) * 16.0) * band + sin((y - progress * 1.15) * 9.5) * 0.42 * (1.0 - progress * 0.5);

	float edge_fade = sin(clamp(y, 0.0, 1.0) * 3.14159265) * pow(max(0.0, sin(clamp(s, 0.0, 1.0) * 3.14159265)), 0.55);
	// 明显的随时间连续减淡曲线：起手瞬发强劲扭动 -> 中后段柔和平滑消退至 0！
	float time_fade = pow(clamp(1.0 - progress, 0.0, 1.0), 1.80);
	float front = tip < 0.0 ? 0.68 * sweep + progress * 1.55 : tip;
	float reveal = 1.0 - smoothstep(front - 0.19, front, s);
	float strength = edge_fade * time_fade * reveal * sweep;

	// 色散仅在弓形波峰附近分离，左右挥剑都沿网格外法线折射。
	vec2 normal = normalize(vec2(dFdx(y), dFdy(y)) + vec2(1e-8));
	vec2 pixel_dir = normal * SCREEN_PIXEL_SIZE / SCREEN_PIXEL_SIZE.y;
	float crest = strength * (0.25 + 0.75 * band);
	vec2 sample_uv = SCREEN_UV + pixel_dir * (ripple + 0.48 * band) * distort_strength * strength;
	vec2 dispersion = pixel_dir * distort_strength * 0.064 * crest;
	vec3 warped = vec3(
		texture(screen_texture, sample_uv + dispersion).r,
		texture(screen_texture, sample_uv).g,
		texture(screen_texture, sample_uv - dispersion).b
	);
	// 波峰一缕极淡冷白空气折射微光，随时间柔和熄灭
	warped += vec3(0.20, 0.23, 0.28) * band * strength * 0.30;

	float out_alpha = clamp(strength * (0.72 + abs(ripple) * 0.85), 0.0, 0.96);
	COLOR = vec4(warped, out_alpha);
}
