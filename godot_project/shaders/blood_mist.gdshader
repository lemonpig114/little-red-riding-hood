shader_type canvas_item;
render_mode unshaded;

// 《终焉的莉莉》式柔边丝缕血雾 / 污秽烟缕 / 尘烟 Shader：
// - 专配纯白柔边烟雾贴图（blood_mist_0..5.png）
// - 实时低频流体 UV 轻度卷曲，让烟丝自然呼吸流动
// - 随 v_modulate.a 衰减时由多频 fBm 噪波从外围薄烟丝先侵蚀化开，绝不出现“硬贴纸淡出”感
// - 浓密烟芯略压沉郁、外缘轻缕微透，自带暗黑童话水墨双色层次
uniform float flow_speed = 0.42;
uniform float flow_time = -1.0;
uniform float floor_y = 1e6;
varying float mist_y;
uniform float flow_amp = 0.036;
uniform float core_darken = 0.46;
uniform float erosion_strength = 0.34;
varying vec4 v_modulate;

float mist_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float mist_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mist_hash(i);
	float b = mist_hash(i + vec2(1.0, 0.0));
	float c = mist_hash(i + vec2(0.0, 1.0));
	float d = mist_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float mist_fbm(vec2 p) {
	float v = 0.0;
	v += 0.58 * mist_noise(p);
	v += 0.29 * mist_noise(p * 2.07 + vec2(13.4, 7.1));
	v += 0.13 * mist_noise(p * 4.19 - vec2(5.2, 19.8));
	return v;
}

void vertex() {
	v_modulate = COLOR;
	mist_y = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).y;
}

void fragment() {
	float t = (flow_time < 0.0 ? TIME : flow_time) * flow_speed;
	vec2 n_uv = UV * 3.2;
	float fx = mist_fbm(n_uv + vec2(t, -t * 0.55)) - 0.5;
	float fy = mist_fbm(n_uv + vec2(-t * 0.65, t * 0.85) + vec2(9.3, 4.7)) - 0.5;
	vec2 warped_uv = clamp(UV + vec2(fx, fy) * flow_amp, vec2(0.002), vec2(0.998));

	float base_a = texture(TEXTURE, warped_uv).a;
	if (base_a <= 0.008) {
		discard;
	}

	// 外框安全羽化，确保 UV 扰动永远不出现矩形硬边
	vec2 edge = min(UV, 1.0 - UV);
	float border_fade = smoothstep(0.0, 0.08, min(edge.x, edge.y));
	base_a *= border_fade;

	// 随透明度下降，外围薄烟被噪波丝丝缕缕地吹散侵蚀
	float er_n = mist_fbm(UV * 4.6 + vec2(t * 0.9, -t * 0.6));
	float fade_inv = 1.0 - clamp(v_modulate.a * 1.35, 0.0, 1.0);
	float er_cut = fade_inv * erosion_strength;
	float wispy_a = smoothstep(er_cut, er_cut + 0.52, base_a * (0.74 + 0.52 * er_n));
	float final_a = mix(base_a, wispy_a, 0.72) * v_modulate.a;
	if (final_a <= 0.005) {
		discard;
	}

	// 浓密烟芯略沉郁，外围细丝略清透提亮
	vec3 base_col = v_modulate.rgb;
	vec3 core_col = base_col * vec3(0.46, 0.34, 0.42);
	vec3 wisp_col = base_col * vec3(1.16, 1.04, 1.04);
	vec3 col = mix(wisp_col, core_col, smoothstep(0.24, 0.84, base_a) * core_darken);

	COLOR = vec4(col, final_a * (1.0 - smoothstep(floor_y-22.0,floor_y,mist_y)));
}
