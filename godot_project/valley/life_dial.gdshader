shader_type canvas_item;
render_mode unshaded;

uniform sampler2D paper : repeat_enable, filter_linear;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	// Pigment follows the drawing, even on a loose petal. Do not sample the scene.
	float fibre = texture(paper, UV * vec2(1.35, 0.675)).r - 0.5;
	float wash = texture(paper, UV * vec2(0.29, 0.145) + 0.37).r - 0.5;
	vec2 bleed = vec2(fibre + wash, fibre - wash) * TEXTURE_PIXEL_SIZE * 2.2;
	vec4 paint = texture(TEXTURE, UV + bleed);
	paint.rgb *= 1.0 + fibre * 0.23 + wash * 0.17;
	paint.a *= clamp(1.0 + fibre * 0.29 + wash * 0.4, 0.65, 1.0);
	COLOR = tint * paint;
}
