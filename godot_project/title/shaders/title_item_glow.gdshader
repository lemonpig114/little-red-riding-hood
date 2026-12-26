shader_type canvas_item;
// Soft horizontal warm-white aura behind the selected menu item (no border, no box, no icon).
// Gently contracts inward on confirm during the 0.0 - 0.4s blowout lead-in.

render_mode blend_add;

uniform float strength = 0.0;
uniform float contract = 0.0; // 0 = normal idle glow, 1 = softly drawn inward on confirm

void fragment() {
	if (strength <= 0.001) {
		discard;
	}
	vec2 p = (UV - vec2(0.5, 0.5)) * 2.0;
	// Shrink horizontal & vertical spread gently as confirm contracts
	float sx = mix(1.0, 0.56, contract);
	float sy = mix(1.0, 0.72, contract);
	vec2 q = p / vec2(sx, sy);
	float r2 = dot(q, q);
	float soft_outer = exp(-r2 * 2.85) * 0.14;
	float soft_core = exp(-dot(q * vec2(1.35, 2.05), q * vec2(1.35, 2.05)) * 3.1) * 0.13;
	float fade = 1.0 - smoothstep(0.62, 1.0, length(p));
	vec3 col = vec3(1.00, 0.85, 0.64) * (soft_outer + soft_core) * fade * strength;
	COLOR = vec4(col, 1.0);
}
