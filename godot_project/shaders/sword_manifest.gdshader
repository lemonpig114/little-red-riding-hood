shader_type canvas_item;
render_mode unshaded;

// 剑身粒子凝结/溶解显隐 Shader（支持从剑柄向剑尖凝结、从剑尖向剑柄化作灰白尘雾消散）
// UV.y: 0.0 = 剑尖, 1.0 = 剑柄末端
uniform float manifest : hint_range(0.0, 1.0) = 0.0;
uniform float is_dissolving : hint_range(0.0, 1.0) = 0.0; // 0 = 显现(柄->尖), 1 = 消散(尖->柄)
uniform int style_mode = 0;

varying vec4 v_modulate;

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

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.01 || manifest <= 0.001) {
		discard;
	}

	// 细腻丝缕噪波：让显形与消散边缘呈飘渺灰白尘丝状，而非生硬水平切线
	float n = noise(vec2(UV.x * 10.0, UV.y * 22.0 + TIME * 2.5)) * 0.65
		+ noise(vec2(UV.x * 24.0, UV.y * 48.0 - TIME * 4.0)) * 0.35;

	// 显现与消散都采用 1.0 - UV.y：manifest 增大时从柄(1)长向尖(0)，减小时从尖(0)退回柄(1)
	float dir_coord = 1.0 - UV.y;
	float threshold = mix(-0.18, 1.22, manifest);
	float edge_val = dir_coord + (n - 0.5) * 0.24;

	float mask = 1.0 - smoothstep(threshold - 0.14, threshold + 0.03, edge_val);
	if (mask <= 0.005) {
		discard;
	}

	// 显隐过渡边缘的克制白带灰冷光尘带（低亮度不刺眼）
	float active_trans = smoothstep(0.0, 0.12, manifest) * (1.0 - smoothstep(0.88, 1.0, manifest));
	float rim = smoothstep(threshold - 0.22, threshold - 0.04, edge_val) * mask * active_trans;

	vec3 base_col = tex.rgb * v_modulate.rgb;
	vec3 dust_col = mix(vec3(0.68, 0.71, 0.76), vec3(0.86, 0.88, 0.92), n);
	vec3 final_col = mix(base_col, dust_col, clamp(rim * 0.92 + is_dissolving * (1.0 - manifest) * 0.35, 0.0, 1.0));

	COLOR = vec4(final_col, tex.a * v_modulate.a * mask);
}
