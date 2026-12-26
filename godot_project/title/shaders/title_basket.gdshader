shader_type canvas_item;
// Wicker basket + dark red ribbon bow + lace cloth + white flowers shader.
// Candle-facing right side weaves & lace edge catch warm directional candlelight,
// far left backlit side melts seamlessly into dark indigo room void,
// and when the candle shrinks or extinguishes, the basket sinks into darkness first!

uniform sampler2D maps_tex : filter_linear_mipmap;
uniform sampler2D paper_tex : repeat_enable, filter_linear_mipmap;
uniform vec2 sprite_origin = vec2(740.0, 392.0);
uniform vec2 sprite_size = vec2(412.0, 383.0);
uniform vec2 light_pos = vec2(1294.0, 566.0);
uniform float light_intensity = 1.0;
uniform float light_radius_scale = 1.0;
uniform float base_light_radius = 520.0;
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

	// If flame is out, blend seamlessly into dark void (no cutout ghost!)
	if (light_intensity <= 0.0005 && ember_glow <= 0.0005) {
		COLOR = vec4(VOID_COL, tex.a);
	} else {
		vec3 albedo = tex.rgb;
		float nx = (maps.r - 0.5) * 2.0;
		float ny = (maps.g - 0.5) * 2.0;
		float ao_rim = maps.b;
		float nz = sqrt(max(0.08, 1.0 - clamp(nx * nx + ny * ny, 0.0, 0.90)));
		vec3 N = normalize(vec3(nx, ny, nz));

		// Vector from basket pixel to live emitting flame center (candle is to the RIGHT)
		vec2 to_light = light_pos - stage_px;
		float dist = length(to_light);
		vec3 L = normalize(vec3(to_light.x, -to_light.y, 135.0));

		// Distance attenuation using the SAME contracting radius_scale as the table!
		// Because basket sits ~315px left of candle, when light_radius_scale contracts (1.10..1.38s),
		// the basket sinks smoothly into darkness BEFORE the near-wick pool!
		float eff_r = max(base_light_radius * light_radius_scale, 75.0);
		float radial_atten = 1.0 / (1.0 + pow(dist / (eff_r * 0.58), 1.95));
		float range_cut = 1.0 - smoothstep(eff_r * 0.50, eff_r * 1.24, dist);
		range_cut = pow(clamp(range_cut, 0.0, 1.0), 1.22);

		// Strong directional front-right lighting vs deep backlit left side merging into darkness!
		// Match little_red_candle_05_late.png: right lace + right reeds glow warm golden without clipping,
		// while the dark crimson bow & woodland flowers remain dimly legible before melting into dark room!
		float ndotl_raw = dot(N, L);
		float wrap_diff = clamp((ndotl_raw + 0.34) / 1.34, 0.0, 1.0);
		float facing_grad = smoothstep(0.0, 0.82, UV.x);
		float lit_dir = mix(wrap_diff * 0.38, wrap_diff * 0.96, facing_grad);

		// Warm rim catch on right-facing reeds, cloth lace edge, and right inner handle
		float rim = pow(clamp(ndotl_raw, 0.0, 1.0), 2.2) * ao_rim * smoothstep(0.36, 0.96, UV.x);

		// Contact darkening along the bottom rim where basket meets table
		float foot_ao = 1.0 - smoothstep(0.84, 0.99, UV.y) * 0.54;

		// Subtle warm bounce from the lit wood table onto lower-right basket reeds
		float table_bounce = smoothstep(0.56, 0.94, UV.y) * smoothstep(0.35, 0.96, UV.x) * 0.22 * radial_atten;

		// Fixed stage watercolor pigment texture
		float pigment = 1.0 + (paper.r - 0.5) * 0.11 + (paper.g - 0.5) * 0.10;

		// Color temperature shifts warmer on direct rim, muted cool-rose umber in shadow side
		vec3 warm_key = mix(vec3(0.76, 0.52, 0.44), vec3(1.16, 0.84, 0.52), clamp(facing_grad * 0.85 + rim * 0.5, 0.0, 1.0));
		float illum = (lit_dir * (0.64 + ao_rim * 0.44) + rim * 0.38 + table_bounce) * radial_atten * range_cut * foot_ao * light_intensity;

		// Soft backlit room fill on dark red bow & flowers ONLY while candle is lit (0 when light_intensity == 0!)
		// Slightly warmer gentle catch on crimson ribbon so bow reads softly before merging into dark void
		float is_crimson = clamp((albedo.r - max(albedo.g, albedo.b)) * 3.2, 0.0, 1.0);
		float soft_ambient = (mix(0.068, 0.110, smoothstep(0.03, 0.55, UV.x)) + is_crimson * 0.065) * range_cut * light_intensity * (0.48 + 0.52 * ao_rim);
		vec3 lit = albedo * warm_key * (illum * 1.72 + soft_ambient) * pigment;
		// Filmic watercolor shoulder preserves fine sepia ink lines on cream lace cloth!
		lit = lit / (vec3(1.0) + lit * 0.48);

		// Tiny dying ember trace on closest right edge only
		float ember_edge = smoothstep(0.65, 0.98, UV.x) * exp(-pow(dist / 260.0, 2.0) * 2.0) * ember_glow;
		lit += albedo * vec3(0.62, 0.16, 0.05) * ember_edge * 0.10;

		vec3 col = VOID_COL + lit;
		COLOR = vec4(col, tex.a);
	}
}
