shader_type canvas_item;
// Dynamic candlelight wooden tabletop with wood-grain normal highlights,
// stable contact AO under saucer & basket, and 3D geometrically projected cast shadows
// whose direction, length, and distance penumbra respond in lockstep with the live flame.

uniform sampler2D grain_tex : filter_linear_mipmap;
uniform sampler2D paper_tex : repeat_enable, filter_linear_mipmap;
uniform vec2 table_origin = vec2(0.0, 620.0);
uniform vec2 table_size = vec2(1920.0, 460.0);

uniform vec2 light_pos = vec2(1294.0, 566.0);
uniform float light_height_3d = 174.0;
uniform float light_intensity = 1.0;
uniform float light_radius_scale = 1.0;
uniform float base_light_radius = 530.0;
uniform float ember_glow = 0.0;

uniform vec2 saucer_base_pos = vec2(1294.0, 770.0);
uniform vec2 basket_base_pos = vec2(946.0, 766.0);
uniform float basket_visible = 0.0;

const vec3 VOID_COL = vec3(0.0196, 0.0157, 0.0627);
const float DEPTH_SCALE = 2.85; // Perspective foreshortening of horizontal tabletop

void fragment() {
	vec2 stage_px = table_origin + UV * table_size;
	vec3 albedo = texture(TEXTURE, UV).rgb;
	vec3 grain = texture(grain_tex, UV).rgb;
	vec3 paper = texture(paper_tex, stage_px / 512.0).rgb;

	// If no light and no ember, fade cleanly transparent over VOID_COL (zero residual spots, zero horizon edge!)
	if (light_intensity <= 0.0005 && ember_glow <= 0.0005) {
		COLOR = vec4(VOID_COL, 0.0);
	} else {
		// 3D tabletop coordinates: X = horizontal, Z = foreshortened depth from saucer row
		vec2 p_xz = vec2(stage_px.x, (stage_px.y - saucer_base_pos.y) * DEPTH_SCALE);
		vec2 l_xz = vec2(light_pos.x, -8.0); // Flame sits slightly behind saucer front center
		float l_h = max(light_height_3d, 60.0);

		vec2 delta = p_xz - l_xz;
		float d_horiz = length(delta);
		float d3 = sqrt(d_horiz * d_horiz + l_h * l_h);

		// Physically grounded radial falloff + contracting outer extinction radius
		// Wider softer horizontal spread matching little_red_candle_05.png dark walnut tabletop!
		float eff_radius = max(base_light_radius * light_radius_scale, 55.0);
		float inv_sq = (l_h * l_h) / pow(d3, 1.92);
		float outer_cut = 1.0 - smoothstep(eff_radius * 0.28, eff_radius * 1.24, d_horiz);
		outer_cut = pow(clamp(outer_cut, 0.0, 1.0), 1.32);

		// Smooth back-of-table fade into room darkness (alpha also fades to 0 at top -> ZERO horizon seam!)
		float back_fade = smoothstep(648.0, 756.0, stage_px.y);
		float front_fade = 1.0 - smoothstep(955.0, 1080.0, stage_px.y) * 0.88;
		float table_env = back_fade * front_fade;

		// Wood-grain micro-normal grazing response (watercolor matte + subtle ridge catch)
		vec2 g_nxy = (grain.rg - 0.5) * 2.0;
		vec3 N = normalize(vec3(g_nxy.x * 0.42, 1.0, g_nxy.y * 0.58));
		vec3 L = normalize(vec3(-delta.x, l_h, -delta.y));
		float ndotl = clamp(dot(N, L), 0.0, 1.0);
		float ridge_sheen = pow(clamp(ndotl, 0.0, 1.0), 2.4) * mix(0.75, 1.28, grain.b);

		// --- Stable Contact Ambient Occlusion (firmly anchored beneath props) ---
		// 1) Saucer base contact shadow
		vec2 sd = (stage_px - (saucer_base_pos + vec2(0.0, -3.0))) / vec2(84.0, 17.5);
		float saucer_ao = 1.0 - 0.78 * exp(-dot(sd, sd) * 2.2);
		// Tight rim under-lip shadow
		vec2 sd_tight = (stage_px - (saucer_base_pos + vec2(0.0, -4.0))) / vec2(74.0, 12.5);
		saucer_ao *= 1.0 - 0.55 * exp(-dot(sd_tight, sd_tight) * 3.8);

		// 2) Basket base contact shadow (only when basket is visible)
		float basket_ao = 1.0;
		if (basket_visible > 0.01) {
			vec2 bd = (stage_px - (basket_base_pos + vec2(12.0, -10.0))) / vec2(142.0, 27.0);
			float b_contact = exp(-dot(bd, bd) * 2.1);
			vec2 bd_tight = (stage_px - (basket_base_pos + vec2(14.0, -12.0))) / vec2(118.0, 17.5);
			float b_core = exp(-dot(bd_tight, bd_tight) * 3.6);
			basket_ao = 1.0 - basket_visible * clamp(b_contact * 0.68 + b_core * 0.42, 0.0, 0.88);
		}

		// --- Geometrically Projected Dynamic Cast Shadows ---
		// 1) Saucer cast shadow (subtle ring extending away from shifted flame center)
		float saucer_cast = 0.0;
		{
			vec2 s_xz = vec2(saucer_base_pos.x, 0.0);
			vec2 s_shift = s_xz - l_xz;
			float s_dist = length(s_shift);
			vec2 s_dir = s_dist > 1.0 ? (s_shift / s_dist) : vec2(-1.0, 0.0);
			// Shadow extends slightly opposite to flame horizontal offset, elongated when flame dips
			float s_len = clamp(s_dist * (32.0 / max(l_h - 14.0, 35.0)), 0.0, 110.0);
			vec2 sh_center = s_xz + s_dir * (s_len * 0.55);
			vec2 rel = p_xz - sh_center;
			float along = dot(rel, s_dir);
			float across = dot(rel, vec2(-s_dir.y, s_dir.x));
			float rad_x = 76.0 + s_len * 0.55;
			float rad_z = 48.0 + s_len * 0.14;
			float ell = length(vec2(along / rad_x, across / rad_z));
			float behind = smoothstep(-28.0, 36.0, dot(p_xz - s_xz, s_dir));
			saucer_cast = (1.0 - smoothstep(0.55, 1.18, ell)) * behind * 0.42 * smoothstep(2.0, 26.0, s_dist);
		}

		// 2) Wicker Basket 3D Projective Cast Shadow (extends away from live flame; pivots & stretches!)
		float basket_cast = 0.0;
		if (basket_visible > 0.01) {
			vec2 b_xz = vec2(basket_base_pos.x + 12.0, (basket_base_pos.y - 10.0 - saucer_base_pos.y) * DEPTH_SCALE);
			vec2 l_to_b = b_xz - l_xz;
			float dist_lb = max(length(l_to_b), 40.0);
			vec2 dir_xz = l_to_b / dist_lb;
			vec2 perp_xz = vec2(-dir_xz.y, dir_xz.x);

			vec2 rel = p_xz - b_xz;
			float along = dot(rel, dir_xz);
			float across = dot(rel, perp_xz);

			// Only cast on the away-from-candle side starting smoothly at the basket base
			float start_mask = smoothstep(-58.0, 22.0, along);
			if (start_mask > 0.001) {
				// Exact 3D projective ray height at basket center plane:
				// Ray from P to L passes above basket center at height h_ray
				float a_pos = max(along, 0.0);
				float h_ray = l_h * a_pos / (dist_lb + a_pos);

				// Basket vertical silhouette profile (width in table-Z cross-section vs height H):
				// Woven body spans H = 0..146px (slightly wider at rim, tapered at foot)
				// Arched handle & bow add slender upper projection H = 146..285px
				float body_h = 146.0;
				float t_body = clamp(h_ray / body_h, 0.0, 1.0);
				float body_half_w = mix(72.0, 96.0, sin(t_body * 1.95));
				// Distance-proportional penumbra softening: tight at base (along=0), soft far out!
				float max_proj_len = dist_lb * (body_h / max(l_h - body_h * 0.72, 32.0));
				float dist_frac = clamp(a_pos / max(max_proj_len, 120.0), 0.0, 1.5);
				float penumbra = mix(14.0, 74.0, pow(clamp(dist_frac, 0.0, 1.0), 0.85));

				// Main body shadow mask
				float height_fade = 1.0 - smoothstep(body_h - 24.0, body_h + penumbra * 0.85, h_ray);
				float width_fade = 1.0 - smoothstep(max(body_half_w - penumbra * 0.35, 8.0), body_half_w + penumbra, abs(across));
				float body_shadow = height_fade * width_fade;

				// Subtle softer upper handle-arch shadow (only extends when flame is high enough or stretched low)
				float handle_h = 265.0;
				float handle_zone = smoothstep(body_h - 18.0, body_h + 15.0, h_ray) * (1.0 - smoothstep(handle_h - 30.0, handle_h + 55.0, h_ray));
				float handle_w = 18.0 + penumbra * 0.65;
				float handle_shadow = handle_zone * (1.0 - smoothstep(handle_w * 0.4, handle_w * 1.45, abs(across))) * 0.38;

				// Distance attenuation of shadow contrast (root darkest, far tip softer watercolor wash)
				float dist_soften = mix(1.0, 0.52, clamp(dist_frac * 0.85, 0.0, 1.0));
				basket_cast = clamp(max(body_shadow, handle_shadow), 0.0, 1.0) * start_mask * dist_soften * basket_visible;
			}
		}

		float total_shadow = clamp(1.0 - max(basket_cast * 0.82, saucer_cast), 0.14, 1.0);
		float total_ao = saucer_ao * basket_ao;

		// Warm candlelight color shift: gentle muted watercolor warm-sepia (never neon orange!)
		float near_warm = clamp(inv_sq * 1.25, 0.0, 1.0);
		vec3 candle_tint = mix(vec3(0.70, 0.48, 0.34), vec3(1.16, 0.84, 0.56), pow(near_warm, 0.72));

		// Fixed world-space watercolor paper pigment granulation (never swims!)
		float pigment = 1.0 + (paper.r - 0.5) * 0.14 + (paper.g - 0.5) * 0.18;

		// Main table diffuse + subtle wood-grain catch
		float illum = inv_sq * outer_cut * table_env * ridge_sheen * total_ao * total_shadow * light_intensity;
		vec3 lit_wood = albedo * candle_tint * illum * 2.15 * pigment;

		// Extra soft warm bounce right beneath saucer rim (restrained watercolor glow)
		float pool_r = length(vec2(delta.x / (225.0 * max(light_radius_scale, 0.3)), delta.y / (255.0 * max(light_radius_scale, 0.3))));
		float close_pool = exp(-pool_r * pool_r * 1.55) * table_env * total_ao * total_shadow * light_intensity;
		lit_wood += albedo * vec3(1.08, 0.76, 0.44) * close_pool * 0.36 * pigment;

		// Gentle filmic shoulder so brightest wood planks under saucer stay painterly and textured
		lit_wood = lit_wood / (vec3(1.0) + lit_wood * 0.38);

		// Tiny ember reflection right near saucer when flame just went out
		float ember_pool = exp(-pow(d_horiz / 115.0, 2.0) * 2.2) * table_env * saucer_ao * ember_glow;
		lit_wood += albedo * vec3(0.72, 0.20, 0.07) * ember_pool * 0.24;

		// Fade alpha smoothly to 0 along top edge so BgVoid atmospheric glow has ZERO horizontal seam!
		float top_alpha = smoothstep(636.0, 742.0, stage_px.y);
		vec3 final_col = VOID_COL + lit_wood;
		COLOR = vec4(final_col, top_alpha);
	}
}
