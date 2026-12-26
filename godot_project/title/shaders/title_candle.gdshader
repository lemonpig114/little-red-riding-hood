shader_type canvas_item;
// Ivory candle body & charred wick shader.
// Features physically causal top-down wax subsurface scattering (SSS), directional drip relief,
// horizontal warmth shift tracking live flame bend, and brief dark-red wick ember after snap-out.

uniform sampler2D maps_tex : filter_linear_mipmap;
uniform sampler2D paper_tex : repeat_enable, filter_linear_mipmap;
uniform vec2 sprite_origin = vec2(1271.0, 597.0);
uniform vec2 sprite_size = vec2(43.0, 173.0);
uniform vec2 light_pos = vec2(1294.0, 566.0);
uniform float light_intensity = 1.0;
uniform float light_radius_scale = 1.0;
uniform float ember_glow = 0.0;

const vec3 VOID_COL = vec3(0.0196, 0.0157, 0.0627);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.01) {
		discard;
	}
	vec2 stage_px = sprite_origin + UV * sprite_size;
	vec4 maps = texture(maps_tex, UV);
	vec3 paper = texture(paper_tex, stage_px / 512.0).rgb;

	vec3 albedo = tex.rgb;
	float nx = (maps.r - 0.5) * 2.0;
	float sss_mask = maps.g;
	float ember_mask = maps.b;

	vec3 N = normalize(vec3(nx, 0.22, sqrt(max(0.08, 1.0 - nx * nx * 0.85))));
	vec2 to_light = light_pos - stage_px;
	vec3 L = normalize(vec3(to_light.x, -to_light.y, 48.0));
	float dist = length(to_light);

	// Distance falloff down the wax shaft
	float shaft_atten = 1.0 / (1.0 + pow(dist / (230.0 * max(light_radius_scale, 0.35)), 1.35));

	// Directional cylinder wrap lighting (tracks flame leaning left/right during draft!)
	float ndotl = clamp(dot(N, L) * 0.58 + 0.42, 0.0, 1.0);
	float rim_shift = clamp(to_light.x / 55.0, -1.0, 1.0);
	float side_lit = clamp(1.0 + nx * rim_shift * 0.42, 0.52, 1.35);

	// Warm translucent wax subsurface scattering near the melted crown
	float sss_strength = sss_mask * light_intensity * clamp(0.88 + 0.22 * side_lit, 0.5, 1.25);
	vec3 sss_col = vec3(1.12, 0.72, 0.34) * sss_strength * 0.56;

	// Subtle cool-warm watercolor paper grain (fixed to stage)
	float pigment = 1.0 + (paper.r - 0.5) * 0.08;

	// Warm ivory direct lighting down shaft (keep lower shaft warm ivory-cream matching reference!)
	vec3 direct = albedo * vec3(1.18, 0.96, 0.72) * (0.28 + 0.72 * ndotl) * side_lit * (0.34 + 0.66 * shaft_atten) * light_intensity * 1.05 * pigment;
	// Subtle warm bounce from ceramic saucer at bottom of shaft
	float foot_bounce = smoothstep(0.68, 0.98, UV.y) * 0.20 * light_intensity;
	vec3 bounce = albedo * vec3(1.10, 0.78, 0.44) * foot_bounce;

	// Brief dark-red glowing wick ember right after flame extinguishes
	vec3 ember_core = vec3(1.15, 0.22, 0.04) * ember_mask * ember_glow * 1.15;
	// Tiny faint ember warmth on the very rim of melted wax next to wick
	vec3 ember_wax = albedo * vec3(0.75, 0.18, 0.05) * pow(sss_mask, 3.0) * ember_glow * 0.22;

	// When light_intensity == 0 and ember_glow == 0 -> melts cleanly into dark indigo void!
	vec3 col = VOID_COL + direct + sss_col + bounce + ember_core + ember_wax;
	COLOR = vec4(col, tex.a);
}
