shader_type canvas_item;
render_mode unshaded;

// 每滴的红色浓度、拉伸量和纹理种子由顶点颜色传入。
float grain_hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(grain_hash(i), grain_hash(i + vec2(1, 0)), f.x),
		mix(grain_hash(i + vec2(0, 1)), grain_hash(i + vec2(1)), f.x), f.y);
}

void fragment() {
	float stretch = COLOR.g;
	float seed = COLOR.b;
	vec2 p = UV;
	float back = max(-p.x, 0.0) / (1.0 + 3.2 * stretch);
	// 柔和的圆头逐渐收成偏锋，尾巴的弧度因滴而异。
	p.y += (seed - 0.5) * stretch * back * back * 0.78;
	p.y /= (1.0 - 0.22 * stretch) * (1.0 - 0.75 * stretch * smoothstep(0.0, 1.0, back));
	p.x = max(0.0, p.x) - back * (1.0 + stretch * (1.0 - back) * 0.53);
	vec2 paper = p + vec2(17.0, 29.0) * seed;
	float wash = grain(paper * 3.5) - 0.5;
	float fiber = grain(paper * vec2(9.0, 22.0)) - 0.5;
	float d = length(p);
	float aa = clamp(fwidth(d) * 0.55, 0.012, 0.8);
	float detail = 1.0 - smoothstep(0.06, 0.32, aa);
	d += wash * 0.105 + fiber * 0.045 * detail;
	aa = min(aa, 0.5);
	float core = 1.0 - smoothstep(0.94 - aa, 1.02 + aa, d);
	float bleed = 1.0 - smoothstep(0.89, 1.22 + wash * 0.24, d);
	float rim = smoothstep(0.55, 0.95, d + wash * 0.18);
	float light = 1.0 - smoothstep(0.08, 0.58, length(p - vec2(0.26, -0.29)) + wash * 0.22);
	vec3 pigment = vec3(COLOR.r, 0.022, 0.085) * (1.08 + wash * 0.38 + fiber * detail * 0.32);
	pigment = mix(pigment, vec3(0.19, 0.009, 0.04), rim * 0.72);
	pigment += vec3(0.23, 0.064, 0.045) * light;
	float opacity = mix(1.0, 0.72, min(back, 1.0) * stretch);
	COLOR = vec4(pigment, COLOR.a * opacity * mix(core, bleed, 0.22));
}
