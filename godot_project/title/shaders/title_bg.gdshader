shader_type canvas_item;
// Deep indigo-black watercolor void background (#050410) with fixed non-swimming paper tooth
// and ultra-restrained ambient warm scatter ONLY when the candle is lit.

uniform sampler2D paper_tex : repeat_enable, filter_linear_mipmap;
uniform vec2 light_pos = vec2(1294.0, 566.0);
uniform float light_intensity = 1.0;
uniform float light_radius_scale = 1.0;
uniform float ember_glow = 0.0;
uniform vec2 stage_size = vec2(1920.0, 1080.0);

void fragment() {
	vec2 stage_px = UV * stage_size;
	// Exact reference dark indigo-black void RGB(5, 4, 16)
	vec3 void_col = vec3(0.0196, 0.0157, 0.0627);

	// World-locked watercolor paper grain (fixed to stage coords, never swims!)
	vec3 paper = texture(paper_tex, stage_px / 512.0).rgb;
	float tooth = (paper.r - 0.5) * 0.012 + (paper.g - 0.5) * 0.010;

	// Very faint atmospheric warm air scatter behind flame (only when flame is burning)
	vec2 d = (stage_px - light_pos) / vec2(520.0 * max(light_radius_scale, 0.2), 360.0 * max(light_radius_scale, 0.2));
	float r2 = dot(d, d);
	float air_glow = exp(-r2 * 2.4) * 0.055 * light_intensity;
	vec3 warm_air = vec3(0.75, 0.42, 0.18) * air_glow * (1.0 + (paper.g - 0.5) * 0.35);

	// Tiny ember haze near wick only while ember glows
	float ed = length(stage_px - vec2(light_pos.x, light_pos.y + 34.0)) / 90.0;
	vec3 ember_air = vec3(0.45, 0.10, 0.03) * exp(-ed * ed * 2.5) * 0.03 * ember_glow;

	// When light_intensity == 0 and ember_glow == 0 -> strictly deep dark indigo void
	float active = clamp(light_intensity + ember_glow, 0.0, 1.0);
	vec3 col = void_col + vec3(tooth * active) + warm_air + ember_air;
	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}
