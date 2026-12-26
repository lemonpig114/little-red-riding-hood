shader_type canvas_item;
render_mode unshaded;

// Hand-painted watercolor broken watch-glass / crystal splinter shader.
// Uses sharp planar bevels (not radial ovals) + watercolor paper grain + fine ink rim:
//   COLOR.r = facet specular sweep phase (0..1, shifts as shard tumbles)
//   COLOR.g = paper-grain watercolor dissolve (0..1)
//   COLOR.b = shard tint (0.0 moon-silver crystal, 0.5 antique watch gold, 1.0 crimson reflection)
//   COLOR.a = master opacity
uniform sampler2D paper : repeat_enable, filter_linear_mipmap;

varying vec4 v_meta;
varying vec2 v_world;

void vertex() {
	v_meta = COLOR;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float gleam_phase = v_meta.r;
	float disperse = v_meta.g;
	float style = v_meta.b;
	float alpha_in = v_meta.a;

	float tooth = texture(paper, UV * 1.6 + v_world * 0.0018).r - 0.5;
	float pool = texture(paper, UV * 0.55 + vec2(0.37, 0.19)).r - 0.5;

	// True sharp straight-edge glass bevel distance (no oval bubble look!)
	float edge_d = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float outer_ink = 1.0 - smoothstep(0.02, 0.11, edge_d);
	float bevel_rim = 1.0 - smoothstep(0.05, 0.24, edge_d);

	// Planar diagonal glass reflection (sharp crystal facet flash when tumbling through light)
	vec2 c = UV - vec2(0.5);
	float plane_u = dot(c, vec2(0.84, -0.54));
	float flash_pos = (gleam_phase - 0.5) * 1.45;
	float facet_flash = smoothstep(0.32, 0.0, abs(plane_u - flash_pos));
	float crisp_edge_hi = smoothstep(0.04, 0.14, UV.x) * (1.0 - smoothstep(0.14, 0.30, UV.x)) * (0.4 + 0.6 * facet_flash);

	// Subtle translucent watercolor glass palettes (blends darkly into night, glints sharply on angles)
	vec3 ice_core = vec3(0.28, 0.37, 0.49);
	vec3 ice_hi = vec3(0.92, 0.96, 1.00);
	vec3 gold_core = vec3(0.42, 0.33, 0.22);
	vec3 gold_hi = vec3(1.00, 0.91, 0.68);
	vec3 crim_core = vec3(0.34, 0.08, 0.15);
	vec3 crim_hi = vec3(0.96, 0.58, 0.62);

	vec3 core = mix(ice_core, gold_core, smoothstep(0.0, 0.5, style));
	core = mix(core, crim_core, smoothstep(0.5, 1.0, style));
	vec3 hi = mix(ice_hi, gold_hi, smoothstep(0.0, 0.5, style));
	hi = mix(hi, crim_hi, smoothstep(0.5, 1.0, style));

	vec3 col = mix(core, hi, clamp(facet_flash * 0.78 + crisp_edge_hi * 0.68 + bevel_rim * 0.28, 0.0, 1.0));
	// Delicate opposite-edge red/blue glass refraction shimmer
	col += vec3(0.24, 0.05, 0.07) * (1.0 - smoothstep(0.0, 0.18, UV.x)) * (0.45 + 0.55 * facet_flash);
	col += vec3(0.05, 0.15, 0.26) * (1.0 - smoothstep(0.0, 0.18, 1.0 - UV.x)) * (0.45 + 0.55 * facet_flash);

	// Watercolor pigment grain + crisp thin hand-drawn dark ink border
	col += tooth * 0.14 + pool * 0.08;
	vec3 ink_col = vec3(0.09, 0.07, 0.12);
	col = mix(col, ink_col, outer_ink * (0.72 - 0.38 * facet_flash));

	// Translucent dark-glass interior so shards never look like opaque stickers
	float base_a = mix(0.34, 0.88, clamp(bevel_rim * 0.62 + facet_flash * 0.64 + outer_ink * 0.45, 0.0, 1.0));

	// Organic watercolor paper-tooth erosion dissolve
	float density = 0.62 + pool * 0.55 + tooth * 0.24 - bevel_rim * 0.22;
	float keep = 1.0 - smoothstep(density, density + 0.24, disperse * 1.18);
	float final_a = base_a * keep * alpha_in;
	if (final_a <= 0.008) {
		discard;
	}
	COLOR = vec4(col, final_a);
}
