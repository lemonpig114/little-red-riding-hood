shader_type canvas_item;
uniform float phase;
uniform float flash;
uniform float ember;
uniform float dissolve;
uniform float stride;
uniform float walking;

void fragment() {
	vec2 uv = UV;
	float t = TIME * 1.75 + phase;
	float hem = smoothstep(0.45, 0.91, uv.y);
	float boot = smoothstep(0.91, 0.96, uv.y);
	float side = sign(uv.x - 0.5);
	uv.x += 0.014 * sin(t + uv.y * 6.0) * hem * (1.0 - boot);
	uv.x -= walking * sin(stride) * (0.027 * hem + 0.063 * side * boot);
	uv.y += walking * max(0.0, cos(stride) * side) * 0.032 * boot;
	uv.y += 0.005 * sin(t) * (1.0 - hem);
	vec4 ink = texture(TEXTURE, uv);
	float grain = fract(sin(dot(floor(uv * vec2(85.,190.)),vec2(73.3,17.7))) * 4395.2);
	float burn = uv.y + 0.14 * grain + 0.045 * sin(uv.x * 32.) - mix(-0.08,1.23,dissolve);
	ink.a *= smoothstep(0.0,0.032,burn);
	float eye = length(vec2((abs(uv.x - 0.5) - 0.054), (uv.y - 0.272) * 2.2));
	ink.rgb += vec3(0.74,0.07,0.035) * exp(-eye * 82.) * (0.86 + 0.14 * sin(t));
	ink.rgb += vec3(0.56,0.07,0.055) * (ember * 0.54 + (1.0 - smoothstep(0.0,0.055,burn)));
	ink.rgb = mix(ink.rgb,vec3(1.,0.93,0.85),flash * (0.24 + ink.g * 0.54));
	COLOR = ink;
}
