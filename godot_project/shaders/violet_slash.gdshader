shader_type canvas_item;
render_mode unshaded;

uniform float sweep : hint_range(0.0, 1.0) = 1.0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;

float grain(vec2 p) {
	return fract(sin(dot(floor(p), vec2(41.7, 193.1))) * 15193.9);
}

void fragment() {
	float s = UV.x;
	float p = progress;
	float head = 0.75 * sweep + 0.96 * p;
	float width = pow(max(0.0, sin(3.14159 * s)), 0.64);
	width *= 1.0 - smoothstep(head - 0.18, head + 0.01, s);
	float y = (1.0 - UV.y) / max(width, 0.02);
	float n = grain(vec2(s * 75.0 - 21.0 * p, y * 16.0));
	float brush = grain(vec2(s * 28.0 - p * 13.0, y * 36.0));
	float sweep_mask = smoothstep(p * 1.13 - 0.14, p * 1.13 + 0.04, s)
		* (1.0 - smoothstep(head - 0.09, head, s));
	float ember = smoothstep(0.03, 0.54, s);
	vec3 hot = mix(vec3(0.63, 0.38, 1.0), vec3(1.0, 0.29, 0.15), ember);
	vec3 ink = mix(vec3(0.23, 0.025, 0.43), vec3(0.63, 0.01, 0.28), ember);
	float split = smoothstep(0.23, 0.73, y + n * 0.23 + brush * 0.12);
	vec3 col = mix(hot, ink, split);
	col = mix(col, vec3(1.45, 1.14, 0.94), 1.0 - smoothstep(0.045, 0.18, y));
	float fade = smoothstep(0.32, 0.81, p);
	col = mix(col, vec3(0.39, 0.005, 0.065), fade);
	float alpha = (1.0 - smoothstep(0.52, 0.97, y + (n + brush - 0.8) * 0.37))
		* sweep_mask * (1.0 - smoothstep(0.39, 0.95, p));
	COLOR = vec4(col, alpha * smoothstep(0.0, 0.04, width));
}
