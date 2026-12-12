shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float intensity : hint_range(0.0, 2.0) = 1.0;
uniform vec4 tint : source_color = vec4(0.48, 0.69, 0.94, 1.0);
uniform float floor_y = 180.0;
varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float falloff(float x) {
	return exp2(-x * x);
}

void fragment() {
	float h = floor_y - world_pos.y;
	// Moonlight falls through the gaps between the pillars.
	float x = world_pos.x - 0.42 * h;
	float d = mod(x + 540.0, 1080.0) - 540.0;
	float shafts = 0.095 * falloff(d / 155.0)
		+ 0.038 * falloff((d - 145.0) / 36.0)
		+ 0.028 * falloff((d + 265.0) / 58.0);
	float sky = smoothstep(-5.0, 770.0, h);
	float mist = 0.058 * falloff((h - 90.0) / 170.0);
	float light = (shafts * (0.55 + sky) + mist + 0.035 * sky)
		* smoothstep(-16.0, 4.0, h);
	light += falloff(d / 215.0) * (0.13 * falloff((h + 6.0) / 13.0)
		+ 0.056 * falloff(h / 68.0));
	float edge = min(UV.x, 1.0 - UV.x);
	light *= smoothstep(0.0, 0.065, edge) * smoothstep(0.0, 0.22, UV.y);
	COLOR = vec4(tint.rgb, light * intensity * tint.a);
}
